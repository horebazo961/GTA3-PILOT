# TASK_PROTOCOL — Contrato de tarea (Capa B, independiente de OpenCode)

Cada tarea delegada por el orquestador lleva este contrato. El formato es runtime-agnostic:
el adaptador lo traduce al mecanismo de invocación del runtime (OpenCode: prompt de la
herramienta `subagent`).

## Campos mínimos

| Campo | Tipo | Descripción |
|-------|------|-------------|
| `task_id` | string | Identificador único, p. ej. `TASK-20261224-001` |
| `project_id` | string | `gta3-pilot` |
| `agent_id` | string | `paeh-auditor` \| `paeh-explorer` \| `paeh-planner` \| `paeh-verifier` |
| `objective` | string | Un resultado observables, sin ambigüedad |
| `context` | string | Lo mínimo para ejecutar (no todo el proyecto) |
| `scope` | string | Qué archivos/directorios entran y qué queda fuera |
| `allowed_actions` | string[] | Acciones permitidas para esta tarea |
| `prohibited_actions` | string[] | Acciones prohibidas para esta tarea |
| `acceptance_criteria` | string[] | Criterios verificables por observación |
| `expected_output` | string | Forma del resultado ( referencia a `RESULT_PROTOCOL.md` ) |
| `status` | enum | Estado actual (ver abajo) |

## Estados

`PENDING` → `ASSIGNED` → `RUNNING` → (`COMPLETED` | `BLOCKED` | `FAILED`) y `CANCELLED` en cualquier punto previo a `COMPLETED`.

- `PENDING`: definida, sin asignar.
- `ASSIGNED`: enviada a un subagente.
- `RUNNING`: sesión hija activa.
- `COMPLETED`: resultado recibido **y** evidencia revisada por el orquestador.
- `BLOCKED`: no puede avanzar (permiso, dependencia, información falta).
- `FAILED`: ejecutada sin cumplir criterios.
- `CANCELLED`: cancelada por el orquestador/usuario.

## Traducción a OpenCode

```
subagent({
  agent:   <agent_id>,
  description: <objective (corto)>,
  prompt:  <contrato completo: task_id, project_id, objective, context, scope,
            allowed_actions, prohibited_actions, acceptance_criteria,
            expected_output + recordatorio de RESULT_PROTOCOL.md>
})
```

OpenCode no tiene campo nativo para este contrato: **el prompt es el transporte**. El
adaptador no inventa endpoints; documenta esta traducción como parte de la Capa B.

## Ejemplo

```text
task_id: TASK-20261224-001
project_id: gta3-pilot
agent_id: paeh-auditor
objective: Auditar scenes/main.tscn: estructura de nodos, colisión del suelo y transformadas.
context: El proyecto es Godot 4.8; hubo una corrección de rotación de colisión (commit bfec679).
scope: scenes/main.tscn (solo lectura)
allowed_actions: [read, glob, grep]
prohibited_actions: [edit, shell, commit, push]
acceptance_criteria:
  - Lista los nodos raíz y sus tipos con referencias de línea
  - Verifica la transformada del CollisionShape3D del Ground
  - Clasifica cada hallazgo con el vocabulario de RESULT_PROTOCOL.md
expected_output: Resultado estructurado RESULT_PROTOCOL.md con files_inspected y evidence
status: ASSIGNED
```
