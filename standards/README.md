# Engineering Standards

> One short, enforceable standard so every project starts with quality and observability already solved.

Written for coding agents, which copy what they see: a stale comment or a suppression multiplies, and
human review does not scale. Every rule is backed by a gate that fails, not by prose.

## What's inside

| What | Where |
| --- | --- |
| The standard | [`en/Engineering_standards.md`](en/Engineering_standards.md) |
| Adoption prompts | [`en/adopt.md`](en/adopt.md) |
| Examples and config | [`en/examples/`](en/examples/) |

The examples cover `AGENTS.md`, `README.md`, a short ADR, the tool config for each gate and a CI
script that runs on any Linux host (GitHub Actions, Azure Pipelines, AWS CodeBuild, Oracle DevOps,
Vercel).

## At a glance

Reproducible installs, ten gates, no suppressions, no secrets in the repo, and JSON logs with a
`trace_id`. Nothing is "green" until the gates run and their output is shown.

Stacks: Python 3.15 with [uv](https://docs.astral.sh/uv/), and Node/React with
[pnpm](https://pnpm.io/).

## Usage

1. Copy `en/Engineering_standards.md` into your repo — root or `docs/`.
2. Give your coding agent a prompt from `en/adopt.md`:
   - **New project:** configures the gates and creates `README.md` and `AGENTS.md`. No domain code
     until the gates are green.
   - **Existing repo:** a read-only audit with a verdict per area (`green`, `missing`, `broken`),
     then a retrofit with one commit per step.

## Verification

The config and the CI script were run in minimal Python and React projects, passing and failing. What was
run, when, and the known limits are in `en/examples/config.md` and `en/examples/ci.md`.

## License

[MIT](../LICENSE).
