# CI example

The rule is in the standard (Structure): on every push and pull request, the same gates in the same order. This is one way to meet it on any host: the host runs one script and the script runs the gates.

The script was first run in a clean Ubuntu container with only `curl` and `git`. On 2026-10-20 a project with a committed secret failed the secrets gate and a vulnerable dependency failed the audit. This version was run end to end on 2027-01-01, with uv and pnpm already installed, against minimal Python and React projects: both pass, a skipped test fails the last step, and the `Weakens-Checks` trailer lets it through. The host snippets were validated against each host's documentation and parsed, but not run on the hosts.

## `scripts/ci.sh`

```sh
#!/bin/sh
set -eu

PNPM_HOME="${PNPM_HOME:-$HOME/.local/share/pnpm}"
export PNPM_HOME
export PATH="$HOME/.local/bin:$PNPM_HOME/bin:$PATH"

command -v uv >/dev/null || curl -LsSf https://astral.sh/uv/install.sh | sh

if [ -f uv.lock ]; then
  uv sync --locked
  uv run ruff check .
  uv run ruff format --check .
  uv run ty check src
  uv run vulture src
  uv run pytest -n auto -m "not slow and not e2e" --cov=src
  uv audit --locked --preview-features audit-command
fi

if [ -f pnpm-lock.yaml ]; then
  command -v pnpm >/dev/null || curl -fsSL https://get.pnpm.io/install.sh | SHELL=/bin/bash sh -
  pnpm install --frozen-lockfile
  pnpm lint
  pnpm format:check
  pnpm typecheck
  pnpm test
  pnpm audit --audit-level high
fi

uvx --python 3.15 pre-commit run secrets --all-files --hook-stage manual
sh scripts/no-weakening.sh
```

The host needs only `curl`, `git` and a shell: `uv` downloads the Python from `.python-version`, and pnpm downloads itself and Node from `package.json`. The script has no versions of its own.

- **`SHELL=/bin/bash`:** the pnpm installer aborts with `ERR_PNPM_UNKNOWN_SHELL` when `SHELL` is unset, as it is in a clean container.
- **Full clone:** the secrets gate scans the history, so the checkout cannot be shallow.
- **The audit needs the network.** `uv audit` and `pnpm audit` query advisory databases; they run after the tests, which stay offline.

## `scripts/no-weakening.sh`

It compares the branch with `origin/main` and fails on an added skip, only or expected-failure marker, on fewer tests than before and on a lower coverage threshold. On a push to `main` it compares with the previous commit, so a direct push of several commits is only checked against the last one. Another base goes as the first argument.

```sh
#!/bin/sh
set -eu

ref="${1:-origin/main}"
if ! git rev-parse -q --verify "$ref^{commit}" >/dev/null || git merge-base --is-ancestor HEAD "$ref"; then
  ref="HEAD^"
fi
git rev-parse -q --verify "$ref^{commit}" >/dev/null || exit 0
base=$(git merge-base "$ref" HEAD)
failed=0

report() {
  echo "weakened check: $1"
  failed=1
}

in_tests() {
  "$@" -- 'tests/' ':(glob)**/test_*.py' ':(glob)**/*.test.*' ':(glob)**/*.spec.*'
}

count_tests() {
  in_tests git grep -hE '^[[:space:]]*((async )?def test_|(test|it)(\.[a-z]+)*\()' "$1" | wc -l
}

threshold() {
  git show "$1:$2" 2>/dev/null | grep -oE "$3[\"']?[[:space:]]*[:=][[:space:]]*[0-9.]+" | head -n 1 | grep -oE '[0-9.]+$' || true
}

skips=$(in_tests git diff -U0 "$base" HEAD | grep -E '^\+([^+]|$)' |
  grep -E 'mark\.(skip|xfail)|pytest\.(skip|xfail)\(|\.(skip|skipIf|only|todo|fails)\(|(^|[^[:alnum:]_])x(it|test|describe)\(' || true)
[ -z "$skips" ] || report "skip, only or expected-failure marker added: $skips"

before=$(count_tests "$base")
after=$(count_tests HEAD)
[ "$after" -ge "$before" ] || report "there were $before tests and now there are $after"

for entry in pyproject.toml:fail_under \
  vite.config.ts:lines vite.config.ts:functions vite.config.ts:statements vite.config.ts:branches \
  vitest.config.ts:lines vitest.config.ts:functions vitest.config.ts:statements vitest.config.ts:branches; do
  file=${entry%%:*}
  key=${entry##*:}
  old=$(threshold "$base" "$file" "$key")
  new=$(threshold HEAD "$file" "$key")
  if [ -n "$old" ] && awk "BEGIN { exit !(${new:-0} < $old) }"; then
    report "$key in $file went from $old to ${new:-nothing}"
  fi
done

[ "$failed" -eq 1 ] || exit 0

if git log --format=%B "$base..HEAD" | grep '^Weakens-Checks: .'; then
  exit 0
fi
echo "Restore it, or stop and ask. If a person approves it, add 'Weakens-Checks: <reason>' to the commit message."
exit 1
```

- **Approved exceptions stay visible.** When a person approves removing a test, the commit message carries `Weakens-Checks: <reason>`; the script prints it and passes.
- **What it does not see:** an assertion removed from a test that is still there. Mutation testing covers that.
- It was run on 2027-01-01 in throwaway repos, on 18 cases that should pass or fail.

## Hosts

Each file only calls the script.

GitHub Actions, `.github/workflows/ci.yml`
```yaml
name: ci
on: [push, pull_request]
jobs:
  gates:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v7
        with:
          fetch-depth: 0
      - run: sh scripts/ci.sh
```

Azure Pipelines, `azure-pipelines.yml`
```yaml
trigger: [main]
pr: [main]
pool:
  vmImage: ubuntu-latest
steps:
  - checkout: self
    fetchDepth: 0
  - script: sh scripts/ci.sh
    displayName: Gates
```

AWS CodeBuild, `buildspec.yml`. In the project source, set the Git clone depth to Full.
```yaml
version: 0.2
phases:
  build:
    commands:
      - sh scripts/ci.sh
```

Oracle Cloud Infrastructure DevOps, `build_spec.yaml`
```yaml
version: 0.1
component: build
timeoutInSeconds: 1200
shell: bash
failImmediatelyOnError: true
steps:
  - type: Command
    name: Gates
    command: sh scripts/ci.sh
```

Vercel builds and deploys; it does not orchestrate gates. Run the script on the host that owns the repo and require it before merging. To also stop the Vercel build when a gate fails, `vercel.json`:
```json
{ "buildCommand": "sh scripts/ci.sh && pnpm build" }
```

If the host is not on this list, the contract does not change: run `scripts/ci.sh` on a Linux runner with a full clone. If the host is unknown, ask.
