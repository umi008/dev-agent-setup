# AGENTS.md

API de pedidos en Python 3.15. Estándar completo: `Engineering_standards.md`.

## Comandos
- Instalar: `uv sync --locked`
- Gates, en este orden:
  1. `uv run ruff check .`
  2. `uv run ruff format --check .`
  3. `uv run ty check src`
  4. `uv run vulture src`
  5. `uv run pytest -n auto -m "not slow and not e2e" --cov=src`
  6. `uv audit --locked --preview-features audit-command`
  7. `uvx --python 3.15 pre-commit run secrets --all-files --hook-stage manual`
  8. `sh scripts/no-weakening.sh`
- En un proyecto Node/React: `pnpm install --frozen-lockfile`, luego `pnpm lint`, `pnpm format:check`, `pnpm typecheck`, `pnpm test`, `pnpm audit --audit-level high` y los mismos dos últimos comandos.
- Antes de decir "verde", correr los gates y mostrar su salida.

## Estructura
```
src/app/
├── routers/    HTTP: recibe, valida y delega
├── services/   reglas de negocio
└── models/     contratos de datos, sin lógica
tests/          espeja src/
docs/decisiones.md
```

## Reglas para agentes
- Cero comentarios. El porqué va en nombres, tests o `docs/decisiones.md`. Solo docstring de una línea en la API pública.
- Cero workarounds y cero supresiones (`noqa`, `type: ignore`, `ty: ignore`, `pragma`, `fmt: off`): se arregla la causa.
- Dependencias solo con `uv add`. Nunca editar `uv.lock` a mano.
- Secretos nunca en el repo: `.env` va en `.gitignore`, `.env.example` lista solo los nombres.
- Un patrón, una forma: copiar el ejemplo existente.
- Un bug fix empieza con un test que lo reproduce.
- Un concern por commit, en Conventional Commits.

## Detente y pregunta
- Si un gate solo pasa debilitándolo (bajar `fail_under`, desactivar una regla).
- Si hay que borrar o reescribir tests existentes, o uno parece equivocado o imposible de cumplir.
- Si hay conflicto de lockfile o una dependencia no resuelve.
- Si aparece un secreto en el historial: se reporta, hay que rotarlo.
