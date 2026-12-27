# Decision Record

**ID / Date:** DR-20261224-002 / 2026-12-24
**Status:** accepted

## Context

PAEH define roles conceptuales (orquestador, auditor, explorador, planner, verifier) pero
OpenCode 2.0.24 no los conoce: no existían ficheros en `.opencode/agents/` ni entradas
`agents` en configuración. PAEH Core no expone API ejecutable (es contratos Markdown +
`.paeh/state.json`). Era necesario convertir roles en agentes ejecutables sin que PAEH Core
pase a depender de OpenCode ni duplicar identidades ni instrucciones.

## Decision

Implementar un **Agent Adapter de tres capas**:

- **A (PAEH Core)** permanece intacto e independiente: estado en `.paeh/state.json`,
  protocolos conceptuales en `.opencode/adapter/*.md` redactados como contratos runtime-agnostic.
- **B (Adapter)** crea cinco agentes en `.opencode/agents/paeh-*.md` como **fuente única** de
  identidad, prompt y permisos; `opencode.jsonc` solo añade rieles `ask` para
  `git push/merge/tag` (sin cambiar `default_agent`); registro y estado en `.paeh/adapter/`.
- **C (Runtime)** ejecuta: el orquestador es `mode: primary` y delega con la herramienta
  `subagent` únicamente en los cuatro `paeh-*`; los subagentes son de solo lectura con
  `edit`/`shell` denegados (verifier con lista de comandos autorizada cerrada).
- Consolidación de estado con **único escritor** (orquestador) y validación de
  `schema_version` antes de editar; sin APIs inventadas.

## Consequences

- Los agentes PAEH son reales y verificables vía `/api/agent` y sesiones de OpenCode.
- La integración con el Context Engine es por archivo (lectura/validación/edición), no por
  API: queda `BLOCKED` la vía API hasta que PAEH Core exponga funciones reales.
- `edit` no es atómico: se mitiga con único escritor; queda documentado como limitación.
- El matching de permisos `shell` es por texto crudo: guardia, no sandbox.
- Futuros adaptadores (Claude Code, Codex) consumen los mismos contratos sin copiar los
  ficheros de agentes de OpenCode.

## Alternatives considered

1. **Definir agentes en `opencode.jsonc` con `system` inline** — descartada: duplicaría las
   instrucciones con los Markdown y crearía dos fuentes contradictorias.
2. **Usar los agentes built-in (`general`/`explore`) con prompts en el mensaje** — descartada:
   no da identidad PAEH, ni permisos por agente, ni trazabilidad de contrato.
3. **Inventar una API de Context Engine (`initialize_project_state`…)** — descartada: la API
   no existe; el encargo prohíbe inventarla.
4. **Cambiar `default_agent` a `paeh-orchestrator`** — descartada: cambiaría el comportamiento
   por defecto de toda sesión del proyecto; la selección explícita (`--agent`) es suficiente
   y reversible.

## Evidence / links

- Catálogo de agentes: `opencode api get /api/agent?location[directory]=<proyecto>`
- Esquema real: https://opencode.ai/config.json (v2.0.24)
- Docs de agentes V2: https://opencode.ai/v2/docs/agents
- Registro del adaptador: `.paeh/adapter/opencode.json`
- Resultados de pruebas: `docs/PAEH_OPENCODE_ADAPTER_IMPLEMENTATION_REPORT.md`
