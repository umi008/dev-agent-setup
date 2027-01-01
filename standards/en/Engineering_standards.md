# Engineering Standards

## Core idea
One standard so every project starts with quality and observability already solved. The tool can be changed with a written reason; what each gate catches cannot. A rule is worth what its mechanism is worth: what is not executed degrades into text and gets ignored. It is designed for agents, which copy what they see: a stale comment or a suppression multiplies, and human review does not scale.

## Hard rules (MUST / NEVER)
Commit the lockfile and install with `--locked` / `--frozen-lockfile`; add dependencies only with `uv add` / `pnpm add`, never by editing a lockfile or activating a venv by hand. The package manager's supply-chain defaults stay on: pnpm's `minimumReleaseAge` and `blockExoticSubdeps` are never lowered or disabled. Secrets never enter the repo: `.env` is git-ignored, `.env.example` lists names only, and values come from the environment. Strict types passing and 80% coverage, never lowered to turn green. One concern per commit, with the tests alongside the code, and never `--no-verify`, `--force`, `|| true` or skip markers. Zero comments (the why goes in names, tests or ADRs; only docstrings or JSDoc on the public API) and zero workarounds or suppressions (`noqa`, `type: ignore`, `ty: ignore`, `@ts-ignore`, `eslint-disable`, `pragma`, `fmt: off`): fix the cause, and if that is not possible today, stop and ask. One pattern, one way: copy the existing example. Nothing is declared "green" without running the gates and showing their output.

## Versions
Always LTS or the latest stable release, never experimental versions (alpha, beta, RC, nightly) unless the user explicitly asks for them.
- **Python:** 3.15 pinned, not a range. A new minor is adopted once the gate tools support it.
- **Node:** the active LTS; never an odd-numbered major, which never reaches LTS.
- **pnpm:** the latest stable (`pnpm self-update`).
- **Libraries and hooks:** resolved by the tool (`uv add`, `pnpm add`, `pre-commit autoupdate`), never hand-written versions.
- **Pin:** the runtime and the package manager are pinned in the repo and written by the tool, never by hand: `.python-version`, and in `package.json` `devEngines` and `packageManager` (`pnpm runtime set node lts`, `pnpm self-update`). CI reads those files and never duplicates the version.
- **Updates:** a bot (Renovate or Dependabot) opens the dependency update pull requests and the gates validate them.
- **Written exception:** `uv audit` is a uv preview feature. It is the only experimental tool the standard uses, because it is the uv-native dependency audit; when it becomes stable, `--preview-features audit-command` is dropped.

## Gates

| #   | Gate               | What it catches                                          | Python                                                                     | Node / React (pnpm)                       |
| --- | ------------------ | -------------------------------------------------------- | -------------------------------------------------------------------------- | ----------------------------------------- |
| 1   | Package manager    | Different environments between dev and CI                | `uv sync --locked`                                                         | `pnpm install --frozen-lockfile`          |
| 2   | Lint               | Unused imports, undefined names, unsafe patterns         | `uv run ruff check .`                                                      | `pnpm lint` (ESLint, `--max-warnings 0`)  |
| 3   | Format             | Inconsistent style; it is checked, not just applied      | `uv run ruff format --check .`                                             | `pnpm format:check` (Prettier)            |
| 4   | Types              | Misused types                                            | `uv run ty check src` (strict)                                             | `pnpm typecheck` (`tsc --noEmit`, strict) |
| 5   | Dead code          | Code that nothing calls and an agent would copy          | `uv run vulture src`                                                       | not required                              |
| 6   | Tests and coverage | Regressions and tests that pass without proving anything | `uv run pytest -n auto -m "not slow and not e2e" --cov=src`                | `pnpm test` (Vitest with coverage)        |
| 7   | Comments           | Comments and suppressions in the code                    | `tests/test_no_comments.py`                                                | ESLint rule `local/no-comments`           |
| 8   | Dependencies       | Dependencies with known vulnerabilities                  | `uv audit --locked --preview-features audit-command`                       | `pnpm audit --audit-level high`           |
| 9   | Secrets            | Credentials committed to the history                     | `uvx --python 3.15 pre-commit run secrets --all-files --hook-stage manual` | same                                      |
| 10  | Weakened checks    | Skipped or deleted tests, lowered thresholds             | `sh scripts/no-weakening.sh`                                               | same                                      |

## Coverage
- The floor is declared **only in the tool config**, never in the pipeline.
- The threshold is 80% and counts branches, not just lines: `branch = true` with `fail_under = 80` in Python, and the 80 thresholds in the Vitest config, `branches` included. A test that runs every line but never takes the other side of an `if` does not reach it.
- In brownfield the floor starts at the value measured today and only goes up. The gap against 80 is recorded as debt with a plan to close it.

## Code shape
- **Illegal states:** model data so an invalid combination does not type-check: one type per state, not flags and optional fields that can contradict each other.
- **Deep modules:** one module, one small public interface. Callers never have to run its steps in the right order.
- **One way, no leftovers:** a replacement migrates every caller and deletes the old code in the same pull request. If it cannot, stop and ask.
- **Invariants:** where stored data changes, check what must always hold and raise if it does not. Never `assert`, which `python -O` removes.
- **No silent fallbacks:** an error is handled where there is a real way to recover, by its specific type, or it is raised. Never a catch that swallows it or returns a default without a `WARN`.

## Tests
- **Unit:** every business rule, branch and error path, no I/O.
- **Integration:** every endpoint, command or job gets at least one test through its public entry point, with a real local database when it uses one and only third-party services faked. Marked with `-m integration`.
- **E2E:** optional, only the key flows.
- **Hermetic and parallel:** no shared state; `tmp_path`, ephemeral ports, zero network after sync, no ordering between tests. They must run the same from a clean clone. In Python, `pytest-xdist` (`-n auto`) runs them in parallel and `pytest-randomly` shuffles their order on every run; Vitest already runs test files in parallel.
- **Bug fix:** starts with a test that reproduces the bug. Without it, the fix is postponed.
- **The whole request:** a reproducing test proves one case. Before a change is called done, every requirement and every caller of the changed code has a check that covers it.
- **Behavior, not implementation:** tests assert what is observable. A flaky test goes to quarantine; it is not tolerated.
- **Test strength:** coverage shows that the code ran, not that a test would notice it breaking. Before a change is called done, mutation testing runs on the code it touched (`uv run mutmut run`, `pnpm exec stryker run`), and each surviving mutant gets the missing assertion or a reason in the pull request. It is not a CI gate: it costs one test run per mutant.
- **Properties:** parsers, serialization, calculations and validation get, besides examples, a property test that states an invariant (`parse(dump(x)) == x`, a discount never raises the price): Hypothesis in Python, `@fast-check/vitest` in Node. The minimal counterexample it prints becomes a fixed example test.
- **Rewrites and migrations:** proven by differential, not by reading. The old implementation stays as the oracle, both receive the same inputs and the outputs must match exactly; a difference is a bug until it is explained. An updated snapshot is reviewed like code: regenerating it to turn green is weakening a test.
- **Done means seen working:** green tests are necessary, not sufficient. A UI change is checked in a real browser (`playwright-cli`), and a CLI or API change is run once end to end, before it is called done. The evidence is chosen before the fix: what would convince a reviewer (a recording of the flow, a trace, the command and its output), and the agent delivers that artifact. "Tests passed" is not evidence. How to start the app, check that it is up, drive its main flow and collect that evidence lives in one `verify` skill inside the repo, so no session has to rediscover it.

## Structure
- **Common root:** `README.md`, `AGENTS.md`, `.pre-commit-config.yaml`, pipeline, `.gitignore`, manifest with lockfile and pinned runtime.
- **Hooks:** lint, format and secrets run on every commit, and the commit message is checked against Conventional Commits. A hook can be skipped, so CI is the backstop.
- **CI:** on every push and pull request, the same gates in the same order, with the runtime read from the pin files. The clone includes the history, which the secrets gate scans.

## Observability
Goal: reconstruct an incident from a single id.
- **Trace context:** OpenTelemetry with the W3C `traceparent` header. The `trace_id` is generated at the edge when the request brings none, propagated in-process by the OpenTelemetry context (`contextvars` in Python) and sent on every outgoing call.
- **JSON logs:** `trace_id` of the active span, `level`, `ts` (UTC) and `event` (`structlog` in Python). Never free text; one event per line.
- **Redaction:** PII and secrets are redacted before emitting, prompts included.
- **Levels:** `ERROR` is what nobody handled and someone must open; what was handled (retry, fallback) is `WARN`; `DEBUG` is off or sampled in production.
- **Business events:** stable name `domain.fact` and no PII. They do not replace the log.
- **Sampling and alerts:** sample `DEBUG` and high traffic, never `ERROR`. Alerts go on latency (p95) and error rate, not just on exceptions.
- **Readable by the agent:** in development every process logs to one place the agent can read, outgoing email and webhooks included, and each task is one command (`pnpm <script>`, `uv run <command>`).
- **Anti-patterns:** logging instead of raising, logging PII, everything at `ERROR`, double logging per layer.

## Documentation
Minimal: an agent reads the code directly, so the documentation does not repeat it.
- **`README.md`:** what it is, how to install, run and test.
- **`AGENTS.md`:** real structure, per-folder convention and the code rules for agents. Short (under about 1k tokens, pointers rather than prose) and pruned with each new model: smarter models need fewer instructions. A rule stays only if it earns its place: run a few representative tasks with it and without it; if the result does not change, delete it or turn it into a check.
- **Public API:** one-line docstring in Python and JSDoc in TS. It is the only comment allowed.
- **ADR (Architecture Decision Record, in `docs/decisions.md`):** only for structural or hard-to-reverse decisions. Short: context, decision and rejected alternatives. They are not rewritten: a new one supersedes the old one.
- **One fact, one owner:** if a table lives in two files, it drifts.
- **No ghost documentation:** no skeletons with `TODO`.
- **Same commit:** documentation is written with the code, not afterwards.

## Commits and delivery
- Conventional Commits, checked by the `commit-msg` hook, and SemVer.
- A refactor is never mixed into an adoption or retrofit commit.

## Optional, when it applies
Not required from day one. Each practice is adopted when its condition holds, and the reason is written in `AGENTS.md`.
- **Read-only tests for the implementer:** when one agent or model writes the tests and another writes the code. The tests land in their own commit first, and the implementer's harness denies it edits to test paths (in Claude Code, an `Edit(...)` deny rule under `permissions`). An implementer that can edit the tests learns to make them pass instead of making the code right.
- **Architecture gate:** when the code has layers or domains whose dependencies must go one way. `import-linter` (Python) or `dependency-cruiser` (Node) joins the gates, and its error message says how to fix the violation, because the agent is the one reading it.
- **Sandbox:** when an agent runs unattended. It runs in the harness sandbox with a network allowlist, in its own git worktree.
- **Autonomous loop:** when an agent works through a list on its own. The list is finite, and each item runs in a fresh session with its state in files and git. A check the agent cannot edit decides whether an item is done, never the agent's own judgment. Turns, spend and failed attempts have a hard cap, and the loop never merges.
- **Review by another agent:** when an agent reviews a pull request. It starts from a clean context with the request and the diff, not the author's reasoning, and each finding names the file, the line and how to reproduce it. A different model may catch other bugs, but not always. Its review is advice, never the gate.
- **Code owners:** when more than one person reviews. `CODEOWNERS` routes human review to the tests and to what costs most when it fails: auth, permissions, payments and user data.

## When to stop and ask
- The structure contradicts the gates and fixing it moves half the repo. Do not force it or half-do it: report the real scope of the move.
- A gate only passes if it is weakened.
- A test or check looks wrong, contradicts the request or cannot be met. Report it with the evidence; never edit it, skip it or write code only to satisfy it.
- There is a lockfile conflict, or a dependency does not resolve under the pinned runtime.
- A secret shows up in the history: it is rotated first. Deleting the file does not fix it.
- The CI platform or the VCS host is unknown.

**Report the blocker. Never weaken anything silently.**

## Enforcement ladder
From strongest to weakest: **architecture** (the error is impossible by design) > **lint, types and tests** (the gate fails) > **rules and skills** (an agent can ignore them) > **human review** (last resort). When an agent gets something wrong, first find the file it copied and fix that example; a new rule comes only if the code was not the cause. A mistake a tool can detect goes straight to a check: write the guard, watch it fail (RED), fix the cause and clean up the existing instances until it passes. One that needs judgment becomes a line in `AGENTS.md` only the second time it is corrected.

## Adoption and audit
- **New project:** this document lives in the repo from the start, and the gates are green before any domain code is written.
- **Existing repo:** add this document to the repo and ask the agent to apply it. First a read-only audit, where each `broken` comes with the command and its real output; nothing is fixed while auditing. Then a retrofit with one commit per step: reproducibility → lint, format and hooks → types (`src/` first) → tests and floor → comment, suppression and dead code cleanup → dependency audit → CI → structure, docs and observability.
- **Verdict:** per area (reproducibility, gates, hooks and CI, structure and docs, observability, tests, delivery), each one `green`, `missing` or `broken`. A gate that does not pass, does not pass.
