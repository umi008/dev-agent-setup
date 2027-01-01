# Ejemplo de CI

La regla está en el estándar (Estructura): en cada push y pull request, los mismos gates en el mismo orden. Esta es una forma de cumplirla en cualquier host: el host corre un script y el script corre los gates.

El script se corrió primero en un contenedor Ubuntu limpio con solo `curl` y `git`. Esta versión se volvió a correr el 2026-10-20 contra proyectos mínimos de Python y React: los dos pasan, uno con un secreto commiteado falla en el último paso, y una dependencia vulnerable hace fallar la auditoría. El paso de `vulture` se agregó el 2026-12-08 y se corrió por separado. Los snippets de cada host se validaron contra su documentación y se parsearon, pero no se corrieron en los hosts.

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

El host solo necesita `curl`, `git` y un shell: `uv` descarga el Python de `.python-version`, y pnpm se descarga a sí mismo y a Node desde `package.json`. El script no lleva versiones propias.

- **`SHELL=/bin/bash`:** el instalador de pnpm aborta con `ERR_PNPM_UNKNOWN_SHELL` cuando `SHELL` no está definido, como pasa en un contenedor limpio.
- **Clon completo:** el gate de secretos escanea el historial, así que el checkout no puede ser superficial.
- **La auditoría necesita red.** `uv audit` y `pnpm audit` consultan bases de avisos de seguridad; corren después de los tests, que siguen sin red.

## `scripts/no-weakening.sh`

Compara la rama con `origin/main` y falla si se agrega un marcador de skip, only o fallo esperado, si hay menos tests que antes o si baja un umbral de coverage. En un push a `main` compara con el commit anterior, así que un push directo de varios commits solo se revisa contra el último. Otra base se pasa como primer argumento.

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

- **Las excepciones aprobadas quedan a la vista.** Cuando una persona aprueba quitar un test, el mensaje del commit lleva `Weakens-Checks: <razón>`; el script la imprime y pasa.
- **Lo que no ve:** una aserción borrada de un test que sigue ahí. Eso lo cubre el mutation testing.
- Se corrió el 2027-01-01 en repos desechables, con 18 casos que debían pasar o fallar.

## Hosts

Cada archivo solo llama al script.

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

AWS CodeBuild, `buildspec.yml`. En el source del proyecto, se pone Git clone depth en Full.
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

Vercel construye y despliega; no orquesta gates. El script se corre en el host que tiene el repo y se exige antes de mergear. Para además detener el build de Vercel cuando falla un gate, `vercel.json`:
```json
{ "buildCommand": "sh scripts/ci.sh && pnpm build" }
```

Si el host no está en la lista, el contrato no cambia: se corre `scripts/ci.sh` en un runner Linux con clon completo. Si no se conoce el host, se pregunta.
