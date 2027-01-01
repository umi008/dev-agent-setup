# Parallelize steps 2 and 3 with subagents

For a search spec, run collection and gating as parallel read-only subagents (Sonnet or Haiku),
launched in one message, instead of one long sequential loop in the parent. Slice by language,
topic or difficulty, at most 3 to 4 at once, because they share GitHub's search limit of 30 calls a
minute. Give each subagent:

- the goal: language, topic, difficulty mix and the machine limits (CPU only, OS, toolchains, no paid
  API keys, so fixes and tests must run offline)
- the paths to `references/triage.md`, `scripts/repo-signals.sh`, `scripts/issue-status.sh` and
  `scripts/prefilter-issues.py`, with the instruction to read and apply triage.md strictly
- a skip list: repos already decided, and repos where the user has an open PR
  (`gh search prs --author @me --state open`)
- read-only limits: no comments, forks or PRs; shallow clones only into a named scratch directory,
  whose paths it reports back
- a budget: stop at 3 takes or about 40 repos scanned. An open-ended hunt ran 25 minutes; gating a
  fixed list of 10 issues took 6. Hunt in one slice, gate a named list in another.
- the output shape: takes with issue URL, difficulty and reason, files the fix touches, the offline
  test command, the toolchain it needs (Python or Node version range, extra services), AI rule class
  with file:line, CLA/DCO/changelog flags, claim rule with a draft claim comment when one is
  required, and human external merges; then one line per skip with gate and evidence. Cap it at
  about 1500 words.

The parent merges the reports, re-runs `scripts/prefilter-issues.py` on the picks right before the
shortlist (subagent runs take minutes, and issues get taken meanwhile), and spot-checks one claim per
pick with `scripts/issue-status.sh`.
