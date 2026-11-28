# Commit and PR conventions

## Commit

- **Message**: the repo's convention, read from CONTRIBUTING and `git log --oneline -20 upstream/<default>`
  (Conventional Commits, `area: summary`, issue prefix). Match what merged commits actually look like.
- **Sign-off**: `git commit -s` when the repo uses DCO.
- **Granularity**: one focused commit unless the repo asks for something else. Some repos squash on
  merge, others want a clean history. CONTRIBUTING says which.

## AI disclosure

The repo's rule wins. Use the exact form it asks for: a commit trailer, a PR checkbox, a template
section, or a sentence naming the tool and the extent.

When the repo is silent, disclose anyway, briefly:

- the commit trailer `Assisted-by: <tool> (<model>)`, the form Fedora, Eclipse and OpenInfra recommend
- one line in the PR body, such as: "I used <tool> (<model>) to help write this change. I reviewed it
  and ran the tests listed above."

When the repo asks for a different trailer (`Generated-by`, `Co-authored-by`), use that one instead.
The disclosure reflects what actually happened, so it changes when the user rewrote the code or the
text by hand.

## PR body

1. Fill the repo's template: `.github/pull_request_template.md`, or the matching file in
   `.github/PULL_REQUEST_TEMPLATE/`. Keep every section and checkbox. Tick a box only when it is true.
2. Link the issue with the closing keyword the repo uses (`Fixes #123`, `Closes #123`). Write the full
   URL for an issue in another repo.
3. State what changed and why in a few sentences, plus how it was tested: the exact commands and their
   results.
4. Keep it short and plain. Maintainers read many of these, and padding reads as a sign of slop.

With no template, use: Summary, Changes, Testing, Linked issue, AI disclosure.

## After opening

- A CLA bot comment means the user signs before review starts. Pass them the link.
- When CI fails on something the change caused, fix it on the same branch. Failures that already
  happen on the base branch get one comment saying so, with evidence.
- Review comments are the user's conversation with the maintainers. Draft replies for them to send.
