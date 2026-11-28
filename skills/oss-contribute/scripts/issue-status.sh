#!/usr/bin/env bash
# Show whether an issue is free to take: assignees, linked PRs, claims, maintainer engagement.
# Usage: issue-status.sh OWNER/REPO NUMBER
set -euo pipefail

repo="${1:?usage: issue-status.sh OWNER/REPO NUMBER}"
num="${2:?usage: issue-status.sh OWNER/REPO NUMBER}"
owner="${repo%%/*}"
name="${repo##*/}"

echo "== issue"
gh issue view "$num" --repo "$repo" \
  --json number,title,state,stateReason,author,assignees,labels,createdAt,updatedAt,url \
  --jq '{number, title, state, url, createdAt, updatedAt,
         author: .author.login,
         assignees: [.assignees[].login],
         labels: [.labels[].name]}'

echo "== linked PRs (development sidebar and cross-references)"
gh api graphql -F owner="$owner" -F name="$name" -F num="$num" -f query='
query($owner:String!, $name:String!, $num:Int!) {
  repository(owner:$owner, name:$name) {
    issue(number:$num) {
      locked
      closedByPullRequestsReferences(first:20, includeClosedPrs:true) {
        nodes { number state isDraft url author { login } updatedAt }
      }
      timelineItems(first:100, itemTypes:[CROSS_REFERENCED_EVENT]) {
        nodes { ... on CrossReferencedEvent {
          source { ... on PullRequest { number state isDraft url author { login } updatedAt repository { nameWithOwner } } }
        } }
      }
    }
  }
}' --jq '.data.repository.issue as $i |
  "locked: \($i.locked)",
  ( [ ($i.closedByPullRequestsReferences.nodes[]),
      ($i.timelineItems.nodes[] | .source | select(.number != null)) ]
    | unique_by(.url) | .[]
    | "\(.state)\(if .isDraft then " draft" else "" end) \(.url) by \(.author.login // "ghost") updated \(.updatedAt)" )'

echo "== comments (newest last; association, date, author, first 200 chars)"
gh api "repos/$repo/issues/$num/comments" --paginate \
  --jq '.[] | "\(.author_association) \(.created_at[0:10]) @\(.user.login): \(.body | gsub("\\s+"; " ") | .[0:200])"' |
  tail -30
echo "(end)"
