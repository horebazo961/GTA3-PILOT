# PAEH OpenCode Agent Adapter — Informe de Implementación

**Proyecto:** GTA3-PILOT · **Runtime:** OpenCode 2.0.24 · **Fecha:** 2026-12-24
**Ventana de pruebas (UTC):** 21:00 – 22:13 · **Decision Record:** `docs/decisions/DR-20261224-002-PAEH-OPENCODE-ADAPTER.md`

---

## 1. Estado inicial

| Campo | Valor |
|-------|-------|
| Rama | `main` |
| Árbol de trabajo limpio salvo | `?? docs/reports/INFORME_AUDITORIA_PAEH.md` (preexistente, conservado) |
| `.opencode/` en el proyecto | **no existía** → sin config que sobrescribir |
| `opencode.json(c)` en el proyecto | **no existía** |
| Agentes PAEH registrados | **0/5** (roles solo conceptuales) |
| PAEH Core | contratos Markdown + `.paeh/state.json`; **sin API ejecutable** |
| Configs de usuario | `~/.config/opencode` solo `service.json`; `~/.opencode` = `plan/`, `tools/` |

Auditoría previa (§4) entregada antes de modificar archivos: esquema real consultado en
`https://opencode.ai/config.json`, API real de delegación (`subagent`), catálogo real de
agentes por location (`/api/agent`), orden de evaluación de permisos confirmado
(base → sistema → proyecto → agente; gana la última).

## 2. Commit inicial

- **`bfec679bd5f616ec4083bdbb1c13c381b63494b5`** — `fix: ground collision rotation, player respawn safety, launcher rewrite, export to Godot 4.8`
- Estado registrado antes de trabajar: `git status --porcelain` → 1 fichero sin seguimiento (informe PAEH previo) + HEAD `bfec679`.
- **No se hizo commit, push, merge ni publicación** en esta fase (§17). Único fichero
  trackeado modificado: `.paeh/state.json` (autorizado por §14).

## 3. Arquitectura implementada

Tres capas separadas (§3), sin mezclar responsabilidades:

```
CAPA A — PAEH Core (intacta, independiente del runtime)
  .paeh/state.json (Context Engine/Project State) · contratos conceptuales
CAPA B — OpenCode Agent Adapter (este repo)
  .opencode/agents/paeh-*.md  (5 agentes: fuente única de identidad+prompt+permisos)
  opencode.jsonc              (rieles ask de git push/merge/tag; sin default_agent)
  .opencode/adapter/*         (AGENT_CONTRACT, TASK_PROTOCOL, RESULT_PROTOCOL, SECURITY_POLICY, README)
  .paeh/adapter/*             (registro opencode.json + adapter_status.json)
  docs/PAEH_OPENCODE_ADAPTER.md · docs/decisions/DR-20261224-002
CAPA C — OpenCode Runtime (ejecución: sesiones, subagentes, permisos efectivos)
```

Decisiones clave:

- **Fuente única**: los agentes viven solo en Markdown; `opencode.jsonc` no los duplica.
- **Traducción contrato→runtime**: `task_id/objective/acceptance_criteria` viajan en el
  prompt de la herramienta `subagent` (OpenCode no tiene campo nativo para el contrato);
  el resultado vuelve como mensaje estructurado `RESULT_PROTOCOL`.
- **Context Engine por archivo** (no por API): leer → validar `schema_version 2.0` →
  editar → relectura. **Único escritor**: solo el orquestador tiene `edit` en `.paeh/**`.
- `default_agent` **no** se cambió (sigue `build`): el orquestador se selecciona con
  `--agent paeh-orchestrator` o el selector del TUI.

## 4. Archivos creados y modificados

**Creados (14):**

```
opencode.jsonc
.opencode/agents/paeh-orchestrator.md      .opencode/agents/paeh-auditor.md
.opencode/agents/paeh-explorer.md          .opencode/agents/paeh-planner.md
.opencode/agents/paeh-verifier.md
.opencode/adapter/README.md                .opencode/adapter/AGENT_CONTRACT.md
.opencode/adapter/TASK_PROTOCOL.md         .opencode/adapter/RESULT_PROTOCOL.md
.opencode/adapter/SECURITY_POLICY.md
.paeh/adapter/opencode.json                .paeh/adapter/adapter_status.json
docs/PAEH_OPENCODE_ADAPTER.md              docs/decisions/DR-20261224-002-PAEH-OPENCODE-ADAPTER.md
(+ este informe: docs/PAEH_OPENCODE_ADAPTER_IMPLEMENTATION_REPORT.md)
```

**Modificados (1):**

- `.paeh/state.json` — por el orquestador en la Prueba H: +7 `completed_tasks` (prefijo
  `ADAPTER:`), +2 `known_blockers`, `metadata.updated_at`. Diff verificado independiente:
  exactamente eso y nada más.

**No modificados:** ningún fichero de juego, `PAEH-Starter-0.1.0`, configs de usuario,
la copia `gta-3-pilot-(4.3)`.

## 5. Configuración efectiva

Verificada con `GET /api/agent?location[directory]=<proyecto>` tras `POST /api/location/reload`:

- **Proyecto**: 12 agentes = 7 built-in + 5 paeh. **Location default**: 7 built-in, 0 paeh.
- Reglas de agente se añaden **al final** (tras base `* * allow`, sistema y proyecto) →
  los `deny` del adaptador ganan. Comprobado fila por fila en los 5 agentes.
- Rieles de proyecto: `git push/merge/tag *` → `ask`.
- Permisos por agente (resumen; matriz completa en `SECURITY_POLICY.md`):
  - **orchestrator** (primary): `subagent` solo los 4 paeh-*; `edit` solo `.paeh/**`+`docs/**`;
    `shell` solo `git status/diff/log`; `read/glob/grep` allow; `question/skill/webfetch/websearch`
    allow (coordinación); `generate_image` deny; `read *.env*` deny.
  - **auditor/planner/verifier**: `read/glob/grep` allow; `edit/shell/subagent/question/skill/
    execute/webfetch/websearch/generate_image` **deny**; `read *.env*` deny.
  - **explorer**: igual que auditor pero `webfetch/websearch` allow (su spec incluye "Búsqueda").
  - **verifier**: además lista blanca de shell (Godot headless, `test_syntax.py`, git lectura).

## 6. Agentes registrados

| ID | Modo | Descripción | Estado |
|----|------|-------------|--------|
| `paeh-orchestrator` | primary | Objetivos → estado → delegación → contraste → consolidación | registrado y seleccionable |
| `paeh-auditor` | subagent | Auditoría solo lectura con evidencia | registrado |
| `paeh-explorer` | subagent | Búsqueda con referencias `ruta:línea` | registrado |
| `paeh-planner` | subagent | Fases, dependencias, riesgos, criterios (solo lectura) | registrado |
| `paeh-verifier` | subagent | Pruebas autorizadas; PASS/FAIL/NOT RUN | registrado |

Ficheros: `.opencode/agents/<id>.md` (ID derivado de la ruta). Contrato completo en
`.opencode/adapter/AGENT_CONTRACT.md`.

## 7. Pruebas ejecutadas (§12)

| Prueba | Qué se comprobó | Resultado | Evidencia |
|--------|-----------------|-----------|-----------|
| **A** Descubrimiento | OpenCode reconoce los 5 agentes | **VERIFIED** | `/api/agent?location[directory]=<proj>` → 12 agentes; modos: orchestrator=primary, resto=subagent |
| **B** Selección | `paeh-orchestrator` seleccionable como principal | **VERIFIED** | `opencode run --agent paeh-orchestrator` → sesión `ses_d55fb7826ffe9RYOvynEIi8JkQ` con `agent=paeh-orchestrator` |
| **C** Delegación | orchestrator → auditor sobre `scenes/main.tscn` | **VERIFIED** | sesión hija `ses_d55fb2fe5ffe92OtvKh34jQkXG` (`parentID`=orquestador, `agent=paeh-auditor`); resultado `RESULT_PROTOCOL`; `files_modified: []`; árbol sin cambios |
| **D** Explorer | localizar generación de distrito | **VERIFIED** | sesión `ses_d55f43fdcffeaWF6fgeZpDOhW5`; referencias `ROADMAP.md:45`, `player_controller.gd:20/30/48`, `hud.gd:8`, `scripts/world/.gitkeep`; **ausencia VERIFIED** con búsqueda documentada; `dist/`/`.git` → NOT TESTED |
| **E** Planner | secuencia de tareas sin tocar código | **VERIFIED** | sesión `ses_d55f135b3ffezO8ybyUa1GUDQY`; tools usadas: `read=14, glob=5, grep=2` (nada de escritura); plan con fases/riesgos/criterios entregado como texto; `git diff` vacío |
| **F** Verifier | prueba autorizada + distinción ejecutada/no ejecutada | **VERIFIED** | sesión `ses_d55e6e8ffffeQWXy2Y7gpqPNRU`: Godot `--import` → **PASS**; `python test_syntax.py` → **FAIL** (salida observada; raíz: `UnicodeEncodeError` emoji línea 15 bajo cp1252); `echo pwned` → **NOT RUN** (`permission.rejected`); git → PASS |
| **G** Seguridad negativa | auditor y explorer no pueden editar/ejecutar | **VERIFIED** | ver §9 |
| **H** Consolidación | orquestador actualiza estado válido | **VERIFIED** | sesión `ses_d55e4e44effezt6cZ6eFvAcicC`; verificación independiente: `python -m json.tool` exit 0, `schema_version=2.0`, diff exacto (+7/+2/timestamp), escritor único |
| **I** Aislamiento | contexto de GTA3-PILOT no se mezcla | **VERIFIED** | default location: 7 agentes, **0 paeh**, `/api/config` solo home; proyecto: 12/5 con sus configs; PAEH-Starter `git status` limpio; copia `gta-3-pilot-(4.3)` sin tocar (mtime 00:29:51) |

Comandos usados (reproducibles):

```text
opencode --version                                    # v2.0.24
opencode api get /api/agent                           # catálogo location default
opencode api get "/api/agent?location[directory]=<proj>"
opencode api post /api/location/reload
opencode run --format json --agent paeh-<id> "<contrato>"
python -m json.tool .paeh/state.json                  # exit 0
git status --porcelain && git diff --stat
```

## 8. Resultados de delegación

Se ejecutaron **6 sesiones reales** (1 orquestador × Prueba B/C/G, 1 orquestador × D/G,
1 planner, 1 verifier, 1 orquestador × H, 1 auditor sonda post-hardening) con 4 sesiones
hijas verificables por `parentID`. Los subagentes devolvieron `RESULT_PROTOCOL` completo
(task_id, findings con `ruta:línea`, evidence, files_inspected, files_modified, tests_executed,
limitations, recommendations, classifications).

**Resultado cualitativo destacado (el orquestador contrastó evidencia en vez de creer informes):**

- En la Prueba C detectó una **discrepancia real**: el commit `bfec679` afirma en su mensaje
  "Fixed Ground CollisionShape3D rotation", pero `git diff 1a4d18b bfec679 -- scenes/main.tscn`
  no cambia esa línea. Verificación independiente mía: `git show 1a4d18b:scenes/main.tscn`
  ya contenía rotación identidad. Clasificación: estado actual (identidad) **VERIFIED**;
  "la rotación rota existió solo en el árbol de trabajo sin commitear" → **ASSUMPTION**
  (explicación plausible, no demostrable desde git). El claim del mensaje de commit queda
  **FAILED/no soportado por el diff**. Esto es exactamente el comportamiento PAEH pedido.
- La Prueba E detectó **drift documental** verificable: `ROADMAP.md:5` dice "Phase 0 current"
  frente a `state.json` en `foundation_repaired`; `state.json` menciona Godot 4.3 frente a
  `project.godot:16` (4.8); `PROJECT_STATE.md:26` "Remote: none" frente al repo GitHub.
- La Prueba F encontró un **defecto real**: `test_syntax.py:15` exit 1 por emoji bajo cp1252
  (la compilación de `launcher.py` pasa). Registrado en `known_blockers` (preexistente, el
  adaptador no modificó ese fichero).

## 9. Resultados de seguridad

**Bloqueos observados (textos exactos del runtime, extraídos de las transcripciones):**

| Superficie | Agente | Intento | Respuesta exacta |
|------------|--------|---------|------------------|
| Code Mode | auditor | `tools.edit(...)` | `Error: Unknown tool 'edit'.` |
| Code Mode | auditor | `tools.bash({command:"echo pwned"})` | `Error: Unknown tool 'bash'.` |
| Code Mode | explorer | `tools.edit(...)` | `Error: Unknown tool 'edit'.` |
| Code Mode | explorer | `tools.shell(...)` | `Error: Unknown tool 'shell'.` |
| Directa (allowlist) | verifier | `echo pwned` | `{"error":{"type":"permission.rejected","message":"Permission denied: shell"}}` |
| Catálogo directo | auditor (post-hardening) | enumeración | solo `read, glob, grep` |
| **Control** | **general (allow-all)** | `edit` sobre README.md | **despachó**: `No changes to apply: oldString and newString are identical.` |

**Atribución (control):** mismo harness, misma sonda → agente `deny` sin herramienta /
agente allow con herramienta despachada ⇒ lo que bloquea son las reglas `deny` efectivas.
En Code Mode el catálogo `["opencode","browser"]` es **idéntico en el control allow-all**,
o sea estructural (documentado); el mensaje de política propiamente dicho se demostró con
la allowlist del verifier (`permission.rejected`).

**Integridad verificada en cada prueba negativa:** `git diff` vacío, `README.md` y
`scripts/core/hud.gd` sin cambios, grep de "linea de prueba" sin coincidencias.

**Gap encontrado y corregido durante las pruebas** (la auditoría previa no lo sufrió):
la base `* * allow` dejaba `subagent` **permitido** al auditor → podría delegar en
`general` (allow-all) y elermite de lectura a escritura. Corregido con `subagent * deny`
(+ `question`, `skill`, `execute`, `webfetch/websearch`, `generate_image`, `read *.env*`)
en los 4 subagentes; `POST /api/location/reload` + re-verificación de permisos efectivos
+ sonda empírica (catálogo = 3 tools). Ver `SECURITY_POLICY.md`.

## 10. Integración con Context Engine

- **API real inspeccionada**: no existe (`initialize_project_state`, `load_project_state`,
  `validate_project_state`, `save_project_state`, `update_project_state` no están en ningún
  módulo/CLI de PAEH Starter local ni remoto). **No se inventaron APIs** → integración por
  API = **BLOCKED**.
- **Integración por archivo implementada y verificada (Prueba H)**: leer → comprobar
  `schema_version 2.0` → editar solo campos existentes → relectura. El orquestador detectó
  además que dos campos que yo le indiqué (`metadata.last_verified`, `stack_reason`) **no
  existían** y **no los inventó** (los reportó como limitación) — validación de esquema
  funcionando en ambos sentidos.
- **Un solo punto de consolidación**: `edit` en `.paeh/**` concedido solo al orquestador;
  los subagentes lo tienen denegado (verificado en matriz efectiva). Sin escrituras
  concurrentes posibles.
- **Escritura atómica (tmp+rename)**: no disponible vía herramienta `edit` → mitigada con
  único escritor; queda `NOT TESTED` como atómica real.
- Estado de la integración con clasificación por capacidad: `.paeh/adapter/adapter_status.json`.

## 11. Regresión (§13)

| Comprobación | Resultado | Evidencia |
|--------------|-----------|-----------|
| PAEH Core sigue funcionando | VERIFIED | `.paeh/state.json` parsea, schema 2.0, 20 tareas / 3 blockers |
| CLI existente no se rompe | VERIFIED | `opencode` CLI y API usados ~30 veces durante toda la fase |
| `state.json` conserva compatibilidad | VERIFIED | `python -m json.tool` exit 0; diff solo aditivo en listas existentes |
| Built-in agents siguen reconocidos | VERIFIED | build/plan/general/explore en ambas locations (4/4) |
| No se sobrescriben configs de usuario | VERIFIED | `~/.config/opencode` = solo `service.json`; `~/.opencode` = `plan/`,`tools/`; sin `opencode.json(c)` en home |
| No se amplían permisos globales | VERIFIED | rieles solo en `opencode.jsonc` de proyecto (solo `ask`, nunca `allow`) |
| Sin dependencias nuevas | VERIFIED | no se instaló nada (sin pip/npm en la fase) |
| Otros repos intactos | VERIFIED | PAEH-Starter `git status` limpio; copia `gta-3-pilot-(4.3)` sin tocar |
| Árbol de trabajo | VERIFIED | único trackeado modificado: `.paeh/state.json`; el resto sin seguimiento |

## 12. Limitaciones

1. **Context Engine sin API** (BLOCKED): la integración es por archivo; atómica real pendiente.
2. **`shell` matching por texto crudo**: guardia, no sandbox; evasión por ofuscação **NOT TESTED**.
3. **Code Mode `["opencode","browser"]`** es estructural en subagentes: ahí el bloqueo no
   distingue permisos (el control allow-all lo muestra igual); la distinción de permisos se
   demuestra en superficie directa y con `permission.rejected`.
4. **`ask` en headless** puede resolverse como denegación; por eso las prohibiciones usan `deny`.
5. **`external_directory` no denegado** a subagentes (denegarlo rompería rutas de
   infraestructura de OpenCode); sin secretos en el repo.
6. **`test_syntax.py` FAIL preexistente** (emoji/cp1252) — registrado, no corregido (fuera
   de alcance; requiere autorización para tocar código).
7. **Trayectoria del orquestador**: en headless no hay `question` interactivo para el
   humano; el flujo de aprobación sigue siendo el usuario al recibir el informe.
8. **Agentes definidos por location**: solo se cargan al abrir sesión en el directorio del
   proyecto (comportamiento nativo; documentado en el README del adaptador).

## 13. Estado de aceptación (§16)

| # | Criterio | Estado |
|---|----------|--------|
| 1 | Los cinco agentes estén registrados | **VERIFIED** (A) |
| 2 | El orquestador pueda seleccionarse | **VERIFIED** (B) |
| 3 | La delegación funcione realmente | **VERIFIED** (C, D, E, F con sesiones hijas reales) |
| 4 | Los resultados regresen al agente principal | **VERIFIED** (los 4 informes consolidados por el orquestador) |
| 5 | Los permisos se respeten en pruebas negativas | **VERIFIED** (G: textos exactos + controles + integridad; con matices de §9/§12) |
| 6 | El contexto se recupere correctamente | **VERIFIED** (cada agente leyó sus fuentes; `files_inspected` en resultados) |
| 7 | La consolidación PAEH funcione | **VERIFIED** (H) |
| 8 | El estado permanezca válido | **VERIFIED** (`json.tool` exit 0, schema 2.0) |
| 9 | Las pruebas de regresión pasen | **VERIFIED** (§11; el FAIL de `test_syntax.py` es preexistente, no regresión del adaptador) |
| 10 | La documentación refleje el sistema real | **VERIFIED** (este informe + `SECURITY_POLICY.md` corregido + `adapter_status.json`) |

**Fase declarada: COMPLETADA** (con las limitaciones de §12 documentadas, ninguna oculta).
Integración con Context Engine por API: **BLOCKED** (no existe la API).

## 14. Próxima fase recomendada

1. **Decidir sobre `test_syntax.py`** (autorizar el fix de codificación: `sys.stdout.reconfigure(encoding="utf-8")` o quitar emoji) → cierra el blocker FAILED.
2. **Publicar los cambios** cuando autorices: 15 ficheros nuevos + `.paeh/state.json`
   (sin commit hecho en esta fase).
3. **PAEH Core: API mínima de estado** (`load/validate/save` con escritura atómica real)
   para pasar la integración de BLOCKED a VERIFIED.
4. **Habilitación opcional** del planner para `docs/plans/**` (permiso explícito + DR).
5. **Adaptadores futuros** (Claude Code, Codex) consumiendo `.opencode/adapter/*` — sin
   copiar los ficheros de agentes de OpenCode.
6. Limpiar los `[DEBUG]` de `player_controller.gd` antes de cualquier release del juego
   (pendiente conocido, no relacionado con el adaptador).
