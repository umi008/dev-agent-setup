# Triage gates

Every gate is a hard skip unless marked **flag**. A flag lets the issue through and puts a line in the
compliance list the user sees at the checkpoint. Cite the evidence for each verdict: file and line,
PR URL, or comment.

## Repo gates

`scripts/repo-signals.sh owner/repo` prints the raw signals. The policy matches it prints are a
locator: open and read the full CONTRIBUTING, AI policy, PR template and root `AGENTS.md`, because a
condition often sits in the sentence after the match.

| Gate | Skip when |
| --- | --- |
| Alive | `archived` or `disabled` is true, issues are off, or `pushed_at` is older than 6 months. |
| Merges outside work | The external merge count (`CONTRIBUTOR`, `FIRST_TIME_CONTRIBUTOR`, `NONE`) in the last 90 days is 0. The repo may accept PRs on paper and merge none. The count includes bots (`github-actions[bot]`, release bots) and staff whose org membership is private, so check the logins: at least one human outside the team must have a merged PR. |
| Accepts PRs | The docs say PRs are closed, by invitation, from collaborators only, or "discussion first" for this kind of change. |
| AI policy | The policy bans AI-generated or AI-assisted code, or limits it to conditions this run cannot meet (pre-approved issues only, maintainers only). Classify the policy as `banned`, `restricted: <conditions>`, `allowed: <disclosure form>` or `silent`. |
| Own load | The user already has an open PR in this repo awaiting review. |
| CLA | **flag**: a CLA is required. Only the user can sign it. |
| DCO | **flag**: `Signed-off-by` is required. The sign-off is the user's legal certification, so it goes in the compliance list. |
| Rules for agents | **flag**: a root `AGENTS.md`, `CLAUDE.md` or `.github/copilot-instructions.md` exists. Follow it during the fix. |

Some projects show their stance through behavior rather than a file. Treat these as signals for the
AI gate: maintainers closing PRs as "AI slop" in recent history, a public denounce list, or bots that
auto-close external PRs.

## Issue gates

`scripts/issue-status.sh owner/repo NUMBER` prints assignees, linked PRs and comments.

| Gate | Skip when |
| --- | --- |
| Open and plain | Closed, locked, or actually a PR. |
| Free | Assigned to someone else. |
| No competing PR | Any linked PR is `OPEN`, draft or not. A `CLOSED` linked PR is fine, but read why it closed: the reason often says what the maintainers want. A `MERGED` linked PR often means the issue is already fixed and was left open: read that PR and current main before taking it. |
| Not claimed | A non-maintainer claimed it ("I'll take this", "working on it", "can I be assigned") in the last 30 days, or later if the repo's own rule gives a longer window. A claim older than that counts as abandoned only when the repo's rules say so or a maintainer said the issue is open again. |
| Accepted | Labels say `needs-triage`, `needs-design`, `needs-discussion`, `question`, `wontfix`, `duplicate`, `blocked`, `invalid`, or name a team or maintainer as owner. A bug with no maintainer confirmation (label, `MEMBER`/`OWNER`/`COLLABORATOR` comment, or triage bot repro) is a skip. Labels that a workflow bot adds within seconds of the issue opening are not a confirmation. An author or commenter shown as `CONTRIBUTOR` can still be a maintainer with private org membership: they count as one when they merge PRs (`gh pr view N --json mergedBy`). |
| Concrete | There is no clear expected behavior or acceptance condition to test against. |
| Safe to touch | The issue is security-sensitive. Those go through the repo's security process, never a public PR. |
| Runnable here | The fix needs hardware, a paid service, credentials, an OS or a toolchain this machine lacks. Check the toolchain before committing to the issue. |
| Fits the mix | The difficulty estimate is outside what the run asked for. |

Any label can be workable, unlabelled issues included. Prefer issues with recent maintainer activity
and a reproduction in the issue body.

## Difficulty

Estimate from the issue and a quick read of the code it touches:

- **low**: one place to change, cause visible from the issue, about 50 changed lines or fewer, an
  existing test file to extend.
- **medium**: a few files in one subsystem, needs a new test and an understanding of that subsystem,
  up to about 300 changed lines.
- **high**: crosses subsystems, or involves concurrency, performance, a public API, or a root cause
  nobody has found yet. A bug with a clear expected behavior is takeable as is. A change to behavior
  or API that users rely on needs a maintainer's agreement on the approach in the thread first.

Before starting a medium or high issue, write the planned approach in two or three lines. It goes in
the checkpoint, so the user can judge it before reading the diff.
