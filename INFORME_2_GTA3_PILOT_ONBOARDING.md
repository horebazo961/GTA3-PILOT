# INFORME 2 — GTA3 PILOT ONBOARDING

**Fecha:** 2026-12-24  
**Paquete:** `/home/workdir/artifacts/GTA3-PILOT`

---

## 1. Ubicación del repositorio

**No encontrado.**

No existe un repositorio GTA3-PILOT en el workspace ni una URL proporcionada.  
Se creó un **paquete de onboarding** en artifacts para identidad PAEH + documentación.  
**Acción requerida:** indicar URL de clone o autorizar creación de repositorio vacío.

## 2. Estado Git

N/A (sin repositorio de juego).

## 3. Motor y versión

| Campo | Valor | Clasificación |
|-------|--------|---------------|
| Motor | UNKNOWN | UNKNOWN |
| Versión | UNKNOWN | UNKNOWN |

No se inventó motor. PVE (Godot 4.3) se confirmó como proyecto **distinto** y no se modificó.

## 4. Arquitectura existente

Ninguna inspeccionada (sin código de juego).

## 5. Inventario de funcionalidades

Todo UNKNOWN / ausente hasta inspección real.

## 6. Estado inicial del proyecto

Documentos:

- `PROJECT_PROFILE.md`
- `PROJECT_STATE.md`
- `docs/architecture/CONCEPTUAL_MODULES.md`
- `docs/architecture/ROADMAP.md`
- `docs/decisions/DR-20261224-001-ONBOARDING.md`
- `docs/reports/ONBOARDING_REPORT.md`

## 7. Estado persistido (PAEH)

```bash
PYTHONPATH=/home/workdir/artifacts/PAEH_CORE_v0.3 \
  python -m paeh status --project-root /home/workdir/artifacts/GTA3-PILOT
```

- id: `gta3-pilot`
- name: `GTA3-PILOT`
- phase: `onboarding`
- objective: inspect repo, document architecture and roadmap; no gameplay yet
- evidence.unknowns: engine, engine_version, existing_scenes, existing_gameplay, repository_url
- evidence.assumptions: original content only; PAEH manages state independently

Archivo: `GTA3-PILOT/.paeh/state.json`

## 8. Decisiones documentadas

- `DR-20261224-001-ONBOARDING` — onboarding sin repositorio local (ACCEPTED)

## 9. Arquitectura propuesta

Módulos conceptuales (Player, Camera, Character, Vehicle, Driving, World, NPC, Traffic, Mission, Interaction, Inventory, Combat, Audio, Save/Load, UI, QA).  
Tabla en `docs/architecture/CONCEPTUAL_MODULES.md`. **No implementados.**

## 10. Roadmap

- **Phase 0 (actual):** onboarding + inspección  
- **Phase 1 (propuesta):** vertical slice move + camera + one interaction  
- **Phase 2:** vehicle prototype  
- **Phase 3:** world stub  
- Posteriores: NPC/traffic, missions, combat, audio/UI, save, QA  

Detalle: `docs/architecture/ROADMAP.md`

## 11. Primera fase recomendada

Completar **Phase 0** con repositorio real:

1. Clonar o crear repo  
2. Inspeccionar motor y archivos  
3. Actualizar `.paeh/state.json` con datos VERIFIED  
4. Ajustar roadmap a rutas reales  
5. Solicitar autorización explícita para Phase 1  

**No se implementó funcionalidad jugable.**

---

## Independencia

| Espacio | Ruta | Estado |
|---------|------|--------|
| PAEH Core | `artifacts/PAEH_CORE_v0.3` | Verificado |
| GTA3-PILOT | `artifacts/GTA3-PILOT` | Onboarding only |
| PVE / WWII Combat | `artifacts/PVE` | No modificado |
