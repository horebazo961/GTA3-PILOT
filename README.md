# GTA3-PILOT

[![CI](https://github.com/horebazo961/GTA3-PILOT/actions/workflows/ci.yml/badge.svg)](https://github.com/horebazo961/GTA3-PILOT/actions/workflows/ci.yml)
[![Licencia: MIT](https://img.shields.io/badge/licencia-MIT-blue.svg)](LICENSE)

Prototipo jugable en 3D de mundo urbano abierto, **original** e inspirado en la
*experiencia* de Grand Theft Auto III. Hecho con **Godot 4.8** (GDScript,
Forward Plus, Jolt Physics).

> Este proyecto **no** contiene recursos, código, mapas, audio ni marcas de
> Rockstar Games / Take-Two. Todos los recursos de terceros son **CC0** y su
> procedencia está documentada en [`assets/visual/LICENSES.md`](assets/visual/LICENSES.md)
> y [`docs/resources_licenses.md`](docs/resources_licenses.md).

## Estado actual

- **Alpha 1.1 + Visual Realism Upgrade 0.1** (2026-12-30), integrado en `main`.
- **Gameplay Upgrade 0.2** (2026-12-31): movimiento con aceleración/frenada
  progresivas, sprint, ADS, coyote time y buffer de salto; registro ampliado a
  **6 armas** (SMG, DMR y escopeta automática) con perdigones, caída de daño y
  `bloom`; fuego semi-auto/automático con pestillo; viewmodel y ADS alineados;
  e IA de NPC con cono de visión, oído, memoria del último punto visto,
  búsqueda, alerta a aliados, reacción, strafe y repliegue al recargar.
- Jugable en local: Deathmatch en un distrito procedural de 5×5 manzanas contra
  6 NPC, con vehículo, seis armas, inventario, botiquines y audio procedural.
- Verificado con **182/182** comprobaciones headless en 6 suites y 17 capturas
  en ventana real (AMD Radeon R7 M440, 1280×720, ~42 FPS en juego).
- Multijugador online **no implementado**; el modo actual es un jugador contra
  NPC.

Detalle verificado en:
- [`docs/reports/VISUAL_REALISM_UPGRADE_0_1.md`](docs/reports/VISUAL_REALISM_UPGRADE_0_1.md)
  (cambios visuales, capturas, FPS, hashes del `.exe` y límites conocidos).
- [`docs/reports/evidence/alpha1_1/visual_3d/`](docs/reports/evidence/alpha1_1/visual_3d/)
  (evidencias de la última verificación visual).

## Controles

| Entrada | Acción |
|---|---|
| `WASD` / ratón | Mover / mirar |
| Clic izquierdo / clic derecho | Disparar / apuntar (ADS) |
| `Espacio` / `Shift` | Saltar / sprintar |
| `E` | Interactuar: entrar o salir del vehículo, abrir inventario |
| `F` | Recoger arma, munición o botiquín |
| `R` | Recargar |
| `1`–`6` | Seleccionar arma (las 3 primeras también por InputMap) |
| `V` | Alternar primera / tercera persona |
| `Esc` | Liberar el cursor |

## Requisitos y ejecución

- **Godot 4.8 stable** (el proyecto está configurado para 4.8, Forward Plus).
- No hay dependencias obligatorias ni addons.

Para abrir el proyecto: importar esta carpeta en Godot (`project.godot`) y
pulsar **F5** (escena principal: `scenes/main.tscn`). La primera importación
genera `.godot/`, los `.import` y las texturas extraídas de los `.glb`
(ignorados por Git); se puede hacer por consola:

```bash
Godot_v4.8-stable_win64_console.exe --headless --path . --import
```

### Exportar el ejecutable de Windows

```bash
Godot_v4.8-stable_win64_console.exe --headless --path . \
  --export-release "Default" dist/GTA3-PILOT.exe
```

El resultado son `dist/GTA3-PILOT.exe` y `dist/GTA3-PILOT.pck` (deben permanecer
juntos); `dist/` está ignorado por Git y los hashes de la última exportación
están en `docs/reports/evidence/alpha1_1/visual_3d/hashes_sha256.txt`.

## Pruebas y auditoría

```bash
# Auditoría estática de código, activos y licencias (solo requiere Python 3.10+)
python tools/audit.py

# Verificación completa: auditoría + import + 6 suites headless (182 comprobaciones)
python tools/verify.py --godot /ruta/a/Godot_v4.8-stable_win64_console.exe \
  --out-dir docs/reports/evidence/audit
```

| Suite | Comprobaciones |
|---|---:|
| `tests/test_weapons_inventory.gd` | 41 |
| `tests/test_alpha_gameplay.gd` | 40 |
| `tests/test_spawn_protection.gd` | 16 |
| `tests/test_characters_rig.gd` | 31 |
| `tests/test_audio_phase21.gd` | 22 |
| `tests/test_gameplay_upgrade.gd` | 32 |
| **Total** | **182** |

La CI de GitHub Actions (`.github/workflows/ci.yml`) ejecuta la auditoría
estática y las seis suites headless en Linux con Godot 4.8 en cada `push` a
`main` y en cada `pull_request`.

Todo el procedimiento de auditoría (qué se comprueba, manifiesto SHA-256 de
activos, contratos de juego protegidos, límites y cómo añadir activos) está en
[`AUDIT.md`](AUDIT.md).

## Estructura

```text
scenes/main.tscn                 Escena principal (jugador, HUD, distrito, spawners)
scripts/
  player/player_controller.gd    Movimiento, cámara, combate, vehículo, respawn
  world/district_generator.gd    Distrito procedural 5x5, fachadas GLB y atrezo
  core/game_bootstrap.gd         Arranque de NPC, vehículo y MatchManager
  core/hud.gd                    HUD y pantalla final
systems/
  characters/combat/match/npc/   Rigs, armas, salud, IA, Deathmatch
  vehicle/                       SUV militar (RigidBody3D)
  visuals/visual_assets.gd       Catálogo GLB, escalado/centrado y acabados PBR
  ui/                            Inventario
assets/                          Personajes/animaciones Quaternius y GLB visuales CC0
tests/                           Suites headless (182 comprobaciones)
tools/                           audit.py, verify.py, visual_capture.gd
docs/                            Arquitectura, decisiones, informes y evidencias
AUDIT.md                         Guía de auditoría reproducible
VISUAL_STYLE_GUIDE.md            Guía de estilo visual implementada
```

## Recursos y licencias

- Código del proyecto: licencia **MIT** (`LICENSE`).
- Personajes y animaciones: **Quaternius** (CC0), detalle en
  `assets/characters/quaternius/licenses/`.
- Armas, munición, botiquín, SUV, edificios y atrezo: **Quaternius y Kenney**
  (CC0) vía `Touhid-HZ/shooter-asset-library`; inventario archivo por archivo en
  `assets/visual/LICENSES.md`.
- Audio: procedural propio (`systems/combat/audio_manager.gd`).
- Integridad de todos los archivos de `assets/`: manifiesto SHA-256 en
  `docs/audit/asset_manifest.json` (se regenera con
  `python tools/audit.py --update-manifest`).

## Límites conocidos

- Sin LOD ni oclusión; ~42 FPS en juego en R7 M440 a 1280×720 (no llega a 60
  FPS estables).
- Los edificios tienen fachadas detalladas solo en una o dos caras.
- En tercera persona el rig no sostiene el arma en la mano (el viewmodel se
  oculta).
- Sin tecla de reinicio tras `FIN`; hay que cerrar y reabrir.
- Multijugador online no implementado.

Ver el detalle y las condiciones de medida en
[`docs/reports/VISUAL_REALISM_UPGRADE_0_1.md`](docs/reports/VISUAL_REALISM_UPGRADE_0_1.md).
