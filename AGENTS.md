# AGENTS.md — rules for working on this repository

This repo distributes agent configuration. For general engineering conduct, follow the standard this
repo ships: `standards/engineering-standards.md`. The points below are specific to editing the
repo itself.

## What this repo is

A personal, harness-agnostic agent setup shared publicly: one engineering standard, one
MCP list, one curated skill set, plus the few skills I write myself under `skills/<name>/`. Minimal on
purpose. No installer, no framework, no vendored skills.

## Ground rules

- **Never commit secrets.** No API keys, tokens, account ids, machine paths, or employer-internal
  names. MCP entries reference environment variables (`${TAVILY_API_KEY}`), never literals.
- **Nothing machine-specific.** If a file only makes sense on one laptop, it does not belong here.
- **Verify commands before documenting them.** Every CLI invocation in `README.md` or
  `skills/skills-catalog.md` must have been run — flags are not guessed. The `skills` CLI in particular takes
  one `-s` per skill; comma lists fail silently.
- **Cite primary sources for harness paths and config shapes.** They come from each harness's official
  docs, not from memory.
- **English only.** Code, identifiers and every document.
- **One naming style.** Files and folders are lowercase kebab-case, and each name says what the file
  holds. Only the names that tools look for stay in capitals: `AGENTS.md`, `SKILL.md`, `LICENSE` and the
  one `README.md`, at the root.

## Keep these in sync

A change in one place usually needs edits in the others:

| If you change | Also update |
| --- | --- |
| the skill set | the install commands **and** the inventory in `skills/skills-catalog.md` |
| a skill of your own under `skills/<name>/` | the "Own skills" table in `skills/skills-catalog.md`; run every command its `SKILL.md` documents before committing |
| `mcps/mcp-servers.md` | the MCP row in `README.md` and its credentials table |
| the directory layout | the layout tree in `README.md` |

## Non-goals

- An install script. Copying a few files is not worth a maintained installer.
- Vendoring skills. They stay upstream so `npx skills update -g` keeps working.
- Personal tooling: dashboards, hooks, status lines, employer-specific skills.
- CI. This repo is documents and a license — there is nothing to build or gate.
