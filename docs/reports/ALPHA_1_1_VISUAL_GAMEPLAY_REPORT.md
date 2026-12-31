# Alpha 1.1 — Informe de renovación visual y de jugabilidad

> **Estado:** EN PROGRESO. Fase 1 completada y verificada; Fases 2–9 pendientes.
> Rama: `feat/playable-alpha-1.1`. Fecha de este corte: 2026-12-27.
> Diagnóstico de partida: `docs/reports/ALPHA_1_1_BASELINE_AUDIT.md` (Fase 0, commit `4d0103f`).
> Este informe se completa al cerrar cada fase; la tabla de aceptación final está en §8.

## 1. Resumen ejecutivo

Alpha 1.1 sustituye los marcadores geométricos de Alpha 1.0 por una presentación
3D coherente (personajes articulados con esqueleto y animaciones reales, armas,
vehículo, ciudad y HUD) y pule el combate, la IA, el vehículo y el equilibrio sin
romper las funcionalidades ni las suites de Alpha 1.0. El trabajo se ejecuta fase
por fase con verificación headless, comprobación visual en ventana y commits
pequeños; nada se publica ni se fusiona con `main` sin autorización expresa.

Progreso por fase:

| Fase | Contenido | Estado |
|---|---|---|
| 0 | Auditoría de línea base | ✅ Completada (`4d0103f`) |
| 1 | Personajes 3D articulados y animaciones | ✅ Completada (este corte) |
| 2 | Armas, apuntado, balística y viewmodel | ⏳ Pendiente |
| 3 | HUD y feedback de combate | ⏳ Pendiente |
| 4 | Diferenciación de armas y daño por zona | ⏳ Pendiente |
| 5 | Vehículo | ⏳ Pendiente |
| 6 | Mundo/ciudad y props | ⏳ Pendiente |
| 7 | IA de NPC (percepción, cobertura, reacción) | ⏳ Pendiente |
| 8 | Equilibrio y protección de aparición | ⏳ Pendiente |
| 9 | Verificación integral, rendimiento y exportación | ⏳ Pendiente |

## 2. Estado inicial y causas raíz (Fase 0)

El diagnóstico completo está en `ALPHA_1_1_BASELINE_AUDIT.md` (secciones A–J).
Resumen de lo que afecta a esta fase:

- **Sin recursos 3D**: `assets/` solo contenía `.gitkeep`. El jugador era una
  `CapsuleMesh` y cada NPC una cápsula roja con una esfera color piel por cabeza,
  sin esqueleto, ropa, rostro ni animación.
- **Sin animaciones**: no existía `AnimationPlayer` ni banco de clips.
- **Contratos de nodos y física**: las pruebas y el juego dependen de
  `Player/Collision` (`CapsuleShape3D`), `Player/Mesh`, `Player/CameraPivot/Camera3D`,
  `Player/Health`, `Player/WeaponManager`, `HUD/InventoryUI` y de los grupos/nodos
  de NPC. La física del jugador y de los NPC debía seguir siendo la cápsula.
- **Línea base verde** (Fase 0): `test_weapons_inventory` 41/41,
  `test_audio_phase21` 22/22, `test_alpha_gameplay` 40/40,
  `test_spawn_protection` 16/16, `test_syntax.py` OK.

## 3. Recursos de terceros y licencias

Todos los recursos externos son **CC0 1.0 Universal** (dominio público) de
Quaternius, descargados de itch.io el 2026-12-27. No se usa ningún recurso de
GTA, DAYZ ni de otros juegos comerciales. Detalle ampliado en
`assets/characters/quaternius/README.md` y `assets/animations/quaternius/README.md`.

| Pack | Uso | ZIP (SHA-256) |
|---|---|---|
| Universal Base Characters [Standard] | Cabezas (Superhero Male/Female), pelo, ojos | `Universal Base Characters[Standard].zip` 128 968 391 B — `FDBF1804C90DFC1EA03E992BFF7DA2DFD1A79318E13270A660180F9308455F40` |
| Modular Character Outfits - Fantasy [Standard] | Outfits Legacy `Male_Ranger` (jugador), `Male_Peasant` y `Female_Peasant` (NPC) | `Modular Character Outfits - Fantasy[Standard].zip` 268 858 174 B — `D7D1196601DDEADEDFB7288F8E5624C35AD1A7287FC68DE97C223B6E8CE2B926` |
| Universal Animation Library [Standard] | `Unreal-Godot/UAL1_Standard.glb`: 43 clips in-place sin root motion | `Universal Animation Library[Standard].zip` 15 904 933 B — `CC73FC4E495B82958207316596317A3F40B9FA38065BDE1027937452DA537724` |

Licencias originales incluidas junto a los recursos
(`assets/characters/quaternius/licenses/`,
`assets/animations/quaternius/LICENSE_UniversalAnimationLibrary.txt`).

### 3.1 Personajes generados y transformaciones

Script reproducible en el repo: `tools/merge_quaternius_characters.py`
(fuentes sin importar en `assets/characters/quaternius/source/` con `.gdignore`).
Genera tres glTF con un único esqueleto de 65 huesos y texturas PBR compartidas
(`assets/characters/quaternius/textures/`, 24 mapas):

| Archivo | Composición | Mallas | Peso `.bin` |
|---|---|---|---|
| `characters/survivor_male_ranger.gltf` | Cabeza Superhero Male + `Male_Ranger` (capucha, peto, hombrera, brazales, cinturones, botas) | 12 | 1,59 MB |
| `characters/bandit_male_peasant.gltf` | Cabeza Superhero Male + `Male_Peasant` + `Hair_SimpleParted` | 8 | 0,76 MB |
| `characters/bandit_female_peasant.gltf` | Cabeza Superhero Female + `Female_Peasant` + `Hair_Buns` | 8 | 0,97 MB |

Transformaciones (documentadas también en el README del recurso):

1. Fusión de cabeza + outfit + pelo en un glTF con un solo `Armature` de 65
   huesos (los tres packs comparten rig y orden de huesos).
2. La malla base `Superhero_*_FullBody` se recorta a los triángulos con peso
   `Head + neck_01 > 0.5` (1 555–1 644 vértices, 2 844–3 020 triángulos) para que
   la piel no atraviese la ropa.
3. Corrección de URIs inexistentes del pack base (`T_Hair_1_Normal_png.png` →
   `T_Hair_1_Normal.png`, `T_Eye_Normal_png.png` → `T_Eye_Normal.png`).
4. Texturas originales de 2048–4096 px reducidas a 1024 px con
   `ffmpeg -vf scale=1024:1024:flags=lanczos` (ojos a 256 px): 24 PNG, 18,1 MB,
   para el presupuesto de VRAM de la Radeon R7 M440.
5. Atributos `COLOR_0/COLOR_1` descartados; se conservan POSITION, NORMAL,
   TEXCOORD_0, JOINTS_0 y WEIGHTS_0. Los outfits Legacy no tienen morph targets.
6. El nodo de malla de la cabeza se llama `Base_Head`: con el nombre `Head`
   duplicado, Godot renombraba el hueso a `Head_2` y las pistas UAL de la cabeza
   (`Armature/Skeleton3D:Head`) no se aplicaban. Verificado con `Hit_Head`.
7. El pelo y las cejas se tiñen en tiempo de ejecución a marrón oscuro
   (`CharacterRig.HAIR_TINT`) porque la textura base es gris claro.

## 4. Fase 1 — Personajes 3D articulados y animaciones

### 4.1 Arquitectura

- **`systems/characters/character_rig.gd`** (`class_name CharacterRig`, `Node3D`):
  rig visual compartido por jugador y NPC. No contiene lógica de salud, armas ni
  IA; solo representa el estado que le indican. Construye el modelo elegido
  (`Model.RANGER_MALE`, `PEASANT_MALE`, `PEASANT_FEMALE`), lo gira 180° (el glTF
  mira a +Z y el juego usa −Z), inyecta las librerías del `AnimationPlayer` de
  UAL (cacheadas una sola vez de forma estática) y aplica el tinte de pelo.
- **Máquina de estados de animación** en el propio rig:
  - Locomoción por velocidad horizontal real: `Idle` (< 0,35 m/s), `Walk`
    (< 3,4 m/s), `Jog_Fwd` (andar/correr) y `Sprint` (corriendo > 6,2 m/s con
    sprint). La velocidad de reproducción se escala con la velocidad.
  - Apuntado: `Pistol_Idle` / `Pistol_Aim_Neutral` cuando `set_aiming(true)`.
  - Acciones de un disparo con retorno automático a la animación base:
    `Pistol_Shoot` (bloqueo 0,32 s), `Pistol_Reload` (escala ajustada a la
    duración real de recarga del arma), `Hit_Chest`, `Jump_Land`.
  - Salto: `Jump` en el aire; `Jump_Land` al aterrizar.
  - Muerte: `Death01` persistente (`is_dead()`), `reset_state()` para el respawn.
  - `get_head_world_position()` / `get_bone_world_position()` ya disponibles para
    las barras de salud y el apuntado de fases siguientes.
- **Jugador** (`scripts/player/player_controller.gd`, `scenes/main.tscn`):
  `Player/Mesh` pasa de `MeshInstance3D` con `CapsuleMesh` a `Node3D` que contiene
  `CharacterRig` (`RANGER_MALE`). En FPS el rig está oculto; en TPS (`V`) se
  muestra completo. El salto, disparo (`_handle_shoot()`), recarga, impacto
  recibido y respawn reflejan su estado en el rig. La cápsula física
  `Player/Collision` y las rutas de cámara/armas/salud no cambian.
- **Vehículo**: al entrar se oculta el jugador como antes; no se requiere rig
  especial hasta Fase 5.
- **NPC** (`systems/npc/npc_controller.gd`, `npc_spawner.gd`): se eliminan cápsula
  roja y esfera de cabeza; cada NPC crea un `CharacterRig` alternando
  `PEASANT_MALE` / `PEASANT_FEMALE` (también en el respawn). `PATROL` → `Walk`,
  `CHASE` → `Jog_Fwd` con `Walk`/`Jog_Fwd` según velocidad, `ATTACK`/`RELOAD` →
  apuntado, recarga (`Pistol_Reload` a 2,0 s), disparo (`Pistol_Shoot`), impacto
  (`Hit_Chest`) y muerte (`Death01` seguido de la lógica de respawn existente).
  La cápsula de colisión y el modelo de IA/daño siguen intactos.

### 4.2 Archivos modificados / añadidos en la fase

- `systems/characters/character_rig.gd` (nuevo)
- `scripts/player/player_controller.gd` (rig + `_handle_shoot()` extraído)
- `scenes/main.tscn` (`Mesh` del jugador sin `CapsuleMesh`)
- `systems/npc/npc_controller.gd`, `systems/npc/npc_spawner.gd`
- `assets/characters/quaternius/…` (modelos, texturas, fuentes, licencias, README)
- `assets/animations/quaternius/…` (UAL, licencias, README)
- `tools/merge_quaternius_characters.py`
- `tests/test_characters_rig.gd` (nuevo, 23 pruebas / 31 comprobaciones contadas)
- `docs/reports/ALPHA_1_1_VISUAL_GAMEPLAY_REPORT.md` (este informe)

### 4.3 Pruebas y verificación

Suite nueva `tests/test_characters_rig.gd` (headless): carga de los 3 glTF,
esqueleto de 65 huesos con huesos requeridos (`Head` incluido), mallas ≥ 8 y
≥ 4 000 vértices sin cápsulas/esferas, materiales PBR con textura de albedo y
normal, banco UAL completo (43 clips, pistas `Armature/Skeleton3D:*`, loops
correctos, in-place), máquina de estados del rig aislado, jugador con rig bajo
`Player/Mesh` (oculto en FPS, visible en TPS), reacción a daño, disparo y recarga
reales del `WeaponManager` reflejados en el rig, NPC con rigs y sin cápsula
visual, animaciones de patrulla/persecución/apuntado, impacto, disparo y muerte
con respawn provisto de rig. **Resultado: 31/31** (`RESULTADO: 31/31 pruebas
correctas`, exit 0).

| Suite | Resultado |
|---|---|
| `tests/test_characters_rig.gd` (nueva) | **31/31**, exit 0 |
| `tests/test_weapons_inventory.gd` | **41/41**, exit 0 |
| `tests/test_audio_phase21.gd` | **22/22** (0 fallos), exit 0 |
| `tests/test_alpha_gameplay.gd` | **40/40**, exit 0 |
| `tests/test_spawn_protection.gd` | **16/16**, exit 0 |
| `test_syntax.py` | **OK** |

Evidencia: `docs/reports/evidence/alpha1_1/fase1/tests_fase1.txt` (salidas) y
`docs/reports/evidence/alpha1_1/fase1/f1_*.png` (ventana real).

**Comprobación visual en ventana (no headless):** Godot 4.8 GUI sobre la Radeon
R7 M440, jugador quieto en FPS, `V` → TPS en reposo, correr con `W`, salto con
Espacio, giro de cámara con ratón. Se observa al ranger con capucha y armadura
verde, animación de carrera/salto, dos NPC campesinos (masculino y femenino) en
la calle que apuntan y disparan al jugador; HUD de Alpha 1.0 intacto (salud,
DM, Kills, protección de respawn). `stderr` del proceso: 0 B; consola con
`Project FPS: 60 (16.66 mspf)` estable (59–60). Capturas:
`f1_01_fps_inicio.png`, `f1_02_tps_reposo.png`, `f1_03_tps_corriendo.png`,
`f1_04_tps_salto.png`, `f1_05_tps_girado.png`.
Renders de control de los modelos y clips en `render_lineup_idle.png`,
`render_lineup_aim.png`, `render_lineup_hithead.png`,
`render_closeup_male_peasant.png` (mismo motor, escena de estudio).

### 4.4 Limitaciones conocidas al cierre de Fase 1

- En primera persona no se muestra el cuerpo (sí el arma de Alpha 1.0); brazos y
  viewmodel en primera persona llegan en Fases 2–3.
- UAL Standard no incluye clips de rifle/escopeta; apuntado y disparo de todas
  las armas usan de momento la familia `Pistol_*`. `Crouch_*`, `Roll`, `Driving`,
  `PickUp_Table` están en el banco pero aún no cableados.
- Los NPC usan dos variantes visuales (campesino/campesina) y todos comparten la
  misma animación de apuntado/disparo; la IA y el equilibrio se abordan en
  Fases 7–8.
- La muerte del jugador sigue siendo respawn inmediato (contrato de Alpha 1.0 y
  P0); el rig se reinicia en `_respawn()`.

## 5. Fases 2–9 (pendiente)

Se completarán en los siguientes cortes sobre la misma rama, añadiendo aquí la
evidencia y las mediciones de cada fase.

## 8. Tabla de aceptación final

| Área | Estado | Evidencia |
|---|---|---|
| Fase 0 — Auditoría de línea base | ✅ PASS | `ALPHA_1_1_BASELINE_AUDIT.md`, `14_baseline_tests.txt` |
| Fase 1 — Personajes 3D articulados y animaciones | ✅ PASS | este informe §4, `fase1/` |
| Fases 2–9 | ⏳ NOT TESTED | pendientes |

Estados posibles: **PASS**, **FAIL**, **BLOCKED**, **NOT TESTED**.
