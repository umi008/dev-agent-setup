# Config de referencia

Cada snippet se probó el 2026-10-14 y de nuevo el 2026-10-20 en proyectos mínimos (Python, y React con Vite): los gates pasan en verde, y las verificaciones de cero comentarios, coverage, dependencias, secretos y mensaje de commit fallan cuando deben. Los snippets de fuerza de tests (branch coverage, mutmut, Stryker, Hypothesis y fast-check) se corrieron el 2026-11-28 sobre una función con un test débil: el branch coverage bajó de 100% con todas las líneas cubiertas, los mutantes sobrevivieron, y ambos desaparecieron cuando las aserciones fueron reales. El 2026-12-04 los snippets de React pasaron lint, formato y typecheck en Node 26.14.0 con `@types/node@26`, los snippets de Python y los hooks pasaron en Python 3.15.2, y el snippet de ty se corrió con ty 1.1.0: falla ante un tipo de retorno incorrecto, un argumento de tipo omitido y una división entre cero, y pasa con código limpio. El 2026-12-08 vulture 2.16 se corrió en Python 3.15.2: falla ante una función que solo llama su test y pasa cuando se borra.

## Python

`.python-version`
```
3.15
```

`pyproject.toml`
```toml
[project]
name = "mi-servicio"
version = "0.1.0"
description = "Qué hace el servicio, en una línea"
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
markers = ["integration: wiring real", "slow: lento", "e2e: flujo completo"]

[tool.coverage.run]
source = ["src"]
branch = true

[tool.coverage.report]
fail_under = 80

[tool.mutmut]
source_paths = ["src/"]
```

`tests/test_sin_comentarios.py`: falla ante cualquier comentario, incluidas las supresiones (`noqa`, `type: ignore`, `ty: ignore`).
```python
import tokenize
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def test_sin_comentarios() -> None:
    offenders = []
    for folder in ("src", "tests"):
        for path in (ROOT / folder).rglob("*.py"):
            with path.open("rb") as handle:
                for token in tokenize.tokenize(handle.readline):
                    if token.type == tokenize.COMMENT:
                        offenders.append(f"{path.relative_to(ROOT)}:{token.start[0]}")
    assert not offenders, offenders
```

`requires-python` es `==3.15.*`, no `>=3.15`: un rango contradiría el pin.

Primer uso: `uv lock && uv sync --locked`. Después, los gates de la tabla.

- **`pytest-xdist` y `pytest-randomly`** convierten «herméticos y paralelos» en un gate: `-n auto` reparte los tests en un worker por CPU y el orden cambia en cada corrida. Un test que depende de otro falla tarde o temprano; la corrida imprime `Using --randomly-seed=<n>`, y pasar ese flag reproduce el orden.
- **El branch coverage baja el número.** Con `branch = true` el mismo `fail_under` cuenta también las ramas no tomadas, así que un proyecto que estaba en 80% puede bajar en la primera corrida. En brownfield, el piso arranca en el valor nuevo.
- **Mutation testing: `uv run mutmut run`, y después `uv run mutmut results`** lista los mutantes que sobreviven y `uv run mutmut show <nombre>` imprime el cambio que ningún test notó. `mutmut run` sale con 0 aunque haya sobrevivientes, por eso es una verificación antes de dar un cambio por hecho y no un gate. Trabaja sobre una copia en `mutants/`: esa carpeta va en `.gitignore`, y `testpaths = ["tests"]` evita que pytest recoja los tests copiados.
- **Los tipos strict son ty más ruff.** ty no tiene un interruptor `strict`: `all = "error"` enciende todas las reglas, incluidas las opcionales (`missing-type-argument`, `division-by-zero`, `possibly-missing-attribute`), y sube los avisos a errores. ty infiere los tipos de las funciones sin anotar en vez de rechazarlas, así que las reglas `ANN` de ruff son las que exigen las anotaciones, como hacía `strict` en mypy. ty no tiene plugins: un proyecto que depende de un plugin de mypy (Django, el plugin de pydantic) se queda en mypy y lo deja escrito como excepción.
- **`vulture` revisa solo `src`.** Agregar `tests` escondería el código que solo usa su propio test. No ve lo que llama un framework, como una ruta de FastAPI o un campo de pydantic: eso va en `[tool.vulture]`, como `ignore_decorators = ["@router.*"]` e `ignore_names = ["total"]`. Nada más va ahí; el código muerto se borra, y una whitelist que lo esconde es una supresión.
- **Los fallbacks silenciosos son un error de lint.** `BLE001` rechaza un `except Exception` que no lanza ni loguea la excepción, y `S110` y `S112` rechazan un `except` con solo `pass` o `continue`; en TypeScript, `no-empty` rechaza un `catch` vacío. Se corrió el 2027-01-01 con ruff 0.17.8. No ven una excepción específica que se ignora (`except OSError: pass`).
- **`uv audit` es una preview de uv.** `--preview-features audit-command` la acepta de forma explícita y silencia el aviso; `--locked` audita el lockfile commiteado. Falla ante cualquier vulnerabilidad conocida, y `uv lock --upgrade-package <nombre>` lleva el paquete a una versión corregida.

## Frontend (Node / React)

Setup. Nadie teclea una versión: `pnpm init` escribe el pin de pnpm y `pnpm runtime set` escribe el de Node.
```bash
pnpm init
pnpm runtime set node lts
pnpm add react react-dom
pnpm add -D typescript@6 vite @vitejs/plugin-react vitest @vitest/coverage-v8 jsdom @testing-library/react @testing-library/dom @types/react @types/react-dom @types/node@26 eslint typescript-eslint eslint-plugin-react-hooks prettier fast-check @fast-check/vitest @stryker-mutator/core @stryker-mutator/vitest-runner
```

`package.json` (solo lo relevante; las versiones son las que escribieron las herramientas el día de la prueba)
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

`.prettierignore`: `coverage`, `dist`, `reports` y `pnpm-lock.yaml`. `.gitignore`: `node_modules`, `coverage`, `dist`, `reports`, `.stryker-tmp` y `.env`.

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

`stryker.config.json`: mutation testing. `incremental` vuelve a correr solo los mutantes cuyo código o tests cambiaron desde la última corrida.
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

`tests/main.test.tsx`: el entrypoint se prueba, no se excluye del coverage.
```tsx
import { screen } from "@testing-library/react";
import { expect, test } from "vitest";

test("mounts the app in #root", async () => {
  document.body.innerHTML = '<div id="root"></div>';
  await import("../src/main");
  expect((await screen.findByRole("button")).textContent).toBe("Count: 0");
});
```

`eslint.config.js`: regla local que prohíbe todo comentario salvo JSDoc.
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

- **pnpm, no npm.** pnpm fija su propia versión y la de Node en `package.json` y el lockfile, y las descarga si faltan; npm solo valida `devEngines`. `pnpm self-update` sube el pin de pnpm a la última.
- **`noInlineConfig` es obligatorio.** Sin él, `/* eslint-disable */` apaga la propia `local/no-comments` y el gate no lo ve. Con él, ESLint ignora la directiva, la reporta y `--max-warnings 0` falla.
- **TypeScript 6, no 7.** El 2026-12-04 `typescript-eslint` 8.74.0 sigue exigiendo `typescript <6.1.0`. Cuando soporte el 7, se sube.
- **Hace falta `@types/node`.** `vitest/config` referencia tipos de Node y `tsc` falla sin ellos. Su major debe ser el del pin de Node: cuando `pnpm runtime set node lts` escribe un major nuevo, el `@types/node` que le corresponde va en el mismo commit.
- **`pnpm audit --audit-level high`** es el gate de dependencias: falla ante avisos de severidad alta y crítica.
- **Las defensas de supply chain están activas.** Desde pnpm 11, `minimumReleaseAge` (un día) salta las versiones publicadas en las últimas 24 horas y `blockExoticSubdeps` rechaza dependencias transitivas desde git o URLs de tarball. El 2026-10-20 `pnpm add` resolvió `typescript-eslint` 8.71.2, no la 8.72.0 publicada el día anterior: es la defensa funcionando, no un lockfile viejo.
- **Testing Library necesita `tests/setup.ts`.** Sin globals no limpia entre tests y el segundo falla con "Found multiple elements".
- **`react-hooks`** es parte del gate de lint: falla ante un hook llamado de forma condicional.
- **Mutation testing: `pnpm exec stryker run`** imprime cada mutante que sobrevive con su archivo y línea. `plugins` hace falta con pnpm: sin él Stryker no encuentra el runner de Vitest (`Cannot find TestRunner plugin "vitest"`). El estado incremental vive en `reports/stryker-incremental.json` y la corrida trabaja en `.stryker-tmp`, así que ambos quedan fuera de git y de ESLint.
- **Tests de propiedad: `import { fc, test } from "@fast-check/vitest"`** y `test.prop([fc.double({ min: 0, max: 1e6, noNaN: true }), fc.boolean()])("never raises the price", (price, vip) => ...)`. Al fallar imprime el contraejemplo, por ejemplo `Counterexample: [2.5e-323,true]`.

## Hooks y secretos

`.pre-commit-config.yaml` para Python. El `rev` va vacío y lo llena `pre-commit autoupdate`.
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

Para Node, se cambia el bloque de ruff por hooks locales y se conserva el resto:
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

Instalar: `uvx --python 3.15 pre-commit autoupdate && uvx --python 3.15 pre-commit install`. Los hooks necesitan uv, también en proyectos Node.

- **Mensajes de commit.** `commitizen` corre en el hook `commit-msg` y rechaza cualquier mensaje fuera de Conventional Commits; `default_install_hook_types` hace que `pre-commit install` instale también ese hook, y `default_stages` evita que los demás hooks corran una segunda vez en él. Es un hook, no un gate de CI: qué commits verificar depende de cada host.

- **Dos hooks de gitleaks a propósito.** `gitleaks` escanea solo lo que está en staging: bloquea el commit, pero en CI no hay nada en staging, así que pasa aunque ya haya un secreto commiteado. `secrets` escanea el historial y es el gate que corre el CI.
- **Se rota, no se borra.** Quitar el archivo no limpia el historial; el hallazgo sigue hasta que se rota el secreto y se limpia el historial.
- **Se fija el Python de `uvx`.** Sin `--python`, un proyecto sin `.python-version` (Node) recibe el CPython más nuevo, que compiló una dependencia desde fuente en un contenedor limpio.

## CI

Ver [`ci.md`](ci.md).
