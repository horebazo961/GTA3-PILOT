# Integración PAEH ↔ OpenCode (Agent Adapter)

**Proyecto:** GTA3-PILOT · **Runtime:** OpenCode 2.0.24 · **Fecha:** 2026-12-24
**Decision Record:** `docs/decisions/DR-20261224-002-PAEH-OPENCODE-ADAPTER.md`
**Informe de implementación:** `docs/PAEH_OPENCODE_ADAPTER_IMPLEMENTATION_REPORT.md`

## 1. Qué pertenece a cada capa

| Capa | Dueño | Contenido | ¿Depende del runtime? |
|------|-------|-----------|----------------------|
| **A — PAEH Core** | PAEH | Context Engine, Project State (`.paeh/state.json`), Evidence, Decision Records, Learning Engine, Task/Result protocols conceptuales, Security Policies, Verification Protocols | **No** |
| **B — OpenCode Adapter** | Este repo | `.opencode/agents/paeh-*.md`, `opencode.jsonc`, `.opencode/adapter/*`, `.paeh/adapter/*` | Traduce A → C; los **contratos** son portables |
| **C — OpenCode Runtime** | OpenCode | Sesiones, modelos, herramientas, subagentes, permisos efectivos, API (`/api/agent`, `/api/session`) | Es el runtime |

**Regla:** PAEH Core no se vuelve dependiente de OpenCode. Si mañana se retira este adaptador,
`.paeh/state.json`, los protocolos y los contratos siguen siendo válidos por sí solos.

## 2. Estado de la integración

| Capacidad | Estado | Evidencia |
|-----------|--------|-----------|
| 5 agentes registrados y descubiertos por OpenCode | ver `adapter_status.json` | `adapter_status.json` → `capabilities` |
| Orquestador seleccionable como principal | idem | idem |
| Delegación real orquestador → subagente | idem | idem |
| Permisos respetados en pruebas negativas | idem | idem |
| Consolidación en `.paeh/state.json` | idem | idem |
| API de Context Engine (`initialize_project_state`…) | **BLOCKED** | PAEH Core no expone API ejecutable: es contratos Markdown + JSON. Integración vía archivo con validación de `schema_version` y único escritor. No se inventaron APIs. |

La fuente autoritativa del estado real (con clasificación VERIFIED/PROVISIONAL/NOT TESTED/
BLOCKED/FAILED por capacidad y sus pruebas) es **`.paeh/adapter/adapter_status.json`**.

## 3. Cómo usarlo

```text
# Seleccionar el orquestador (desde la raíz del proyecto)
opencode run --agent paeh-orchestrator "<objetivo con criterios de aceptación>"

# El orquestador delega solo en subagentes paeh-* y consolida el estado.
# También puede invocarse un subagente directamente para una tarea acotada:
opencode run --agent paeh-auditor "<contrato TASK_PROTOCOL>"
```

Flujo del orquestador: leer `.paeh/state.json` → construir contrato (`TASK_PROTOCOL.md`) →
delegar → recibir resultado (`RESULT_PROTOCOL.md`) → **contrastar evidencia** → consolidar
en `.paeh/state.json` (único escritor) → informar.

## 4. Contexto selectivo (no cargar todo a todos)

| Agente | Fuentes |
|--------|---------|
| orchestrator | `PROJECT_PROFILE.md`, `.paeh/state.json`, resultados de delegación, `git status/diff/log` |
| auditor | `docs/architecture/*`, código relevante, `docs/decisions/*` |
| explorer | índice de archivos, `docs/**` bajo demanda |
| planner | `.paeh/state.json`, `ROADMAP.md`, `CONCEPTUAL_MODULES.md`, `docs/decisions/*` |
| verifier | criterios de la tarea, scripts de prueba, `git diff` |

Cada agente registra en `files_inspected` qué fuentes consultó. Sin secretos ni información
privada innecesaria.

## 5. Seguridad

- Mínimo privilegio por agente (matriz en `.opencode/adapter/SECURITY_POLICY.md`).
- Sin permisos globales ampliados: todo vive en este proyecto.
- `git push/merge/tag` → `ask` a nivel de proyecto.
- Limitaciones conocidas documentadas (matching de shell por texto crudo, `edit` no atómico,
  `ask` en headless). **No se declara seguridad imbatible.**

## 6. Portabilidad futura

```
PAEH Core
    ├── OpenCode Adapter      ← implementado (este repo)
    ├── Claude Code Adapter   ← futuro: mismos contratos, otro runtime
    └── Codex Adapter         ← futuro: mismos contratos, otro runtime
```

Los futuros adaptadores consumen `.opencode/adapter/{AGENT_CONTRACT,TASK_PROTOCOL,RESULT_PROTOCOL,SECURITY_POLICY}.md`
y `.paeh/adapter/*.json`. No deben copiar los ficheros de agentes de OpenCode como propios ni
asumir que runtime, permisos o herramientas son idénticos.

## 7. Pendientes

Ver `adapter_status.json` y el informe de implementación. Entre ellos:
pruebas clasificadas `NOT TESTED`/`PROVISIONAL`, API real de Context Engine (hoy inexistente)
y escritura atómica del estado.
