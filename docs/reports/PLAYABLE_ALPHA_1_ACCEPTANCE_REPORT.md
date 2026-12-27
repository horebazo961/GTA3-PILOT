# PLAYABLE ALPHA 1.0 — INFORME DE ACEPTACION

**Proyecto:** GTA3-PILOT  
**Motor:** Godot 4.8 · GDScript  
**Rama:** `feat/playable-alpha-1`  
**Fecha:** 2026-12-26  
**Hardware objetivo:** AMD Radeon R7 M440  

## 1. Auditoria previa

| Elemento | Estado |
|---|---|
| `main` @ `6f23d7c` | Sin armas |
| `feat/weapons-inventory` @ `2c5c18c` | Fase 1 completa |
| Audio 2.1 | Integrado (SfxBank + AudioManager) |

Rama: `feat/playable-alpha-1` desde weapons-inventory + audio + Alpha systems.

## 2. Arquitectura

| Sistema | Estado |
|---|---|
| PlayerController (inercia, FPS/TPS, ADS, vehiculo) | IMPLEMENTED |
| WeaponManager / WeaponBase / WeaponData | CONSERVADO |
| AudioManager / SfxBank | INTEGRADO |
| NpcController / NpcSpawner | IMPLEMENTED |
| MilitaryVehicle | IMPLEMENTED |
| MatchManager Deathmatch | IMPLEMENTED |
| GameBootstrap | IMPLEMENTED |
| HUD marcador DM | AMPLIADO |

## 3. Controles

WASD, Shift, Space, raton, LMB/RMB, R, 1/2/3, F recoger, **E** inventario/vehiculo, **V** FPS/TPS, Esc.

## 4. Evidencias

```
IMPLEMENTED: integracion, movimiento, FPS/TPS, NPC, vehiculo, Deathmatch, audio, HUD
TESTED (sandbox): estructura y referencias
NOT TESTED: playtest Godot 4.8, R7 M440, export Windows
LIMITACIONES: modelos primitivos, sin AnimationTree, NPC sin navmesh
```

## 5. Git

- Rama: `feat/playable-alpha-1`
- Sin merge a main sin autorizacion
