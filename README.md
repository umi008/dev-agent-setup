<div align="center">

# Dev Agent Setup

**A portable, harness-agnostic baseline for AI coding agents.**

One engineering standard · one MCP list · one curated skill set.

Built to run alongside [Gentle AI](https://github.com/Gentleman-Programming/gentle-ai), the harness
layer I use — which is also where Context7 and Engram come from.

Works with **Pi** and **Claude Code** (the pair I recommend), OpenCode, Codex, Antigravity, Kilo Code,
Cursor, Gemini CLI, Oh My Pi, and anything else that reads an `AGENTS.md`-style rules file and speaks
MCP.

</div>

---

## What this is

Not a product and not a framework. It is **my personal working setup**, cleaned up and shared because
it may save you an afternoon. Nothing here is load-bearing for anyone but me — fork it, delete half of
it, keep the parts that fit.

Minimal on purpose: three documents, no installer, no vendored skills, no framework to learn. You can
read the whole thing in ten minutes.

## What you get

| Piece | What it is | Where |
| --- | --- | --- |
| **Engineering standard** | One short, enforceable standard — versions, gates, tests, structure, observability, docs — with adoption prompts and the config for every gate. Written for coding agents, so the rules are backed by gates that fail, not by prose. | [`standards/engineering-standards.md`](standards/engineering-standards.md) |
| **MCP servers** | The MCP servers I run and what each one is for: Tavily, Context7, Engram — with Exa and Firecrawl as drop-in alternatives to Tavily, and the Playwright MCP as an option next to the `playwright-cli` skill. | [`mcps/mcp-servers.md`](mcps/mcp-servers.md) |
| **Skills** | Agent skills, installed globally from their upstream repos with the `skills` CLI into `~/.agents/skills` and linked into `~/.claude/skills` for Claude Code, plus two of my own: `oss-contribute` turns open-source issues into PRs, and `github-sweep` clears what is pending on your GitHub. | [`skills/skills-catalog.md`](skills/skills-catalog.md) |

## Used with Gentle AI

This repo is one half of the setup; [**Gentle AI**](https://github.com/Gentleman-Programming/gentle-ai)
is the other. Gentle AI is the harness layer over [Pi](https://pi.dev): it plans, delegates to focused
subagents, reviews its own changes, and ships its own skills on top of the ones listed below. Into
Pi it goes with `pi install npm:gentle-pi`.

It is also where **Context7** and **Engram** come from — that is why `mcps/mcp-servers.md` lists them without
asking you to configure them by hand.

The two are independent. Everything here is plain documents, so you can take the standard, the MCP list
and the skills and skip Gentle AI entirely.

## Layout

```
.
├── README.md               this file
├── AGENTS.md               rules for working on this repo (not the standard you install)
├── LICENSE                 MIT
├── standards/
│   ├── engineering-standards.md
│   ├── adoption-prompts.md
│   └── examples/
│       ├── agents-example.md
│       ├── readme-example.md
│       ├── decisions-example.md
│       ├── gates-config.md
│       └── ci-script.md
├── mcps/
│   └── mcp-servers.md      the MCP servers I run
└── skills/
    ├── skills-catalog.md   install commands and inventory
    ├── oss-contribute/     my own skill: open-source issues to PRs
    └── github-sweep/       my own skill: pending GitHub work
```

## How to use it

### 1. The engineering standard

Copy `standards/engineering-standards.md` into your repo (root or `docs/`) and hand your coding
agent the matching prompt from `standards/adoption-prompts.md`: it configures the gates for Python (uv) or
Node/React (pnpm) and creates a short `README.md` and `AGENTS.md`. An existing repo gets a read-only
audit first, then a retrofit with one commit per step.

The stacks are Python 3.15 with [uv](https://docs.astral.sh/uv/) and Node/React with
[pnpm](https://pnpm.io/). [`standards/examples/`](standards/examples/) has a sample `AGENTS.md`,
`README.md` and ADR, the [config for each gate](standards/examples/gates-config.md) and a
[CI script](standards/examples/ci-script.md) for GitHub Actions, Azure Pipelines, AWS CodeBuild, Oracle
DevOps and Vercel. Both files say what was run, when, and the known limits.

### 2. MCP servers

[`mcps/mcp-servers.md`](mcps/mcp-servers.md) lists the servers and the canonical `mcpServers` block. Translate it to
whatever shape your harness expects: every server is a plain `npx` stdio process, so only the JSON and
TOML keys differ.

### 3. Skills

Skills are **not vendored** here. They are installed globally from their upstream repos with the
[`skills`](https://skills.sh) CLI. It writes to `~/.agents/skills/`, the directory Pi, OMP and most
other harnesses read, and links each skill into `~/.claude/skills/`, the only one Claude Code reads:

```bash
# run the commands in skills/skills-catalog.md, then:
npx skills ls -g
npx skills update -g -y
```

See [`skills/skills-catalog.md`](skills/skills-catalog.md) for the command set and the inventory. The skills I wrote
myself, such as `oss-contribute` and `github-sweep`, live in this repo and are linked from a clone instead; the same file
has the commands.

### Quick start (let an agent do it)

Open any coding agent — in any directory — and paste:

```text
Set up this machine from https://github.com/umi008/dev-agent-setup (read its files over the network;
raw.githubusercontent.com works well). Do exactly this:

1. Install the global skills by running every command in the "Install" section of skills/skills-catalog.md
   verbatim, and show me the result of `npx skills ls -g`.
2. Ask me if I also want the repo's own skills. If I do, clone the repo where I tell you and run the
   `ln` commands in the "Own skills" section from the root of the clone.
3. Read mcps/mcp-servers.md and tell me, for each server, how to declare it in the harness I am using.
   Inspect the environment only: never print secret values, never write them to a file.
4. Report what you installed and what I still have to configure by hand.

Constraints: use the published files as-is — do not modify the repository, do not invent extra files.
```

## Credentials

Nothing secret lives in this repo. Provide these yourself:

| Credential | How |
| --- | --- |
| **Your model provider** | Whatever your harness expects — OAuth login (`/login` in OMP, `claude` login, `codex login`) or an API key such as `ANTHROPIC_API_KEY` / `OPENROUTER_API_KEY` exported from your shell rc. |
| **Tavily** (web search) | `export TAVILY_API_KEY=...` in your shell rc. The MCP entry reads it from the environment — no key is stored here. Skip the server entirely if your harness already talks to Tavily natively. |
| **Exa or Firecrawl** (only if you swap Tavily) | `export EXA_API_KEY=...` or `export FIRECRAWL_API_KEY=...` in your shell rc. Exa's hosted server also runs keyless, with no key at all. |

Context7 and Playwright need no credentials.

## Notes

- **Editing this repo?** `AGENTS.md` at the root holds the conventions. It is not the standard you
  install — that one is `standards/engineering-standards.md`.
- **Claude Code and `AGENTS.md`.** Claude Code reads `AGENTS.md` since v2.1.277, but only when the
  project has no `CLAUDE.md`. If it has one, add the line `@AGENTS.md` to it.
- **Skills stay upstream.** `npx skills update -g` keeps them current instead of freezing a copy here.

## License

MIT — see [`LICENSE`](LICENSE). Take it, fork it, strip it down.
