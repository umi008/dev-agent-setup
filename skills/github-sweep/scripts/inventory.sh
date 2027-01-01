#!/usr/bin/env bash
# Read-only inventory of the authenticated user's pending GitHub work.
# Usage: inventory.sh [--all-notifications]
#   --all-notifications  include read notifications from the last 30 days
# Exits 1 when any lookup failed. Each failure prints a "!! FAILED" line, so an empty
# section without one really is empty.
set -uo pipefail
export GH_PAGER=cat

case "${1:-}" in
  "" | --all-notifications) ;;
  *) echo "usage: inventory.sh [--all-notifications]" >&2; exit 2 ;;
esac

tmp=$(mktemp -d) || exit 1
trap 'rm -rf "$tmp"' EXIT
export FAILURES="$tmp/failures"
: > "$FAILURES"

# Run a command, pass its stdout through, and report a failure instead of hiding it.
try() {
  local label=$1 err
  shift
  err=$(mktemp "${FAILURES%/*}/err.XXXXXX") || return 1
  if ! "$@" 2> "$err"; then
    echo "!! FAILED $label: $(grep -vE '^(hint:|[[:space:]])' "$err" | head -n 1 | cut -c1-200)"
    echo "$label" >> "$FAILURES"
  fi
}

# Read lines on stdin and call an exported function once per line, six at a time.
each() {
  tr '\n' '\0' | xargs -0 -n 1 -P 6 bash -c '[ -z "${2:-}" ] || "$1" "$2"' _ "$1" | sort
}

repo_ci() {
  local repo=${1%% *} branch=${1#* }
  [ -n "$branch" ] || return 0
  REPO=$repo try "CI of $repo" gh run list -R "$repo" --branch "$branch" --limit 20 \
    --json conclusion,workflowName,createdAt,url \
    --jq 'group_by(.workflowName)[] | max_by(.createdAt)
      | select(.conclusion == "failure" or .conclusion == "startup_failure")
      | "\(env.REPO) | \(.workflowName) | \(.conclusion) | \(.createdAt[0:10]) | \(.url)"'
}

notification() {
  local reason type repo url title state="-"
  IFS=$'\t' read -r reason type repo url title <<< "$1"
  if [ "$url" != "-" ]; then
    state=$(try "state of $repo ${url##*/}" gh api "${url#https://api.github.com/}" \
      --jq 'if .merged then "merged" else (.state // "-") end')
  fi
  echo "[$state] $reason $type $repo | $title | ${url##*/}"
}
export -f try repo_ci notification

me=$(gh api user --jq .login) || { echo "gh is not authenticated or GitHub is unreachable" >&2; exit 1; }
export ME="$me"
echo "# user: $me"

echo; echo "## my open PRs"
# shellcheck disable=SC2016
try "my open PRs" gh api graphql --paginate -f query='
query($endCursor: String) {
  search(query: "is:pr is:open author:@me archived:false sort:updated-desc", type: ISSUE, first: 25, after: $endCursor) {
    pageInfo { hasNextPage endCursor }
    nodes { ... on PullRequest {
      number title updatedAt isDraft mergeable mergeStateStatus reviewDecision headRefName baseRefName
      repository { nameWithOwner }
      commits(last: 1) { nodes { commit { statusCheckRollup { state } } } }
      reviewThreads(first: 100) { nodes { isResolved isOutdated comments(last: 1) { nodes { author { login } } } } }
      comments(last: 20) { nodes { createdAt bodyText author { __typename login } } }
      reviews(last: 20) { nodes { submittedAt state bodyText author { __typename login } } }
    } }
  }
}' --jq '
def human: select(.author != null and .author.__typename != "Bot");
def line: gsub("\\s+"; " ") | .[0:160];
.data.search.nodes[] | select(.number)
| [.reviewThreads.nodes[] | select((.isResolved or .isOutdated) | not)] as $open
| ([$open[] | select(.comments.nodes[0].author.login != env.ME)] | length) as $waiting
| ([.comments.nodes[] | human] | last) as $comment
| ([.reviews.nodes[] | human | select(.author.login != env.ME)] | last) as $review
| "\(.repository.nameWithOwner)#\(.number) | \(.updatedAt[0:10]) | \(.title)",
  "    mergeable=\(.mergeable) state=\(.mergeStateStatus) ci=\(.commits.nodes[0].commit.statusCheckRollup.state // "-") review=\(.reviewDecision // "-") draft=\(.isDraft) \(.headRefName)->\(.baseRefName)",
  "    unresolved_threads=\($open | length) waiting_on_me=\($waiting)",
  (if $comment then "    last_human_comment: \($comment.createdAt[0:10]) \($comment.author.login): \($comment.bodyText | line)" else empty end),
  (if $review then "    last_human_review: \($review.submittedAt[0:10]) \($review.author.login) \($review.state): \($review.bodyText | line)" else empty end)'

row='.[] | "\(.repository.nameWithOwner)#\(.number) | \(.updatedAt[0:10]) | \(.author.login) | \(.title)"'
fields=repository,number,title,author,updatedAt

echo; echo "## review requested from me"
try "review requests" gh search prs --review-requested=@me --state=open --limit 100 --json "$fields" --jq "$row"

echo; echo "## issues assigned to me"
try "assigned issues" gh search issues --assignee=@me --state=open --limit 100 --json "$fields" --jq "$row"

echo; echo "## my open issues"
try "my open issues" gh search issues --author=@me --state=open --limit 100 --json "$fields,commentsCount" \
  --jq '.[] | "\(.repository.nameWithOwner)#\(.number) | \(.updatedAt[0:10]) | comments=\(.commentsCount) | \(.title)"'

echo; echo "## opened by others in my repos"
try "PRs in my repos" gh search prs --owner="$me" --state=open --limit 100 --json "$fields" --jq "$row" -- -author:@me | sed '/^!!/!s/^/PR /'
try "issues in my repos" gh search issues --owner="$me" --state=open --limit 100 --json "$fields" --jq "$row" -- -author:@me | sed '/^!!/!s/^/issue /'

echo; echo "## failing default-branch CI in my repos (latest run of each workflow)"
try "my repos" gh repo list "$me" --source --no-archived --limit 200 --json nameWithOwner,defaultBranchRef \
  --jq '.[] | "\(.nameWithOwner) \(.defaultBranchRef.name // "")"' > "$tmp/repos"
grep '^!!' "$tmp/repos"
grep -v '^!!' "$tmp/repos" | each repo_ci

echo; echo "## notifications (CI excluded; state of the subject)"
endpoint="notifications?per_page=50"
if [ "${1:-}" = "--all-notifications" ]; then
  endpoint="$endpoint&all=true&since=$(jq -rn 'now - 30 * 86400 | todate')"
fi
try "notifications" gh api "$endpoint" --paginate \
  --jq '.[] | select(.subject.type != "CheckSuite")
    | [.reason, .subject.type, .repository.full_name, (.subject.url // "-"), .subject.title] | join("\t")' > "$tmp/notifications"
grep '^!!' "$tmp/notifications"
grep -v '^!!' "$tmp/notifications" | each notification

if [ -s "$FAILURES" ]; then
  echo; echo "!! INCOMPLETE: $(wc -l < "$FAILURES" | tr -d ' ') lookups failed; do not report those sections as empty"
  exit 1
fi
