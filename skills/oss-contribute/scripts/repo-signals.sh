#!/usr/bin/env bash
# Collect the signals that decide whether a repository can take an external, AI-assisted PR.
# Usage: repo-signals.sh OWNER/REPO
# Prints plain-text sections; the agent reads them and applies references/triage.md.
set -euo pipefail

repo="${1:?usage: repo-signals.sh OWNER/REPO}"
since="$(date -u -d '90 days ago' +%Y-%m-%d 2>/dev/null || date -u -v-90d +%Y-%m-%d)"  # GNU, then BSD/macOS

echo "== repo"
gh api "repos/$repo" --jq '{
  archived, disabled, fork, has_issues, visibility, default_branch, pushed_at,
  license: (.license.spdx_id // "none"), open_issues_count
}'

echo "== guideline files"
# Contribution docs, AI policies, templates and agent instruction files, anywhere in the tree.
files="$(gh api "repos/$repo/git/trees/HEAD?recursive=1" --jq '.tree[] | select(.type=="blob") | .path' |
  grep -iE '(^|/)(contributing|ai[_-]?policy|ai[_-]?usage|code[_-]of[_-]conduct|governance|maintainers|security|dco|cla)([._-][^/]*)?$|^(\.github/)?(agents|claude|copilot-instructions)\.md$|pull_request_template|issue_template/|(^|/)docs?/.*contribut' |
  grep -viE '(^|/)(node_modules|vendor|third[_-]party|test|tests|fixtures)/' | head -40 || true)"
if [[ -z "$files" ]]; then echo "(none found)"; else echo "$files"; fi

echo "== policy matches (file:line: text)"
# Lines a human would read to decide AI, CLA, DCO, assignment and PR-acceptance policy.
pattern='\b(AI|A\.I\.|LLM|LLMs|GPT|ChatGPT|Copilot|Claude|Cursor|generative|machine[- ]generated|AI[- ]generated|AI[- ]assisted|Assisted-by|Generated-by|vibe|agent|agents|bot)\b|CLA\b|Contributor License|Signed-off-by|DCO|Developer Certificate|\bassign(ed|ee|ment)? (to|an issue|yourself|the issue)|claim|not accept|do not accept|don.t accept|no longer accept|pull requests? (are|is) (closed|disabled)|discuss(ion)? first|open an issue first|changeset|changelog|news fragment|towncrier|conventional commit'
while IFS= read -r f; do
  [[ -z "$f" ]] && continue
  gh api "repos/$repo/contents/$f" -H 'Accept: application/vnd.github.raw' 2>/dev/null |
    grep -nE -i "$pattern" | cut -c1-240 | sed "s|^|$f:|" | head -40 || true
done <<<"$files"

echo "== external merges since $since"
# PRs merged from people outside the project: proof the repo actually merges outside work.
# Bots and staff with private org membership also show up as CONTRIBUTOR, so list the human logins:
# a merger of PRs (see `gh pr view N --json mergedBy`) is a maintainer, not outside work.
gh search prs --repo "$repo" --merged --merged-at ">$since" --limit 100 \
  --json author,authorAssociation --jq '
    (group_by(.authorAssociation) | map({(.[0].authorAssociation): length}) | add // {} | tostring),
    "human non-member authors: " + (
      [ .[] | select(.authorAssociation | IN("CONTRIBUTOR","FIRST_TIME_CONTRIBUTOR","NONE"))
            | select((.author.is_bot // false) | not)
            | .author.login | select(test("\\[bot\\]$|-bot$|^github-actions") | not) ]
      | group_by(.) | map("\(.[0])(\(length))") | join(" ") | if . == "" then "(none)" else . end )'

echo "== my open PRs here"
gh pr list --repo "$repo" --author "@me" --state open --json number,title,url --jq '.[] | "#\(.number) \(.title) \(.url)"' || true
echo "(end)"
