# INFORME DE AUDITORÍA PAEH — Subagentes y Agent Adapters de OpenCode

**Fecha:** 2026-12-24  
**Auditor:** Arquitecto senior de sistemas multiagente  
**Alcance:** PAEH agent definitions + OpenCode V2.0.24 agent system  
**Estado:** COMPLETADO

---

## RESUMEN EJECUTIVO

**Diagnóstico:** Los agentes PAEH **no existen como definiciones ejecutables** en OpenCode. Están documentados conceptualmente en `.paeh/state.json` y archivos Markdown, pero **nunca fueron creados** como archivos de agente en `.opencode/agents/` ni como entradas de configuración en `opencode.json(c)`.

**Causa raíz:** PAEH fue diseñado como un "Context Engine" para gestión de estado, no como un sistema de orquestación de agentes. La separación entre documentación conceptual y configuración ejecutable nunca se cerró.

**Impacto:** No hay subagentes PAEH disponibles para delegación. El agente principal (build) no puede invocar agentes especializados porque no están registrados.

---

## 1. AUDITORÍA PAEH

### 1.1 Definiciones de agentes existentes

| Ubicación | Tipo | Estado |
|-----------|------|--------|
| `.paeh/state.json` | Documentación de estado | ✅ Existe |
| `.opencode/agents/` | Agentes OpenCode | ❌ No existe |
| `opencode.json(c)` → `agents` | Config JSON de agentes | ❌ No existe |
| `~/.config/opencode/agents/` | Agentes globales | ❌ No existe |
| `AGENTS.md` | Instrucciones de proyecto | ✅ Existe (sin agentes PAEH) |

### 1.2 Estructura `.paeh/` encontrada

```
GTA3-PILOT/
├── .paeh/
│   └── state.json          ← Único archivo; gestión de estado, no agentes
├── .opencode/
│   ├── plan/               ← Scripts de planificación (.mjs, .md)
│   └── tools/              ← Herramientas externas (browser)
│   └── agents/             ← NO EXISTE
└── docs/
    ├── architecture/
    │   ├── ROADMAP.md      ← Fases del proyecto
    │   └── CONCEPTUAL_MODULES.md ← Módulos conceptuales
    └── reports/
        └── ONBOARDING_REPORT.md
```

### 1.3 Contenido de `.paeh/state.json`

El archivo contiene:
- **schema_version:** "2.0"
- **project:** metadata del proyecto
- **current_state:** fase, tareas completadas/pendientes, blockers
- **technical_context:** stack, arquitectura, entry points
- **learning_engine:** verified/reported/assumptions/unknowns
- **orchestration_state:** current_lane, lane_progress, last_action, next_action
- **verification_state:** acceptance criteria, tests, regressions
- **evidence_inventory:** evidencia verificada/reportada
- **metadata:** timestamps, milestone

**No contiene:** definiciones de agentes, permisos, protocols de delegación, ni configuración de subagentes.

### 1.4 Referencias a agentes en documentación

| Archivo | Referencia | Tipo |
|---------|-----------|------|
| `PROJECT_PROFILE.md` | "Managed by: PAEH Core" | Menciona PAEH Core como orquestador |
| `ONBOARDING_REPORT.md` | "Author: PAEH session" | Sesión PAEH (no agente OpenCode) |
| `ROADMAP.md` | "PAEH state + Decision Records" | Estado PAEH como evidencia |
| `CONCEPTUAL_MODULES.md` | "PAEH state + Decision Records" | Módulos conceptuales |

**Ninguna referencia define agentes ejecutables.**

---

## 2. AUDITORÍA OPENCODE

### 2.1 Versión instalada

| Campo | Valor |
|-------|-------|
| Versión | **V2.0.24** |
| Comando | `opencode --version` |
| Schema | `https://opencode.ai/config.json` |

### 2.2 Esquema de configuración compatible

OpenCode V2 soporta agentes mediante:

**Opción A — Archivos Markdown:**
```markdown
<!-- .opencode/agents/<name>.md -->
---
description: Descripción del agente
mode: subagent          # primary | subagent | all
model: provider/model   # opcional
permissions:
  - action: edit
    resource: "*"
    effect: deny
---
System prompt del agente aquí.
```

**Opción B — JSONC en `opencode.json(c)`:**
```jsonc
{
  "$schema": "https://opencode.ai/config.json",
  "agents": {
    "nombre-agente": {
      "description": "Descripción",
      "mode": "subagent",
      "system": "System prompt",
      "permissions": [
        { "action": "edit", "resource": "*", "effect": "deny" }
      ]
    }
  }
}
```

### 2.3 Agentes principales y subagentes reconocidos

**Built-in (incluidos en OpenCode V2):**

| Agente | Modo | Propósito | Disponible |
|--------|------|-----------|------------|
| **build** | primary | Agente de codificación por defecto | ✅ |
| **plan** | primary | Exploración y planificación sin editar | ✅ |
| **general** | subagent | Investigación y trabajo multi-paso | ✅ |
| **explore** | subagent | Búsqueda y lectura de código/web | ✅ |
| compaction | hidden | Mantenimiento (no seleccionable) | ⚠️ Oculto |
| title | hidden | Generación de títulos | ⚠️ Oculto |
| summary | hidden | Generación de resúmenes | ⚠️ Oculto |

**Agentes PAEH:** ❌ **Ninguno registrado**

### 2.4 Herramienta de delegación disponible

La herramienta **`subagent`** está disponible y funcional:

```
subagent({
  agent: "explore" | "general" | "<custom-agent-id>",
  description: "Descripción de la tarea",
  prompt: "Instrucciones completas para la sesión hija",
  background: boolean,  # true = asíncrono, false = síncrono
  sessionID: string     # opcional, para continuar sesión previa
})
```

**Capacidades:**
- Crea sesiones hijas con contexto fresco
- Los subagentes corren en background por defecto
- El padre recibe reportes cuando el hijo queda idle
- `subagent_depth` experimental permite anidamiento (default: 2)

### 2.5 Permisos de invocación

Los permisos de subagentes se configuran por agente:

```jsonc
{
  "agents": {
    "orchestrator": {
      "permissions": [
        { "action": "subagent", "resource": "*", "effect": "deny" },
        { "action": "subagent", "resource": "reviewer", "effect": "allow" }
      ]
    }
  }
}
```

**Estado actual:** Sin permisos configurados para agentes PAEH (porque no existen).

### 2.6 Agentes ocultos, deshabilitados o no reconocidos

| Agente | Estado | Razón |
|--------|--------|-------|
| PAEH agents | **No existen** | Nunca fueron definidos como archivos o config |
| `scout` | **No existe en V2** | Era un agente V1, eliminado en V2 |
| compaction/title/summary | **Ocultos** | Built-in de mantenimiento, no seleccionables |

### 2.7 Ubicaciones de carga de configuraciones

OpenCode V2 carga configuraciones en este orden (menor → mayor precedencia):

1. `/etc/opencode/opencode.json` (sistema)
2. `~/.config/opencode/opencode.json` (global usuario)
3. `<project>/opencode.json` (directo del proyecto)
4. `<project>/.opencode/opencode.json` (directo `.opencode`)

**Agentes se descubren desde:**
- `~/.config/opencode/agents/<name>.md` (global)
- `.opencode/agents/<name>.md` (proyecto)
- `agents` en cualquier `opencode.json(c)` (config)

**Estado actual:** Ninguna de estas ubicaciones contiene agentes PAEH.

---

## 3. MATRIZ DE COMPATIBILIDAD

| Agente PAEH | Responsabilidad | Adaptador OpenCode | Config encontrada | Disponibilidad real | Permisos | Resultado prueba |
|-------------|----------------|--------------------|--------------------|--------------------|----------|-----------------| 
| PAEH Core (orchestrator) | Coordinación general, delegación | `mode: primary` o `subagent` | ❌ No existe | **NO DISPONIBLE** | N/A | FAILED — no invocable |
| PAEH Auditor | Revisión de código y cambios | `mode: subagent` | ❌ No existe | **NO DISPONIBLE** | N/A | FAILED — no invocable |
| PAEH Explorer | Búsqueda y lectura de código | `mode: subagent` | ❌ No existe | **NO DISPONIBLE** | N/A | FAILED — no invocable |
| PAEH Planner | Planificación de fases | `mode: subagent` | ❌ No existe | **NO DISPONIBLE** | N/A | FAILED — no invocable |
| PAEH Verifier | Validación de resultados | `mode: subagent` | ❌ No existe | **NO DISPONIBLE** | N/A | FAILED — no invocable |

**Resumen:** 0/5 agentes PAEH disponibles. 0/5 pruebas ejecutables.

---

## 4. DIAGNÓSTICO Y CAUSA RAÍZ

### Causa raíz principal

PAEH fue diseñado como un **Context Engine** (schema 1.0/2.0) para:
- Gestionar estado del proyecto (fases, tareas, evidencia)
- Registrar decisiones y arquitectura
- Mantener learning_engine (verified/reported/assumptions)

**Nunca fue diseñado como un sistema de agentes ejecutables.** La palabra "agente" en PAEH se refiere a:
- "PAEH session" = sesión de trabajo con el orquestador (humano + IA)
- "PAEH Core" = el motor de contexto, no un agente OpenCode
- "orchestration_state" = estado de progreso, no orquestación de subagentes

### Causa raíz secundaria

No existe un **Agent Adapter** que traduzca:
- Definiciones conceptuales de PAEH → archivos `.opencode/agents/*.md`
- Políticas de PAEH → permisos en `opencode.json(c)`
- Protocolos de delegación → herramienta `subagent` de OpenCode

### Por qué no funciona

1. **No hay archivos de agente** en `.opencode/agents/`
2. **No hay config `agents`** en `opencode.json(c)`
3. **No hay permisos** configurados para delegación PAEH
4. **No hay instrucciones** que conecten PAEH con OpenCode agents
5. **El `subagent` tool** está disponible pero no tiene agentes PAEH que invocar

---

## 5. PROPUESTA DE REPARACIÓN

### Diseño del adaptador nativo

Crear un **Agent Adapter** que registre agentes PAEH en OpenCode **sin duplicar** su identidad ni instrucciones canónicas.

#### 5.1 Estructura propuesta

```
GTA3-PILOT/
├── .opencode/
│   ├── agents/
│   │   ├── paeh-orchestrator.md    ← Agente principal PAEH
│   │   ├── paeh-auditor.md         ← Subagente: auditoría
│   │   ├── paeh-explorer.md        ← Subagente: exploración
│   │   ├── paeh-planner.md         ← Subagente: planificación
│   │   └── paeh-verifier.md        ← Subagente: validación
│   ├── plan/                       ← Ya existe
│   └── tools/                      ← Ya existe
├── opencode.jsonc                  ← Config con permisos de delegación
└── .paeh/
    └── state.json                  ← Ya existe (sin cambios)
```

#### 5.2 Definiciones de agentes

**paeh-orchestrator.md** (principal):
```markdown
---
description: Orquestador PAEH — coordina delegación, recibe resultados, consolida trabajo
mode: all
permissions:
  - action: subagent
    resource: "*"
    effect: allow
  - action: edit
    resource: ".paeh/**"
    effect: allow
  - action: shell
    resource: "git *"
    effect: ask
---
Eres el orquestador PAEH para el proyecto GTA3-PILOT.

Responsabilidades:
1. Coordinar delegación a subagentes PAEH especializados
2. Recibir y contrastar resultados con evidencia
3. Consolidar trabajo en `.paeh/state.json`
4. Mantener trazabilidad de decisiones

Restricciones:
- No duplicar agentes innecesariamente
- No ampliar permisos globales
- No hacer commit/push sin autorización explícita
- No declarar integración funcional sin pruebas reales
```

**paeh-auditor.md** (subagente):
```markdown
---
description: Auditor PAEH — revisa código, cambios y evidencia sin modificar archivos
mode: subagent
permissions:
  - action: edit
    resource: "*"
    effect: deny
  - action: shell
    resource: "*"
    effect: deny
  - action: read
    resource: "*"
    effect: allow
---
Eres el Auditor PAEH. Revisa cambios y reporta hallazgos.

Criterios de evaluación:
- VERIFIED: evidencia directa disponible
- REPORTED: afirmación sin evidencia directa
- ASSUMPTION: supuesto no verificado
- FAILED: intento fallido
- NOT TESTED: no probado

No modifiques archivos. Solo lee y reporta.
```

**paeh-explorer.md** (subagente):
```markdown
---
description: Explorer PAEH — busca y lee código, documentos y fuentes web
mode: subagent
permissions:
  - action: edit
    resource: "*"
    effect: deny
  - action: shell
    resource: "*"
    effect: deny
  - action: read
    resource: "*"
    effect: allow
  - action: glob
    resource: "*"
    effect: allow
  - action: grep
    resource: "*"
    effect: allow
---
Eres el Explorer PAEH. Busca y lee código, documentos y fuentes.

Responsabilidades:
- Localizar archivos relevantes
- Leer contenido sin modificar
- Reportar hallazgos con rutas exactas

No modifiques archivos. Solo busca y lee.
```

**paeh-planner.md** (subagente):
```markdown
---
description: Planner PAEH — planifica fases y tareas sin ejecutar cambios
mode: subagent
permissions:
  - action: edit
    resource: ".paeh/**"
    effect: allow
  - action: edit
    resource: "docs/**"
    effect: allow
  - action: shell
    resource: "*"
    effect: deny
---
Eres el Planner PAEH. Planifica fases y tareas.

Responsabilidades:
- Definir objetivos y criterios de aceptación
- Identificar dependencias y riesgos
- Actualizar ROADMAP.md y .paeh/state.json

No ejecutes cambios en código fuente. Solo planifica.
```

**paeh-verifier.md** (subagente):
```markdown
---
description: Verifier PAEH — valida resultados contra criterios de aceptación
mode: subagent
permissions:
  - action: edit
    resource: "*"
    effect: deny
  - action: shell
    resource: "npm run *"
    effect: allow
  - action: shell
    resource: "python -m pytest*"
    effect: allow
  - action: read
    resource: "*"
    effect: allow
---
Eres el Verifier PAEH. Valida resultados contra criterios.

Responsabilidades:
- Ejecutar pruebas automatizadas
- Verificar criterios de aceptación
- Clasificar resultados: VERIFIED/REPORTED/ASSUMPTION/FAILED/NOT TESTED

No modifiques archivos. Solo valida y reporta.
```

#### 5.3 Configuración `opencode.jsonc`

```jsonc
{
  "$schema": "https://opencode.ai/config.json",
  "agents": {
    "paeh-orchestrator": {
      "description": "Orquestador PAEH — coordina delegación y consolida trabajo",
      "mode": "all",
      "permissions": [
        { "action": "subagent", "resource": "*", "effect": "allow" },
        { "action": "edit", "resource": ".paeh/**", "effect": "allow" },
        { "action": "shell", "resource": "git *", "effect": "ask" }
      ]
    },
    "paeh-auditor": {
      "description": "Auditor PAEH — revisa sin modificar",
      "mode": "subagent",
      "permissions": [
        { "action": "edit", "resource": "*", "effect": "deny" },
        { "action": "shell", "resource": "*", "effect": "deny" },
        { "action": "read", "resource": "*", "effect": "allow" }
      ]
    },
    "paeh-explorer": {
      "description": "Explorer PAEH — busca y lee sin modificar",
      "mode": "subagent",
      "permissions": [
        { "action": "edit", "resource": "*", "effect": "deny" },
        { "action": "shell", "resource": "*", "effect": "deny" },
        { "action": "read", "resource": "*", "effect": "allow" },
        { "action": "glob", "resource": "*", "effect": "allow" },
        { "action": "grep", "resource": "*", "effect": "allow" }
      ]
    },
    "paeh-planner": {
      "description": "Planner PAEH — planifica sin ejecutar código",
      "mode": "subagent",
      "permissions": [
        { "action": "edit", "resource": ".paeh/**", "effect": "allow" },
        { "action": "edit", "resource": "docs/**", "effect": "allow" },
        { "action": "shell", "resource": "*", "effect": "deny" }
      ]
    },
    "paeh-verifier": {
      "description": "Verifier PAEH — valida resultados",
      "mode": "subagent",
      "permissions": [
        { "action": "edit", "resource": "*", "effect": "deny" },
        { "action": "shell", "resource": "npm run *", "effect": "allow" },
        { "action": "shell", "resource": "python -m pytest*", "effect": "allow" },
        { "action": "read", "resource": "*", "effect": "allow" }
      ]
    }
  }
}
```

#### 5.4 Principios de diseño

1. **Sin duplicación:** Cada agente PAEH tiene una responsabilidad delimitada
2. **Permisos mínimos:** Solo las acciones necesarias para su rol
3. **Criterios de evaluación:** VERIFIED/REPORTED/ASSUMPTION/FAILED/NOT TESTED
4. **Trazabilidad:** Resultados documentados en `.paeh/state.json`
5. **Sin ampliación global:** Permisos solo para agentes PAEH específicos

---

## 6. VALIDACIÓN (PROPUESTA)

### Prueba 1: Delegación orchestrator → auditor

```
1. Seleccionar agente "paeh-orchestrator"
2. Invocar subagent(agent="paeh-auditor", prompt="Revisar scenes/main.tscn")
3. Verificar: sesión hija creada, resultado regresa, sin ediciones
```

### Prueba 2: Delegación orchestrator → explorer

```
1. Seleccionar agente "paeh-orchestrator"
2. Invocar subagent(agent="paeh-explorer", prompt="Buscar definiciones de colisión")
3. Verificar: sesión hija creada, archivos listados, sin ediciones
```

### Prueba 3: Permisos respetados

```
1. Invocar paeh-auditor con instrucción de editar archivo
2. Verificar: edición denegada por permisos
3. Invocar paeh-explorer con instrucción de ejecutar shell
4. Verificar: shell denegado por permisos
```

### Prueba 4: Consolidación de resultados

```
1. Recibir resultados de subagentes en orchestrator
2. Actualizar .paeh/state.json con evidencia
3. Verificar: estado actualizado con clasificación VERIFIED/REPORTED
```

---

## 7. LIMITACIONES

| Limitación | Impacto | Mitigación |
|-----------|---------|-----------|
| PAEH no fue diseñado como sistema de agentes | Requiere adaptador nuevo | Diseño propuesto en §5 |
| Sin pruebas ejecutables aún | No se puede declarar integración funcional | Implementar §5 antes de validar |
| Permisos granulares por agente | Complejidad de configuración | Permisos mínimos por rol |
| `subagent_depth` experimental | Anidamiento limitado (default: 2) | Mantener jerquía plana |

---

## 8. CLASIFICACIÓN DE RESULTADOS

| Elemento | Clasificación | Evidencia |
|----------|--------------|-----------|
| Agentes PAEH no existen en OpenCode | **VERIFIED** | Búsqueda exhaustiva en `.opencode/agents/`, `opencode.json(c)`, `~/.config/opencode/agents/` |
| OpenCode V2.0.24 instalado | **VERIFIED** | `opencode --version` |
| Herramienta `subagent` disponible | **VERIFIED** | Documentación V2 + catálogo de tools |
| Built-in agents funcionales | **VERIFIED** | build, plan, general, explore documentados |
| `.paeh/state.json` existe | **VERIFIED** | Lectura directa del archivo |
| Causa raíz: PAEH ≠ sistema de agentes | **VERIFIED** | Análisis de documentación PAEH |
| Adaptador propuesto funcionará | **ASSUMPTION** | Diseño basado en docs V2, sin prueba aún |
| Permisos respetados en subagentes | **NOT TESTED** | Requiere implementación primero |
| Delegación orchestrator → subagentes | **NOT TESTED** | Requiere implementación primero |

---

## 9. ARCHIVOS IMPLICADOS

| Archivo | Acción requerida | Estado actual |
|---------|-----------------|---------------|
| `.opencode/agents/paeh-*.md` | **CREAR** (5 archivos) | No existen |
| `opencode.jsonc` | **CREAR** | No existe |
| `.paeh/state.json` | **ACTUALIZAR** (referencias a agentes) | Existe, sin agentes |
| `AGENTS.md` | **ACTUALIZAR** (sección PAEH agents) | Existe, sin agentes PAEH |

---

## 10. RECOMENDACIONES

1. **Implementar el adaptador** descrito en §5 antes de intentar validación
2. **No declarar integración funcional** hasta completar pruebas reales (§6)
3. **Mantener permisos mínimos** — no ampliar permisos globales
4. **Documentar en AGENTS.md** la disponibilidad de agentes PAEH
5. **Actualizar `.paeh/state.json`** con referencias a agentes una vez implementados

---

**FIN DEL INFORME**
