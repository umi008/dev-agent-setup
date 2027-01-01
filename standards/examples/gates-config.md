# Reference config

Every snippet was tested on 2026-10-14 and again on 2026-10-20 in minimal projects (Python, and React with Vite): the gates pass green, and the zero-comments, coverage, dependency, secrets and commit-message checks fail when they should. The test-strength snippets (branch coverage, mutmut, Stryker, Hypothesis and fast-check) were run on 2026-11-28 against a function with a weak test: branch coverage dropped below 100% with every line covered, the mutants survived, and both disappeared once the assertions were real. On 2026-12-04 the React snippets passed lint, format and typecheck on Node 26.14.0 with `@types/node@26`, the Python snippets and hooks passed on Python 3.15.2, and the ty snippet was run with ty 1.1.0: it fails on a wrong return type, an omitted type argument and a division by zero, and passes on clean code. On 2026-12-08 vulture 2.16 was run on Python 3.15.2: it fails on a function only its test calls and passes once it is deleted.

## Python

`.python-version`
```
3.15
```

`pyproject.toml`
```toml
[project]
name = "my-service"
version = "0.1.0"
description = "What the service does, in one line"
requires-python = "==3.15.*"
dependencies = []

[dependency-groups]
dev = ["hypothesis", "mutmut", "pytest", "pytest-cov", "pytest-randomly", "pytest-xdist", "ruff", "ty", "vulture"]

[tool.ruff]
line-length = 100

[tool.ruff.lint]
extend-select = ["ANN", "BLE001", "S110", "S112"]

[tool.ty.rules]
all = "error"

[tool.pytest.ini_options]
pythonpath = ["src"]
testpaths = ["tests"]
markers = ["integration: real wiring", "slow: slow", "e2e: full flow"]

[tool.coverage.run]
source = ["src"]
branch = true

[tool.coverage.report]
fail_under = 80

[tool.mutmut]
source_paths = ["src/"]
```

`tests/test_no_comments.py`: fails on any comment, suppressions included (`noqa`, `type: ignore`, `ty: ignore`).
```python
import tokenize
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def test_no_comments() -> None:
    offenders = []
    for folder in ("src", "tests"):
        for path in (ROOT / folder).rglob("*.py"):
            with path.open("rb") as handle:
                for token in tokenize.tokenize(handle.readline):
                    if token.type == tokenize.COMMENT:
                        offenders.append(f"{path.relative_to(ROOT)}:{token.start[0]}")
    assert not offenders, offenders
```

`requires-python` is `==3.15.*`, not `>=3.15`: a range would contradict the pin.

First use: `uv lock && uv sync --locked`. Then, the gates from the table.

- **`pytest-xdist` and `pytest-randomly`** turn "hermetic and parallel" into a gate: `-n auto` spreads the tests over one worker per CPU and the order changes on every run. A test that depends on another one fails sooner or later; the run prints `Using --randomly-seed=<n>`, and passing that flag reproduces the order.
- **Branch coverage lowers the number.** With `branch = true` the same `fail_under` also counts the branches not taken, so a project that was at 80% can drop on the first run. In brownfield, the floor starts at the new value.
- **Mutation testing: `uv run mutmut run`, then `uv run mutmut results`** lists the surviving mutants and `uv run mutmut show <name>` prints the change that no test noticed. `mutmut run` exits 0 even with survivors, which is why it is a check before calling a change done and not a gate. It works on a copy in `mutants/`: that folder goes in `.gitignore`, and `testpaths = ["tests"]` keeps pytest from collecting the copied tests.
- **Strict types are ty plus ruff.** ty has no `strict` switch: `all = "error"` turns on every rule, the opt-in ones included (`missing-type-argument`, `division-by-zero`, `possibly-missing-attribute`), and promotes warnings to errors. ty infers the types of unannotated functions instead of rejecting them, so ruff's `ANN` rules are the ones that require the annotations, as `strict` did in mypy. ty has no plugins: a project that depends on a mypy plugin (Django, the pydantic plugin) stays on mypy and writes it down as an exception.
- **`vulture` scans `src` only.** Adding `tests` would hide code that only its own test uses. It does not see what a framework calls, such as a FastAPI route or a pydantic field: those go in `[tool.vulture]`, as `ignore_decorators = ["@router.*"]` and `ignore_names = ["total"]`. Nothing else goes there; dead code is deleted, and a whitelist that hides it is a suppression.
- **Silent fallbacks are a lint error.** `BLE001` rejects `except Exception` that does not raise or log the exception, and `S110` and `S112` reject `except` with only `pass` or `continue`; in TypeScript, `no-empty` rejects an empty `catch`. Run on 2027-01-01 with ruff 0.17.8. They do not see a specific exception that is ignored (`except OSError: pass`).
- **`uv audit` is a uv preview.** `--preview-features audit-command` accepts it explicitly and silences the warning; `--locked` audits the committed lockfile. It fails on any known vulnerability, and `uv lock --upgrade-package <name>` moves the package to a fixed version.

## Frontend (Node / React)

Setup. Nobody types a version: `pnpm init` writes the pnpm pin and `pnpm runtime set` writes the Node pin.
```bash
pnpm init
pnpm runtime set node lts
pnpm add react react-dom
pnpm add -D typescript@6 vite @vitejs/plugin-react vitest @vitest/coverage-v8 jsdom @testing-library/react @testing-library/dom @types/react @types/react-dom @types/node@26 eslint typescript-eslint eslint-plugin-react-hooks prettier fast-check @fast-check/vitest @stryker-mutator/core @stryker-mutator/vitest-runner
```

`package.json` (relevant parts only; the versions are what the tools wrote on the test date)
```json
{
  "type": "module",
  "private": true,
  "scripts": {
    "lint": "eslint . --max-warnings 0",
    "format:check": "prettier --check .",
    "typecheck": "tsc --noEmit",
    "test": "vitest run --coverage"
  },
  "devEngines": {
    "packageManager": { "name": "pnpm", "version": "12.26.0", "onFail": "download" },
    "runtime": { "name": "node", "version": "26.14.0", "onFail": "download" }
  },
  "packageManager": "pnpm@12.26.0"
}
```

`tsconfig.json`
```json
{
  "compilerOptions": {
    "target": "ES2023",
    "lib": ["ES2023", "DOM", "DOM.Iterable"],
    "module": "ESNext",
    "moduleResolution": "bundler",
    "jsx": "react-jsx",
    "strict": true,
    "noEmit": true
  },
  "include": ["src", "tests", "vite.config.ts"]
}
```

`.prettierignore`: `coverage`, `dist`, `reports` and `pnpm-lock.yaml`. `.gitignore`: `node_modules`, `coverage`, `dist`, `reports`, `.stryker-tmp` and `.env`.

`vite.config.ts`
```ts
import react from "@vitejs/plugin-react";
import { defineConfig } from "vitest/config";

export default defineConfig({
  plugins: [react()],
  test: {
    environment: "jsdom",
    setupFiles: ["tests/setup.ts"],
    coverage: {
      provider: "v8",
      include: ["src/**/*.{ts,tsx}"],
      thresholds: { lines: 80, functions: 80, statements: 80, branches: 80 },
    },
  },
});
```

`stryker.config.json`: mutation testing. `incremental` reruns only the mutants whose code or tests changed since the last run.
```json
{
  "testRunner": "vitest",
  "plugins": ["@stryker-mutator/vitest-runner"],
  "mutate": ["src/**/*.ts", "src/**/*.tsx"],
  "incremental": true,
  "reporters": ["clear-text", "progress"]
}
```

`tests/setup.ts`
```ts
import { cleanup } from "@testing-library/react";
import { afterEach } from "vitest";

afterEach(cleanup);
```

`tests/main.test.tsx`: the entrypoint is tested, not excluded from coverage.
```tsx
import { screen } from "@testing-library/react";
import { expect, test } from "vitest";

test("mounts the app in #root", async () => {
  document.body.innerHTML = '<div id="root"></div>';
  await import("../src/main");
  expect((await screen.findByRole("button")).textContent).toBe("Count: 0");
});
```

`eslint.config.js`: local rule that forbids every comment except JSDoc.
```js
import { defineConfig } from "eslint/config";
import reactHooks from "eslint-plugin-react-hooks";
import tseslint from "typescript-eslint";

const noComments = {
  meta: {
    type: "problem",
    schema: [],
    messages: { comment: "Only public API JSDoc is allowed." },
  },
  create(context) {
    return {
      Program() {
        for (const comment of context.sourceCode.getAllComments()) {
          const isJsdoc =
            comment.type === "Block" && comment.value.startsWith("*");
          if (!isJsdoc) {
            context.report({ loc: comment.loc, messageId: "comment" });
          }
        }
      },
    };
  },
};

export default defineConfig([
  { ignores: ["coverage", "dist", "reports", ".stryker-tmp"] },
  { linterOptions: { noInlineConfig: true } },
  tseslint.configs.recommended,
  reactHooks.configs.flat.recommended,
  {
    files: ["src/**/*.{ts,tsx}", "tests/**/*.{ts,tsx}"],
    plugins: { local: { rules: { "no-comments": noComments } } },
    rules: { "local/no-comments": "error", "no-empty": "error" },
  },
]);
```

- **pnpm, not npm.** pnpm pins itself and Node in `package.json` and the lockfile, and downloads them when missing; npm only validates `devEngines`. `pnpm self-update` bumps the pnpm pin to the latest.
- **`noInlineConfig` is mandatory.** Without it, `/* eslint-disable */` switches off `local/no-comments` itself and the gate does not see it. With it, ESLint ignores the directive, reports it and `--max-warnings 0` fails.
- **TypeScript 6, not 7.** On 2026-12-04 `typescript-eslint` 8.74.0 still requires `typescript <6.1.0`. Once it supports 7, bump it.
- **`@types/node` is needed.** `vitest/config` references Node types and `tsc` fails without them. Keep its major equal to the Node pin: when `pnpm runtime set node lts` writes a new major, the matching `@types/node` goes in the same commit.
- **`pnpm audit --audit-level high`** is the dependency gate: it fails on high and critical advisories.
- **Supply-chain defaults are on.** Since pnpm 11, `minimumReleaseAge` (one day) skips versions published in the last 24 hours and `blockExoticSubdeps` refuses transitive dependencies from git or tarball URLs. On 2026-10-20 `pnpm add` resolved `typescript-eslint` 8.71.2, not the 8.72.0 published the day before: that is the guard working, not a stale lockfile.
- **Testing Library needs `tests/setup.ts`.** Without globals it does not clean up between tests and the second one fails with "Found multiple elements".
- **`react-hooks`** is part of the lint gate: it fails on a hook called conditionally.
- **Mutation testing: `pnpm exec stryker run`** prints each surviving mutant with its file and line. `plugins` is needed under pnpm: without it Stryker does not find the Vitest runner (`Cannot find TestRunner plugin "vitest"`). The incremental state lives in `reports/stryker-incremental.json` and the run works in `.stryker-tmp`, so both stay out of git and out of ESLint.
- **Property tests: `import { fc, test } from "@fast-check/vitest"`** and `test.prop([fc.double({ min: 0, max: 1e6, noNaN: true }), fc.boolean()])("never raises the price", (price, vip) => ...)`. On failure it prints the counterexample, for example `Counterexample: [2.5e-323,true]`.

## Hooks and secrets

`.pre-commit-config.yaml` for Python. `rev` is left empty and `pre-commit autoupdate` fills it.
```yaml
default_install_hook_types: [pre-commit, commit-msg]
default_stages: [pre-commit]
repos:
  - repo: https://github.com/astral-sh/ruff-pre-commit
    rev: ""
    hooks:
      - id: ruff-check
      - id: ruff-format
  - repo: https://github.com/commitizen-tools/commitizen
    rev: ""
    hooks:
      - id: commitizen
  - repo: https://github.com/gitleaks/gitleaks
    rev: ""
    hooks:
      - id: gitleaks
      - id: gitleaks
        alias: secrets
        name: secrets (history)
        entry: gitleaks git --redact --verbose
        stages: [manual]
```

For Node, replace the ruff block with local hooks and keep the rest:
```yaml
  - repo: local
    hooks:
      - id: eslint
        name: eslint
        entry: pnpm lint
        language: system
        pass_filenames: false
      - id: prettier
        name: prettier
        entry: pnpm format:check
        language: system
        pass_filenames: false
```

Install: `uvx --python 3.15 pre-commit autoupdate && uvx --python 3.15 pre-commit install`. The hooks need uv, also in Node projects.

- **Commit messages.** `commitizen` runs on the `commit-msg` hook and rejects any message outside Conventional Commits; `default_install_hook_types` makes `pre-commit install` set up that hook too, and `default_stages` keeps the other hooks from running a second time on it. It is a hook, not a CI gate: which commits to check depends on each host.

- **Two gitleaks hooks on purpose.** `gitleaks` scans only the staged changes: it blocks the commit, but in CI nothing is staged, so it passes even with a secret already committed. `secrets` scans the history and is the gate that CI runs.
- **Rotate, do not delete.** Removing the file does not clear the history; the finding stays until the secret is rotated and the history is cleaned.
- **Pin the Python of `uvx`.** Without `--python`, a project with no `.python-version` (Node) gets the newest CPython, which built a dependency from source in a clean container.

## CI

See [`ci-script.md`](ci-script.md).
