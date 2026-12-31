# Visual Realism Upgrade 0.1 — Informe final verificado

- **Estado:** completado y verificado en local (pruebas headless, capturas en
  ventana real y ejecutable Windows re-exportado y ejecutado).
- **Fecha:** 2026-12-30.
- **Rama:** `feat/visual-realism-upgrade-0.1` (parte de `4f7b1ca`,
  `feat/playable-alpha-1.1`).
- **Commit de código:** `c0aed03` — `feat(visual): integrar modelos CC0 de
  armas, pickups, SUV y distrito`. El presente informe y las evidencias van en
  el commit siguiente de la misma rama.
- **Entorno de medida:** Windows, Godot 4.8-stable, Vulkan Forward+,
  AMD Radeon R7 M440, ventana 1280×720.
- **Evidencias:** `docs/reports/evidence/alpha1_1/visual_3d/`.

## 1. Qué se ha cambiado

| Elemento | Antes (código base `4f7b1ca`) | Ahora (verificado en capturas) |
|---|---|---|
| Personajes jugador/NPC | `CharacterRig` con GLTF de Quaternius + animaciones UAL1 | Sin cambios; se verificó en ventana que se renderizan correctamente (`04_npc_1.png`, `04_npc_2.png`, `09_third_person_rig.png`) |
| Arma en primera persona | Un `BoxMesh` con color plano | GLB por arma (pistola, rifle de asalto, escopeta) con acabado PBR y fogonazo en la boca del cañón (`08_viewmodel_*.png`) |
| Pickups | Cajas genéricas y esferas de detección | GLB de arma, cartuchos reales de munición (uno por tipo) y healthpack; anillo emisivo como marcador (`05_*`, `06_*`, `07_*`) |
| Vehículo | Dos `BoxMesh` + cuatro `CylinderMesh` | SUV CC0 texturizado con tintes militares; misma colisión y física (`03_vehicle_suv.png`, `09_third_person_rig.png`, `10_exe_window.png`) |
| Edificios | 25 `BoxMesh` de colores planos | 25 fachadas GLB del Downtown City MegaKit con texturas PBR 512×512, encajadas en la colisión original |
| Distrito | Asfalto + aceras + cajas | Además: 50 farolas, 13 jardineras, 25 equipos de aire en azotea y líneas de carril en un `MultiMeshInstance3D` (`02_city_overview.png`) |
| Vista inicial | El jugador aparecía mirando al horizonte vacío (`yaw = 0`) | Aparece mirando al interior del distrito (`yaw = -2.35`), con edificios, farolas, NPC y vehículo en pantalla (`01_spawn_fps.png`) |
| Tercera persona | El viewmodel flotaba junto a la cámara | El viewmodel se oculta en tercera persona; el rig del jugador queda limpio (`09_third_person_rig.png`) |

No se ha modificado la lógica de combate, daño, salud, inventario, IA, match,
física del vehículo ni colisiones. Las cajas de colisión originales de
edificios, aceras, vehículo y pickups se conservan.

### Archivos de código

- `systems/visuals/visual_assets.gd` (nuevo): catálogo de rutas GLB, caché de
  escenas, AABB combinado, centrado/escalado, acabados PBR de armas y SUV.
- `systems/combat/weapon_base.gd`: viewmodel GLB, cálculo de boca del cañón,
  visibilidad en primera/tercera persona.
- `systems/combat/weapon_manager.gd`: `set_viewmodel_visible()`.
- `systems/combat/pickup_interaction.gd`: visual GLB por tipo de pickup,
  cartuchos agrupados, anillo emisivo; se mantiene `Area3D` y `payload`.
- `systems/vehicle/military_vehicle.gd`: SUV GLB tintado en `_build_mesh()`.
- `scripts/world/district_generator.gd`: fachadas GLB, orientación de
  fachadas, atrezo de calle/azotea y líneas de carril.
- `scripts/player/player_controller.gd`: `yaw` inicial y aplicación en `_ready`.
- `tests/test_weapons_inventory.gd`: `T13c_movimiento_funciona` mide ahora el
  desplazamiento horizontal (`> 0.5 m`) en lugar de asumir que el jugador mira
  a `-Z`, porque el `yaw` inicial cambió a propósito.
- `tools/visual_capture.gd` (nuevo): capturas en ventana real y medición de FPS.
- `assets/visual/LICENSES.md`, `docs/resources_licenses.md`,
  `VISUAL_STYLE_GUIDE.md`: inventario de licencias y guía de estilo real.
- `.gitignore`: ignora las texturas PNG que el importador de Godot extrae de
  los `.glb` (`assets/visual/**/*_T_*.png`, 67 archivos, 16,5 MB); se
  regeneran con `--import` y no se versionan.

## 2. Assets y licencias

14 modelos `.glb` CC0 descargados de
<https://github.com/Touhid-HZ/shooter-asset-library> (packs originales de
Quaternius y Kenney):

- Armas: `q-guns50-pistol-1`, `q-guns50-assaultrifle2-1`, `q-guns50-shotgun-1`.
- Munición: `k-weapon-ammo-uzi`, `k-weapon-ammo-machinegun`,
  `k-weapon-ammo-shotgun`.
- Médico: `q-scifi-ess-prop-healthpack`.
- Vehículo: `q-cars-suv`.
- Distrito: 3 edificios (`large-2`, `medium-2-001`, `small-1`), farola,
  jardinera y equipo de aire acondicionado.

No hay recursos de Rockstar Games. El detalle archivo por archivo, con URL de
origen, pack, autor y licencia, está en `assets/visual/LICENSES.md`.

## 3. Verificación

### 3.1 Importación y carga headless

- `Godot_v4.8-stable_win64_console.exe --headless --path GTA3-PILOT --import`
  termina sin errores; `VisualAssets` queda registrado en la caché de clases
  globales.
- Arranque headless (`--quit-after 4`):
  `[DistrictGenerator] Generated 5x5 blocks (seed=42)`,
  `[WeaponSpawner] 13 pickups (seed=777, min_spacing=7.0)`,
  `[ALPHA] Bootstrap OK — NPC, vehículo y Deathmatch activos`.

### 3.2 Pruebas automáticas (headless)

| Suite | Resultado | Log |
|---|---|---|
| `tests/test_weapons_inventory.gd` | 41/41 | `test_weapons_inventory.txt` |
| `tests/test_alpha_gameplay.gd` | 40/40 | `test_alpha_gameplay.txt` |
| `tests/test_spawn_protection.gd` | 16/16 | `test_spawn_protection.txt` |
| `tests/test_characters_rig.gd` | 31/31 | `test_characters_rig.txt` |
| `tests/test_audio_phase21.gd` | 22/22 | `test_audio_phase21.txt` |
| **Total** | **150/150** | |

Nota: el log de `test_alpha_gameplay` contiene una línea
`ERROR: Parameter "material" is null.` durante la ejecución headless; las 40
comprobaciones pasan igualmente y no se observa en la ejecución en ventana ni
en el ejecutable exportado. `test_characters_rig` emite un aviso de instancias
`ObjectDB` liberadas al salir, también con 31/31 correctas.

### 3.3 Capturas en ventana real

Ejecutado con `tools/visual_capture.gd` sobre la escena principal real, con
render Vulkan Forward+ en AMD Radeon R7 M440 a 1280×720 y VSync desactivado.
La herramienta congela la IA de los NPC y fija la protección de aparición solo
durante la sesión de captura; no cambia el código del juego.

| Archivo | Contenido |
|---|---|
| `01_spawn_fps.png` | Vista inicial real del jugador en primera persona, mirando a la esquina de la manzana 0,0 |
| `02_city_overview.png` | Panorámica del distrito: edificios texturizados, farolas, azoteas, líneas de carril, SUV, NPC y pickups |
| `03_vehicle_suv.png` | SUV militar en la calle, visto desde atrás en 3/4 con el distrito de fondo |
| `04_npc_1.png`, `04_npc_2.png` | Los dos rigs de NPC (hombre y mujer) junto a fachadas y farolas |
| `05_pickup_weapon_pistol.png`, `_rifle.png`, `_shotgun.png` | Pickups de las tres armas con su modelo GLB y anillo |
| `06_pickup_ammo_9mm.png`, `_556.png`, `_12ga.png` | Pickups de munición: tres modelos distintos de cartuchos |
| `07_pickup_medical_medkit.png` | Pickup de botiquín (healthpack) |
| `08_viewmodel_pistol.png`, `_rifle.png`, `_shotgun.png` | Las tres armas equipadas en primera persona, con HUD y nombre del arma |
| `09_third_person_rig.png` | Tercera persona: rig del jugador, viewmodel oculto, SUV y ciudad |
| `10_exe_window.png` | Captura de pantalla real de la ventana del ejecutable exportado (`GTA3-PILOT.exe`) |

### 3.4 FPS medidos

De `docs/reports/evidence/alpha1_1/visual_3d/fps_log.txt` (última pasada,
1280×720, Forward+, VSync desactivado, media de 2,0–2,5 s contando frames de
proceso):

| Vista | FPS |
|---|---|
| Spawn en primera persona | 43,1 |
| Panorámica de la ciudad (25 manzanas) | 48,2 |
| Juego con rifle equipado | 42,4 |
| Tercera persona | 42,0 |

La medición no es un benchmark cerrado: en la primera pasada en frío (con
compilación de shaders) la panorámica marcó 24,8 FPS; con la caché caliente se
ha movido entre 48 y 60 FPS, y la tercera persona entre ~37 y ~44 FPS según la
pasada. El log final es el que se conserva en evidencias.

### 3.5 Exportación Windows y ejecución del ejecutable

- Exportación:
  `Godot_v4.8-stable_win64_console.exe --headless --path GTA3-PILOT --export-release "Default" dist/GTA3-PILOT.exe`
  → código de salida 0 (`export_windows.txt`).
- Artefactos en `GTA3-PILOT/dist/` (ignorados por git según `.gitignore`):

| Archivo | Tamaño | SHA-256 |
|---|---|---|
| `GTA3-PILOT.exe` | 104 418 304 B | `32A5AF32DDCCCAF2B4A5A8A114594EC52D3F492C7D406806D87BCC445E4D4249` |
| `GTA3-PILOT.pck` | 38 215 132 B | `BF26BDC08E417BE3756453AE77EC538778199F1AE118EEF590BA683F9A091C9F` |
| `GTA3-PILOT.console.exe` | 68 809 B | `228878BC7BB1A82086880CA6FD6858F4607AB310022C1FAAE62F3F09116C373C` |

- Ejecución con consola (`GTA3-PILOT.console.exe --quit-after 360`): código de
  salida 0, dispositivo `AMD - AMD Radeon R7 M440`, `Forward+`, y los tres
  mensajes de arranque (`DistrictGenerator`, `WeaponSpawner`, `[ALPHA] Bootstrap
  OK`), sin errores de script (`exe_console_run.txt`).
- Ejecución gráfica de `GTA3-PILOT.exe`: ventana real `GTA3-PILOT`
  1280×720, HUD y ciudad nueva renderizadas; captura en `10_exe_window.png`
  (tomada con captura de pantalla de Windows sobre el proceso real, no desde
  el editor).

## 4. Límites conocidos

- Los edificios del kit tienen fachadas detalladas solo en una o dos caras
  (el `large-2` en +Z y -X locales; `medium`/`small` solo en +Z). Se orientaron
  para que las caras detalladas miren hacia `-X/-Z` (el lado de aparición); sus
  caras traseras muestran ladrillo/molduras sin ventanas. No se usan LOD ni
  oclusión.
- En tercera persona el rig no sostiene el arma en la mano; el viewmodel se
  oculta para no dejar un arma flotante.
- El rendimiento medido (~42 FPS en juego en R7 M440 a 1280×720) no llega a
  60 FPS estables; la panorámica con toda la ciudad visible es la vista más
  costosa.
- La captura `03_vehicle_suv.png` muestra el SUV desde atrás; no se hizo una
  captura adicional desde el frente.
- No se han probado mandos ni otras resoluciones; las pruebas y capturas son
  con teclado/ratón programático y 1280×720.

## 5. Cómo reproducir

```text
# 1. Importar recursos (genera .import, texturas extraídas y caché de clases)
Godot_v4.8-stable_win64_console.exe --headless --path GTA3-PILOT --import

# 2. Pruebas automáticas (headless)
Godot_v4.8-stable_win64_console.exe --headless --path GTA3-PILOT --script res://tests/test_weapons_inventory.gd
Godot_v4.8-stable_win64_console.exe --headless --path GTA3-PILOT --script res://tests/test_alpha_gameplay.gd
Godot_v4.8-stable_win64_console.exe --headless --path GTA3-PILOT --script res://tests/test_spawn_protection.gd
Godot_v4.8-stable_win64_console.exe --headless --path GTA3-PILOT --script res://tests/test_characters_rig.gd
Godot_v4.8-stable_win64_console.exe --headless --path GTA3-PILOT --script res://tests/test_audio_phase21.gd

# 3. Capturas y FPS en ventana real (NO headless)
Godot_v4.8-stable_win64_console.exe --path GTA3-PILOT -s res://tools/visual_capture.gd

# 4. Exportar Windows
Godot_v4.8-stable_win64_console.exe --headless --path GTA3-PILOT --export-release "Default" dist/GTA3-PILOT.exe
```

## 6. Notas de limpieza

- Se eliminaron restos sin seguimiento de intentos anteriores que no estaban
  referenciados por el juego (`scenes/vertical_slice`, `scenes/weapons`,
  `scenes/enemies`, `scripts/core/reticle.gd`,
  `scripts/player/vertical_slice_player.gd`, `test_script.gd`,
  `tests/test_aim_camera.gd`, `artifacts/` y el informe previo
  `ALPHA_1_1_INTEGRATION_CORRECTION_REPORT.md`). También se retiraron el GLB de
  bolardo descargado y no usado y los scripts de inspección puntuales.
- `docs/reports/INFORME_AUDITORIA_PAEH.1.md` es un documento ajeno a este
  trabajo: no se ha modificado, no se ha añadido a git y sigue sin seguimiento.
