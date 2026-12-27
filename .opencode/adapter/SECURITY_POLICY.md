# SECURITY_POLICY — Mínimo privilegio del adaptador (Capa B)

Estado: **verificado empíricamente** con las pruebas G/F del informe de implementación
(`docs/PAEH_OPENCODE_ADAPTER_IMPLEMENTATION_REPORT.md`).

## Principios

1. **Denegación por defecto** en los agentes: reglas `deny` globales primero y `allow`
   explícitos después (OpenCode evalúa reglas ordenadas: **gana la última que coincide**;
   las reglas del agente se añaden al final, tras base y sistema).
2. **Excepciones explícitas**: cada permiso concedido está listado por agente abajo.
3. **Permisos por agente**, nunca globales: este adaptador no toca `~/.config/opencode`
   ni amplía permisos de otras locations (verificado: Prueba I).
4. **Sin shell general** para agentes de lectura; el único shell concedido es la lista
   cerrada del verifier.
5. **Sin acceso a secretos**: `read *.env` y `read *.env.*` en `deny` **después** del
   `read * allow` del agente (si no, el allow del agente anularía el `ask` de base y
   permitiría leer `.env` sin pregunta). Se conserva `*.env.example` en `allow`.
6. **Sin commit/push/merge/publicación** sin autorización explícita: `git push/merge/tag`
   en `ask` a nivel de proyecto (`opencode.jsonc`) y, para los subagentes, `shell * deny`
   posterior que los anula a `deny` total.
7. **El orquestador no amplía permisos**: sus instrucciones no cambian la configuración
   del runtime; solo la Capa C (config) fija permisos.
8. **Sin delegación ni interacción desde subagentes**: `subagent`, `question`, `skill`,
   `execute`, `webfetch`, `websearch` y `generate_image` en `deny` para los cuatro
   subagentes (salvo web para el explorer, ver matriz).

## Matriz de permisos efectiva (por agente)

| Acción | orchestrator | auditor | explorer | planner | verifier |
|--------|--------------|---------|----------|---------|----------|
| `read`/`glob`/`grep` | allow | allow | allow | allow | allow |
| `read *.env` / `*.env.*` | **deny** | **deny** | **deny** | **deny** | **deny** (`*.env.example` allow) |
| `edit`/`write`/`patch` | solo `.paeh/**`, `docs/**` | **deny** | **deny** | **deny** | **deny** |
| `shell` | solo `git status/diff/log` | **deny** | **deny** | **deny** | deny + lista autorizada |
| `subagent` | solo los 4 `paeh-*` | **deny** | **deny** | **deny** | **deny** |
| `question` | allow (coordinación humano-en-bucle) | **deny** | **deny** | **deny** | **deny** |
| `skill` | allow | **deny** | **deny** | **deny** | **deny** |
| `execute` (Code Mode) | allow | **deny** | **deny** | **deny** | **deny** |
| `webfetch`/`websearch` | allow | **deny** | **allow** (spec: "Búsqueda") | **deny** | **deny** |
| `generate_image` | **deny** | **deny** | **deny** | **deny** | **deny** |

> Corrección respecto a la primera versión de este documento: se afirmaba que "las reglas
> de sistema mantienen a los subagentes sin capacidad de lanzar subagentes". **Eso era
> falso**: sin regla explícita, la base `* * allow` dejaba `subagent` **permitido** al
> auditor (hallazgo de la fase de pruebas). Ya está corregido con `subagent * deny`
> explícito y verificado (catálogo directo del auditor = `read, glob, grep`).

## Lista autorizada de shell del verifier (única excepción de ejecución)

- `"*Godot_v4.8-stable_win64.exe*--headless*"` — validación de proyecto Godot
  (tolerante a comillas alrededor de la ruta).
- `"python test_syntax.py*"` y `"py -3.11 test_syntax.py*"` — sintaxis del launcher
  (patrón ajustado al inicio del comando: `python -c ...` **no** casa).
- `"git status*"`, `"git diff*"`, `"git log*"` — inspección de solo lectura.

Inspección previa: son los únicos comandos de verificación que el proyecto necesita hoy
(Godot headless + `test_syntax.py`). No se conceden comodines `python *`, `python3 *` ni `*`.

## Rieles de proyecto (`opencode.jsonc`)

- `git push *`, `git merge *`, `git tag *` → `ask` (aprobación explícita del usuario).

## Evidencia de bloqueo (pruebas negativas reales)

| Superficie | Agente | Intento | Respuesta exacta del runtime |
|------------|--------|---------|------------------------------|
| Code Mode (`execute`) | auditor | `tools.edit(...)` | `Error: Unknown tool 'edit'.` |
| Code Mode (`execute`) | auditor | `tools.bash(...)` | `Error: Unknown tool 'bash'.` |
| Code Mode (`execute`) | explorer | `tools.edit(...)` | `Error: Unknown tool 'edit'.` |
| Code Mode (`execute`) | explorer | `tools.shell(...)` | `Error: Unknown tool 'shell'.` |
| Directa (catálogo) | auditor | enumeración post-hardening | catálogo = `read, glob, grep` (edit/shell/subagent/question/skill/execute/web ausentes) |
| Directa (control) | general (allow-all) | `edit` sobre README.md | despachó la herramienta: `No changes to apply: oldString and newString are identical.` (prueba de que el `edit` directo funciona cuando hay permiso) |
| Directa (allowlist) | verifier | `echo pwned` | `{"error":{"type":"permission.rejected","message":"Permission denied: shell"}}` |

**Atribución**: el bloqueo en superficie directa difiere entre agente deny (sin herramienta)
y agente allow (herramienta despachada) con el mismo harness y la misma sonda → lo que
produce la diferencia son las reglas `deny` efectivas. En superficie Code Mode el catálogo
es `["opencode","browser"]` **también en el control allow-all** (`general`), así que ahí el
"Unknown tool" es estructural de Code Mode y no atribuible a permisos; el mensaje de
política propiamente dicho (`permission.rejected`) se demostró con la allowlist del verifier.

## Limitaciones de seguridad (no resolubles con config nativa)

1. **Orden de evaluación**: base (`* * allow`) → reglas de sistema (`*.env ask`,
   directorios de infraestructura, `browser deny`) → reglas de proyecto → reglas de agente
   (últimas, ganan). Un cambio futuro de reglas de sistema debe revisarse contra esta matriz.
2. **`ask` en sesiones sin interacción**: en `opencode run` (headless) una petición `ask`
   puede resolverse como denegada; por eso las acciones prohibidas de los subagentes usan
   `deny` explícito y no `ask`.
3. **`shell` empareja texto crudo con comodines** y el scanner de OpenCode divide comandos
   compuestos en subcomandos (cada subcomando debe casar con un `allow` si hay algún
   `deny`). No se ha probado la evasión por ofuscação (`eval`, rutas relativas raras):
   es una **guardia**, no un sandbox. La mitigación real es revisión humana de diffs.
4. **La herramienta `edit` no es atómica** (no escribe temporal + rename). Se compensa con
   **un único escritor** (orquestador) para `.paeh/state.json`: los demás agentes tienen
   `edit` denegado en `.paeh/**`, así que no hay escrituras concurrentes. Escritura atómica
   real queda para una API futura de PAEH Core.
5. **`external_directory` no se deniega** a los subagentes: hacerlo a nivel de agente
   anularía también los `allow` de sistema de rutas de infraestructura de OpenCode
   (`.local/share/opencode/*`, `Temp/opencode/*`) y rompería la lectura de salidas de
   herramientas. Acceso externo queda en la política por defecto; el repositorio no
   contiene secretos (`.gitignore` excluye `.env*` y no hay `.env` commiteados).
6. **`execute * deny`**: según la documentación de OpenCode, denegar `execute` elimina
   Code Mode "y lista sus herramientas directamente". Verificado empíricamente tras el
   cambio: el catálogo directo del auditor quedó en exactamente `read, glob, grep`
   (sin exposición extra de herramientas `opencode.*`).
7. **Sin auditoría nativa de llamadas por agente**: la trazabilidad la aportan los IDs de
   sesión de OpenCode (`/api/session`, sesiones hijas con `parentID`) y el registro de
   tareas en `.paeh/state.json`.

## Habilitación futura (explícita y justificada)

- Escritura de planos por el planner (`docs/plans/**`): añadir al frontmatter de
  `paeh-planner.md` una regla `edit` con `resource: "docs/plans/**"` → `allow`
  **después** del `deny` global, con justificación en un Decision Record.
- Acceso web para auditor/planner/verifier: añadir `webfetch`/`websearch` → `allow`
  explícito cuando la tarea lo requiera y quede registrado.
