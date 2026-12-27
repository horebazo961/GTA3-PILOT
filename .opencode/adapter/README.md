# PAEH → OpenCode Agent Adapter (README)

**Capa B** del modelo de tres capas de PAEH. Traduce los contratos conceptuales de PAEH Core
(Capa A) a definiciones ejecutables de OpenCode (Capa C), sin que PAEH Core dependa del runtime.

```
PAEH Core (independiente)          OpenCode Agent Adapter (este directorio)      OpenCode Runtime
├── Context Engine (.paeh/)   →    ├── .opencode/agents/paeh-*.md               ├── Sesiones
├── Project State             →    ├── opencode.jsonc (rieles de proyecto)      ├── Subagentes
├── Evidence / Decisions      →    ├── .paeh/adapter/ (registro + estado)       ├── Permisos
├── Task/Result Protocols     →    └── docs/PAEH_OPENCODE_ADAPTER.md            └── Herramientas
└── Security Policies
```

## Estructura

```
.opencode/
├── agents/                    # Los 5 agentes (fuente única de identidad y permisos)
│   ├── paeh-orchestrator.md   # primary — orquesta, contrasta y consolida
│   ├── paeh-auditor.md        # subagent — solo lectura, informes
│   ├── paeh-explorer.md       # subagent — búsqueda con referencias exactas
│   ├── paeh-planner.md        # subagent — planificación, solo lectura
│   └── paeh-verifier.md       # subagent — pruebas autorizadas
└── adapter/                   # Contratos del adaptador (este directorio)
    ├── AGENT_CONTRACT.md      # Responsabilidades y contexto por agente
    ├── TASK_PROTOCOL.md       # Contrato de tarea (independiente de OpenCode)
    ├── RESULT_PROTOCOL.md     # Protocolo de resultados y clasificación
    └── SECURITY_POLICY.md     # Mínimo privilegio + limitaciones conocidas
```

## Cómo se selecciona y delega

- Seleccionar orquestador: `opencode run --agent paeh-orchestrator "<objetivo>"` desde la raíz
  del proyecto, o el selector de agentes del TUI. `default_agent` **no** se cambió (sigue `build`).
- El orquestador delega con la herramienta `subagent` de OpenCode, únicamente en
  `paeh-auditor`, `paeh-explorer`, `paeh-planner`, `paeh-verifier`.
- Cada delegación lleva el contrato de `TASK_PROTOCOL.md`; cada resultado llega en el
  formato de `RESULT_PROTOCOL.md`; la consolidación en `.paeh/state.json` la hace
  **solo el orquestador** (único punto de escritura).

## Registro y estado

- `.paeh/adapter/opencode.json` — registro del adaptador (runtime, agentes, contratos).
- `.paeh/adapter/adapter_status.json` — estado por capacidad con clasificación
  VERIFIED / PROVISIONAL / NOT TESTED / BLOCKED / FAILED y evidencia.

## Portabilidad

Los contratos de este directorio (tareas, resultados, seguridad, responsabilidades) son
independientes de OpenCode. Un futuro **Claude Code Adapter** o **Codex Adapter** debe
consumir los mismos contratos y proveer su propia traducción a runtime; no deben copiar
estos ficheros de agentes como si fueran suyos.

## Estado

Ver `docs/PAEH_OPENCODE_ADAPTER.md` (integración) y
`docs/PAEH_OPENCODE_ADAPTER_IMPLEMENTATION_REPORT.md` (informe de implementación con pruebas).
