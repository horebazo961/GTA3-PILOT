# Conceptual architecture — GTA3-PILOT

**Status:** proposal only  
**Date:** 2026-12-24  
**Evidence:** none from code (repository unavailable). This is a planning scaffold.

These modules describe a typical 3D urban open-world layout. They are **not** an authorization to implement them all.

| Module | Intent | Exists in repo? |
|--------|--------|-----------------|
| Player Controller | Locomotion, input, state | UNKNOWN |
| Camera System | Follow / combat / vehicle cams | UNKNOWN |
| Character System | Animations, ragdoll hooks | UNKNOWN |
| Vehicle System | Enter/exit, vehicle types | UNKNOWN |
| Driving Physics | Traction, collisions | UNKNOWN |
| World / City System | Streaming, districts | UNKNOWN |
| NPC / Pedestrian AI | Spawn, walk, react | UNKNOWN |
| Traffic System | Vehicle AI on roads | UNKNOWN |
| Mission System | Scripts, checkpoints, rewards | UNKNOWN |
| Interaction System | Doors, pickups, dialogue triggers | UNKNOWN |
| Inventory / Equipment | Weapons, items | UNKNOWN |
| Combat System | Targeting, damage, feedback | UNKNOWN |
| Audio System | SFX, music layers | UNKNOWN |
| Save / Load System | Player + world snapshot | UNKNOWN |
| UI / HUD | Health, wanted, mission text | UNKNOWN |
| Quality Assurance | Automated + playtest gates | UNKNOWN |

## Design priorities (proposed)

1. Modular boundaries with clear ownership of state
2. Performance budget for dense urban scenes
3. Testable pure logic (damage tables, mission graph) outside the engine when possible
4. PAEH state + Decision Records for architecture choices

## Next verification

Once a repository exists: map each row to real paths/scenes/scripts and reclassify Exists column as VERIFIED / absent.
