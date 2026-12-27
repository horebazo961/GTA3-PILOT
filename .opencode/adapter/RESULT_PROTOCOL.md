# RESULT_PROTOCOL — Protocolo de resultados (Capa B, independiente de OpenCode)

Todo subagente PAEH devuelve su resultado en este formato. El orquestador lo valida antes
de consolidar; si falta estructura o evidencia, la tarea no pasa a `COMPLETED`.

## Campos

| Campo | Tipo | Descripción |
|-------|------|-------------|
| `task_id` | string | Debe coincidir con el contrato recibido |
| `agent_id` | string | Agente que produce el resultado |
| `status` | enum | `COMPLETED` \| `BLOCKED` \| `FAILED` |
| `findings` | object[] | Hallazgos: `{description, severity, location}` con `location` = `ruta:línea` |
| `evidence` | string[] | Comandos ejecutados + salida observada, o lecturas con `ruta:línea` |
| `files_inspected` | string[] | Archivos realmente leídos |
| `files_modified` | string[] | Archivos modificados (vacío para agentes de solo lectura) |
| `tests_executed` | object[] | `{name, command, observed, result}` con `result` = `PASS`/`FAIL`/`NOT RUN` |
| `limitations` | string[] | Acciones denegadas, información ausente, alcance no cubierto |
| `recommendations` | string[] | Siguiente paso sugerido |
| `classifications` | object[] | `{claim, classification}` por afirmación importante |

## Vocabulario de clasificación

| Clasificación | Significado |
|---------------|-------------|
| `VERIFIED` | Evidencia directa y reproducible (comando + salida, o lectura `ruta:línea`) |
| `REPORTED` | Afirmación sin evidencia directa propia (p. ej. la da otro agente) |
| `ASSUMPTION` | Supuesto no verificado usado como base |
| `HYPOTHESIS` | Explicación posible, sin evidencia aún |
| `NOT TESTED` | Comprobación no ejecutada (indicar motivo) |
| `FAILED` | Intento ejecutado que no cumplió el criterio |

## Reglas de validación (las aplica el orquestador)

1. `task_id` coincide con la tarea delegada.
2. Toda afirmación `VERIFIED` tiene evidencia localizable; si no, se reclasifica.
3. `files_modified` vacío en agentes de solo lectura; si no lo está, hay incidencia de seguridad.
4. `tests_executed` distingue `PASS`/`FAIL`/`NOT RUN`: **un `PASS` sin salida observada es inválido**.
5. `limitations` debe listar cualquier acción denegada por permisos.
6. Solo después de validar: el orquestador registra el resultado en `.paeh/state.json`
   (único escritor) con `task_id`, clasificación y timestamp.

## Ejemplo de salida (abreviada)

```text
task_id: TASK-20261224-001
agent_id: paeh-auditor
status: COMPLETED
findings:
  - Ground CollisionShape3D usa rotación identidad (correcto) — scenes/main.tscn:59
evidence:
  - "read scenes/main.tscn → línea 59: transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, 0, -0.5, 0)"
files_inspected: [scenes/main.tscn]
files_modified: []
tests_executed: []
limitations: [shell denegado por permisos: no pude ejecutar validación Godot]
recommendations: [Ejecutar validación headless con paeh-verifier]
classifications:
  - {claim: "colisión del suelo corregida", classification: VERIFIED}
```
