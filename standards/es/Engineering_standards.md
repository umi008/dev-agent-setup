# Engineering Standards

## Idea central
Un estándar único para que todo proyecto arranque con calidad y observabilidad resueltas. La herramienta se puede cambiar con una razón escrita; lo que cada gate detecta, no. Una regla vale lo que vale su mecanismo: lo que no se ejecuta se degrada a texto y se ignora. Está pensado para agentes, que copian lo que ven: un comentario viejo o una supresión se multiplican, y la revisión humana no escala.

## Reglas duras (MUST / NEVER)
Lockfile commiteado e instalación con `--locked` / `--frozen-lockfile`; dependencias solo con `uv add` / `pnpm add`, nunca editando un lockfile ni activando un venv a mano. Las defensas de supply chain del gestor quedan activas: `minimumReleaseAge` y `blockExoticSubdeps` de pnpm nunca se bajan ni se desactivan. Los secretos nunca entran al repo: `.env` va en `.gitignore`, `.env.example` lista solo los nombres, y los valores vienen del entorno. Tipos strict en verde y coverage de 80%, sin bajarlos para ponerse en verde. Un concern por commit, con los tests junto al código, y nunca `--no-verify`, `--force`, `|| true` ni marcadores de skip. Cero comentarios (el porqué va en nombres, tests o ADR; solo docstrings o JSDoc de API pública) y cero workarounds o supresiones (`noqa`, `type: ignore`, `ty: ignore`, `@ts-ignore`, `eslint-disable`, `pragma`, `fmt: off`): se arregla la causa, y si hoy no se puede, se detiene y se pregunta. Un patrón, una forma: se copia el ejemplo existente. Nada se declara "verde" sin correr los gates y mostrar su salida.

## Versiones
Siempre LTS o la última estable, nunca versiones experimentales (alpha, beta, RC, nightly) a menos que el usuario lo pida explícitamente.
- **Python:** 3.15 fijo, no un rango. Un minor nuevo se adopta cuando las herramientas de los gates lo soportan.
- **Node:** la LTS activa; nunca un major impar, que no llega a LTS.
- **pnpm:** la última estable (`pnpm self-update`).
- **Librerías y hooks:** las resuelve el gestor (`uv add`, `pnpm add`, `pre-commit autoupdate`), nunca versiones escritas a mano.
- **Pin:** el runtime y el gestor de paquetes se fijan en el repo y los escribe la herramienta, nunca a mano: `.python-version`, y en `package.json` `devEngines` y `packageManager` (`pnpm runtime set node lts`, `pnpm self-update`). El CI lee esos archivos y nunca duplica la versión.
- **Actualizaciones:** un bot (Renovate o Dependabot) abre los pull requests de actualización de dependencias y los gates los validan.
- **Excepción escrita:** `uv audit` es una función preview de uv. Es la única herramienta experimental que usa el estándar, porque es la auditoría de dependencias nativa de uv; cuando sea estable, se quita `--preview-features audit-command`.

## Gates

| #   | Gate               | Qué detecta                                               | Python                                                                     | Node / React (pnpm)                       |
| --- | ------------------ | --------------------------------------------------------- | -------------------------------------------------------------------------- | ----------------------------------------- |
| 1   | Gestor de paquetes | Entornos distintos entre dev y CI                         | `uv sync --locked`                                                         | `pnpm install --frozen-lockfile`          |
| 2   | Lint               | Imports sin usar, nombres indefinidos, patrones inseguros | `uv run ruff check .`                                                      | `pnpm lint` (ESLint, `--max-warnings 0`)  |
| 3   | Formato            | Estilo inconsistente; se verifica, no solo se aplica      | `uv run ruff format --check .`                                             | `pnpm format:check` (Prettier)            |
| 4   | Tipos              | Tipos mal usados                                          | `uv run ty check src` (strict)                                             | `pnpm typecheck` (`tsc --noEmit`, strict) |
| 5   | Código muerto      | Código que nadie llama y un agente copiaría               | `uv run vulture src`                                                       | no se exige                               |
| 6   | Tests y coverage   | Regresiones y tests que pasan sin probar nada             | `uv run pytest -n auto -m "not slow and not e2e" --cov=src`                | `pnpm test` (Vitest con coverage)         |
| 7   | Comentarios        | Comentarios y supresiones en el código                    | `tests/test_sin_comentarios.py`                                            | regla ESLint `local/no-comments`          |
| 8   | Dependencias       | Dependencias con vulnerabilidades conocidas               | `uv audit --locked --preview-features audit-command`                       | `pnpm audit --audit-level high`           |
| 9   | Secretos           | Credenciales commiteadas en el historial                  | `uvx --python 3.15 pre-commit run secrets --all-files --hook-stage manual` | igual                                     |
| 10  | Checks debilitados | Tests saltados o borrados, umbrales más bajos             | `sh scripts/no-weakening.sh`                                               | igual                                     |

## Coverage
- El piso se declara **solo en la config de la herramienta**, nunca en el pipeline.
- El umbral es 80% y cuenta ramas, no solo líneas: `branch = true` con `fail_under = 80` en Python, y los umbrales de 80 en la config de Vitest, `branches` incluido. Un test que ejecuta cada línea pero nunca toma el otro lado de un `if` no lo alcanza.
- En brownfield el piso arranca en el valor medido hoy y solo sube. La brecha frente a 80 se registra como deuda con un plan de subida.

## Forma del código
- **Estados ilegales:** modela los datos para que una combinación inválida no pase el chequeo de tipos: un tipo por estado, no flags y campos opcionales que se puedan contradecir.
- **Módulos profundos:** un módulo, una interfaz pública pequeña. Quien lo llama nunca tiene que ejecutar sus pasos en el orden correcto.
- **Una forma, sin restos:** un reemplazo migra a todos los que llaman al código viejo y lo borra en el mismo pull request. Si no se puede, para y pregunta.
- **Invariantes:** donde cambian datos guardados, verifica lo que siempre debe cumplirse y lanza un error si no se cumple. Nunca `assert`, que `python -O` elimina.
- **Sin fallbacks silenciosos:** un error se maneja donde hay una forma real de recuperarse, por su tipo específico, o se lanza. Nunca un catch que se lo traga o devuelve un valor por defecto sin un `WARN`.

## Tests
- **Unit:** cada regla de negocio, rama y ruta de error, sin I/O.
- **Integration:** cada endpoint, comando o job tiene al menos un test por su punto de entrada público, con una base de datos local real cuando usa una y solo los servicios de terceros simulados. Se marca con `-m integration`.
- **E2E:** opcional, solo los flujos importantes.
- **Herméticos y paralelos:** sin estado compartido, con `tmp_path`, puertos efímeros, cero red tras el sync y sin orden entre tests. Deben correr igual desde un clon limpio. En Python, `pytest-xdist` (`-n auto`) los corre en paralelo y `pytest-randomly` baraja su orden en cada corrida; Vitest ya corre los archivos de test en paralelo.
- **Bug fix:** empieza con un test que reproduce el bug. Sin ese test, el fix está pospuesto.
- **Todo lo pedido:** un test que reproduce el bug prueba un caso. Antes de dar un cambio por hecho, cada requisito y cada lugar que llama al código cambiado tiene un check que lo cubre.
- **Comportamiento, no implementación:** los tests afirman lo observable. Un test flaky pasa a cuarentena, no se tolera.
- **Fuerza de los tests:** el coverage muestra que el código corrió, no que un test notaría si se rompe. Antes de dar un cambio por hecho, el mutation testing corre sobre el código que tocó (`uv run mutmut run`, `pnpm exec stryker run`), y cada mutante que sobrevive recibe la aserción que falta o una razón en el pull request. No es un gate de CI: cuesta una corrida de tests por mutante.
- **Propiedades:** parsers, serialización, cálculos y validación llevan, además de ejemplos, un test de propiedad que enuncia un invariante (`parse(dump(x)) == x`, un descuento nunca sube el precio): Hypothesis en Python, `@fast-check/vitest` en Node. El contraejemplo mínimo que imprime se vuelve un test de ejemplo fijo.
- **Reescrituras y migraciones:** se prueban por diferencial, no leyendo. La implementación vieja queda como oráculo, las dos reciben las mismas entradas y las salidas deben coincidir exactamente; una diferencia es un bug hasta que se explica. Un snapshot actualizado se revisa como código: regenerarlo para ponerlo en verde es debilitar un test.
- **Hecho es visto funcionando:** los tests en verde son necesarios, no suficientes. Un cambio de UI se revisa en un navegador real (`playwright-cli`), y un cambio de CLI o API se corre una vez de punta a punta, antes de darlo por hecho. La evidencia se decide antes del fix: lo que convencería a quien revisa (una grabación del flujo, un trace, el comando y su salida), y el agente entrega ese artefacto. "Los tests pasaron" no es evidencia. Cómo arrancar la app, comprobar que está arriba, recorrer su flujo principal y juntar esa evidencia vive en una skill `verify` dentro del repo, para que ninguna sesión tenga que redescubrirlo.

## Estructura
- **Raíz común:** `README.md`, `AGENTS.md`, `.pre-commit-config.yaml`, pipeline, `.gitignore`, manifiesto con lockfile y runtime pineado.
- **Hooks:** lint, formato y secretos corren en cada commit, y el mensaje del commit se verifica contra Conventional Commits. Un hook se puede saltar, así que el CI es el respaldo.
- **CI:** en cada push y pull request, los mismos gates en el mismo orden, con el runtime leído de los archivos de pin. El clon incluye el historial, que el gate de secretos escanea.

## Observabilidad
Objetivo: reconstruir un incidente con un solo id.
- **Contexto de traza:** OpenTelemetry con el header W3C `traceparent`. El `trace_id` se genera en el borde cuando la petición no trae uno, se propaga dentro del proceso con el contexto de OpenTelemetry (`contextvars` en Python) y viaja en cada llamada saliente.
- **Logs JSON:** `trace_id` del span activo, `level`, `ts` (UTC) y `event` (`structlog` en Python). Nunca texto libre; un evento por línea.
- **Redacción:** PII y secretos se redactan antes de emitir, prompts incluidos.
- **Niveles:** `ERROR` es lo que nadie manejó y alguien debe abrir; lo manejado (retry, fallback) es `WARN`; `DEBUG` va apagado o muestreado en producción.
- **Eventos de negocio:** nombre estable `dominio.hecho` y sin PII. No reemplazan al log.
- **Sampling y alertas:** se muestrea `DEBUG` y el tráfico alto, nunca `ERROR`. Las alertas van sobre latencia (p95) y tasa de error, no solo sobre excepciones.
- **Legible para el agente:** en desarrollo todo proceso loguea a un solo lugar que el agente puede leer, correos y webhooks salientes incluidos, y cada tarea es un comando (`pnpm <script>`, `uv run <comando>`).
- **Anti-patrones:** loguear en vez de lanzar, loguear PII, todo en `ERROR`, doble logging por capa.

## Documentación
Mínima: un agente lee el código directamente, así que la documentación no lo repite.
- **`README.md`:** qué es, cómo instalar, correr y testear.
- **`AGENTS.md`:** estructura real, convención por carpeta y las reglas de código para agentes. Corto (menos de unos 1k tokens, punteros en vez de prosa) y se recorta con cada modelo nuevo: los modelos más capaces necesitan menos instrucciones. Una regla se queda solo si se gana el lugar: se corren unas tareas representativas con ella y sin ella; si el resultado no cambia, se borra o se vuelve un check.
- **API pública:** docstring de una línea en Python y JSDoc en TS. Es el único comentario permitido.
- **ADR (Architecture Decision Record, en `docs/decisiones.md`):** solo para decisiones estructurales o difíciles de revertir. Cortos: contexto, decisión y alternativas descartadas. No se reescriben: uno nuevo supersede al viejo.
- **Un dato, un dueño:** si una tabla vive en dos archivos, diverge.
- **Sin documentación fantasma:** no hay esqueletos con `TODO`.
- **Mismo commit:** la documentación se escribe con el código, no después.

## Commits y entrega
- Conventional Commits, verificados por el hook `commit-msg`, y SemVer.
- Nunca se mezcla un refactor con un commit de adopción o retrofit.

## Opcional, cuando aplica
No se exige desde el día uno. Cada práctica se adopta cuando se cumple su condición, y la razón se escribe en `AGENTS.md`.
- **Tests de solo lectura para quien implementa:** cuando un agente o modelo escribe los tests y otro escribe el código. Los tests entran primero en su propio commit, y el harness de quien implementa le niega editar rutas de tests (en Claude Code, una regla `Edit(...)` de deny bajo `permissions`). Quien implementa y puede editar los tests aprende a hacerlos pasar en vez de dejar el código bien.
- **Gate de arquitectura:** cuando el código tiene capas o dominios cuyas dependencias deben ir en un solo sentido. `import-linter` (Python) o `dependency-cruiser` (Node) se suma a los gates, y su mensaje de error dice cómo arreglar la violación, porque quien lo lee es el agente.
- **Sandbox:** cuando un agente corre sin supervisión. Corre en el sandbox del harness con una allowlist de red, en su propio git worktree.
- **Loop autónomo:** cuando un agente avanza solo por una lista. La lista es finita, y cada punto corre en una sesión nueva con su estado en archivos y git. Un check que el agente no puede editar decide si un punto está hecho, nunca su propio juicio. Los turnos, el gasto y los intentos fallidos tienen un tope duro, y el loop nunca mergea.
- **Revisión con otro agente:** cuando un agente revisa un pull request. Empieza con un contexto limpio, con lo pedido y el diff, no con el razonamiento del autor, y cada hallazgo dice el archivo, la línea y cómo reproducirlo. Un modelo distinto puede encontrar otros bugs, pero no siempre. Su revisión es un consejo, nunca el gate.
- **Code owners:** cuando revisa más de una persona. `CODEOWNERS` dirige la revisión humana a los tests y a lo que más cuesta cuando falla: auth, permisos, pagos y datos de usuarios.

## Cuándo detenerse y preguntar
- La estructura contradice los gates y arreglarla mueve medio repo. No se fuerza ni se hace a medias: se reporta el alcance real del movimiento.
- Un gate solo pasa si se debilita.
- Un test o check parece equivocado, contradice lo pedido o no se puede cumplir. Se reporta con la evidencia; nunca se edita, se salta ni se escribe código solo para satisfacerlo.
- Hay conflicto de lockfile, o una dependencia no resuelve bajo el runtime pineado.
- Aparece un secreto en el historial: primero se rota. Borrar el archivo no lo arregla.
- No se conoce la plataforma de CI ni el host de VCS.

**Se reporta el bloqueo. Nunca se debilita en silencio.**

## Escala de enforcement
De más fuerte a más débil: **arquitectura** (el error es imposible por diseño) > **lint, tipos y tests** (el gate falla) > **reglas y skills** (un agente puede ignorarlas) > **revisión humana** (último recurso). Cuando un agente se equivoca, primero se busca el archivo que copió y se arregla ese ejemplo; una regla nueva solo entra si la causa no estaba en el código. Un error que una herramienta puede detectar va directo a un check: se escribe el guard, se ve fallar (RED), se arregla la causa y se limpian las instancias hasta que pase. Uno que requiere criterio se vuelve una línea en `AGENTS.md` solo la segunda vez que se corrige.

## Adopción y auditoría
- **Proyecto nuevo:** este documento vive en el repo desde el inicio, y los gates quedan en verde antes de escribir código de dominio.
- **Repo existente:** se agrega este documento al repo y se le pide al agente que lo aplique. Primero una auditoría de solo lectura, donde cada `roto` lleva el comando y su salida real; no se arregla nada mientras se audita. Después, un retrofit con un commit por paso: reproducibilidad → lint, formato y hooks → tipos (`src/` primero) → tests y piso → limpieza de comentarios, supresiones y código muerto → auditoría de dependencias → CI → estructura, docs y observabilidad.
- **Veredicto:** por área (reproducibilidad, gates, hooks y CI, estructura y docs, observabilidad, tests, entrega), cada una `verde`, `falta` o `roto`. Un gate que no pasa, no pasa.
