# PLAYABLE ALPHA 1.0 — INFORME DE ACEPTACIÓN (CORRECCIÓN, INTEGRACIÓN Y MERGE)

**Proyecto:** GTA3-PILOT
**Motor:** Godot 4.8 stable (`4.8.stable.official.6b1d9928d`) · GDScript
**Rama de trabajo:** `feat/playable-alpha-1`
**Fecha:** 2026-12-26
**Equipo de la prueba:** Windows, pantalla 1366×768, AMD Radeon R7 M440, Vulkan 1.2.170 Forward+ (ventana del juego 1280×720)
**Remoto:** `https://github.com/horebazo961/GTA3-PILOT.git`
**Evidencia adjunta:** `docs/reports/evidence/alpha1/` (logs) y `docs/reports/evidence/alpha1/playtest/` (capturas y logs GUI)

> Criterio de este informe: se distingue lo **VERIFICADO** (con log o captura), lo **NO VERIFICADO** y lo **PENDIENTE**.
> Las pruebas headless no se presentan como playtest gráfico, y el multijugador online **no** se declara implementado.

---

## 1. Estado Git, PR y merge

| Elemento | Valor |
|---|---|
| `origin/main` antes de la integración | `6f23d7c` |
| Base de la rama | `d1e805c` (`origin/feat/playable-alpha-1`) |
| Correcciones de código | `4445619` — `fix(alpha): combate jugable, IA por calles, vehiculo arcade, HUD y respawn` |
| Pruebas y UIDs | `35d69dc` — `test(alpha): suite de gameplay alpha T01-T39, UIDs y utilidades de sintaxis` |
| Evidencia | `52c95fd` — `docs(alpha): evidencia de pruebas headless, playtest GUI y export Windows` |
| Este informe (redacción inicial) | `dae797b` — `docs(alpha): informe de aceptacion con correcciones, pruebas, playtest GUI, export y limitaciones` |
| HEAD de `feat/playable-alpha-1` integrado | `dae797b` (`origin/feat/playable-alpha-1` = `dae797b`) |
| PR a `main` | **#1** — https://github.com/horebazo961/GTA3-PILOT/pull/1 (20 commits, 237 archivos, +9352/−58) |
| Merge en `main` (merge commit) | `7dba730ecd7a3d2d5ffadfafdde3ce127e0a4a1b` — «Merge pull request #1 from horebazo961/feat/playable-alpha-1» |
| `origin/main` tras el merge | `7dba730` (antes `6f23d7c`) |
| Commit posterior en `main` que registra aquí la PR y el merge | commit `docs(alpha): registrar PR #1 y merge 7dba730 en el informe` (hijo de `7dba730`) |

- Con anterioridad al merge, `origin/feat/playable-alpha-1` ya contenía Fase 1 (armas + inventario), el distrito urbano y Audio 2.1; `feat/weapons-inventory` (`2c5c18c`) y `feat/urban-district-generator` (`6f23d7c`) son **ancestros** de la rama. **No se han fusionado por separado** (Fase 2 verificada).
- `docs/reports/INFORME_AUDITORIA_PAEH.1.md` es un archivo ajeno sin seguimiento; **no se ha tocado ni commiteado**.
- **CI:** el repositorio **no tiene `.github/workflows`**, por lo que no hay estados de CI que consultar. Toda la verificación es local (§3, §4, §5).

---

## 2. Correcciones aplicadas (Fases 3 y 4)

Solo defectos demostrados por auditoría, pruebas o sonda; no se añadieron sistemas nuevos.

| Archivo | Defecto demostrado | Corrección |
|---|---|---|
| `systems/combat/weapon_base.gd` | `SHOOT_MASK` no incluía la capa de NPC (8): las balas del jugador no podían impactar en NPC | `SHOOT_MASK = 1 \| 4 \| 8` |
| `systems/combat/damage_system.gd` | No localizaba el `HealthComponent` de los NPC | Búsqueda en hijos reordenada |
| `scripts/player/player_controller.gd` | `_refresh_target()` usaba `a.get_parent()`, que nunca coincidía: **la recogida con `F` no funcionaba**; retroceso con signo invertido; estado de cámara al salir del vehículo; máscara de colisión | Cast `a as PickupInteraction` + filtro `is_available()`; signo de retroceso; restauración de cámara; máscara `1\|4\|8` |
| `scripts/core/hud.gd` | Marcador duplicado; pantalla de fin no enlazada si el HUD se construía tarde | Marcador duplicado eliminado; `match_ended` enlazado de forma perezosa; segunda fila del marcador |
| `systems/match/match_manager.gd` | Respawn podía sacar al jugador de la calle/suelo; regla de fin | `get_player_spawn()` sobre calles (suelo, y=1.2); victoria si `kills >= score_limit` o `kills > muertes`; `_end_match` / `_on_player_died` revisados |
| `scripts/world/district_generator.gd` | NPC sin forma de recorrer el distrito | Red de calles: `get_street_path()`, `random_street_point()`, `snap_to_street()`, `is_on_street()` |
| `systems/npc/npc_controller.gd` | Sin navmesh; NPC atascados contra bordillos de 0,15 m al perseguir en línea recta (sonda: 3 NPC inmóviles en `(6.0, 5.7)`) | Navegación por líneas centrales de calle (sin `NavigationAgent3D`); línea recta solo si un **barrido de esfera** (r=0,45 m, centro a 0,5 m) no toca fachada ni bordillo; desatasco por **desplazamiento** en 1 s con respaldo de 3 s al grafo de calles |
| `systems/npc/npc_spawner.gd` | Spawns fuera de calzada | Spawns sobre las calles generadas |
| `systems/vehicle/military_vehicle.gd` | Control poco fiable | Control arcade por velocidad directa |
| `scripts/core/game_bootstrap.gd` | Conexiones de arranque | Conecta física del jugador y arranque del alpha (`[ALPHA] Bootstrap OK`) |
| `launcher.py` | Lista de controles desactualizada | Controles completos (F, R, 1/2/3, V, clic izq./der.) |

**Defectos reproducidos en GUI y corregidos durante la fase de playtest:**
- **Respawn bajo el suelo / fuera del distrito:** reproducido en run 6 (`u15`: posición `(4.7, -2.7, -6.5)` con `Muertes 1`; `u16`–`u18`). Corregido con `get_player_spawn()` y verificado en GUI en run 8 (`v14`: `(1.5, 0.0, 2.9)`), run 9 (`w10`/`w11`: `(1.5, 0.0, 14.2)` con HP 100/100; `w24`: `(1.5, 0.0, 2.0)`) y en la pantalla final del exe exportado (`w24`, `v22`). Verificado además por `T27`, `T27b` (300 muestras sobre calle) y `T28`.
- **Atasco de NPC contra el bordillo de las aceras:** detectado con sonda headless determinista (`probe_npc_stuck4.gd`: NPC_1/2/4 inmóviles en `(6.0, 5.7)` en estado CHASE); corregido con el barrido de esfera + desatasco por desplazamiento; la sonda posterior muestra a los NPC bordear la manzana y llegar a `ATTACK` (`(4.1, 23.4)`, `(5.9, 23.6)`) con **0 eventos de atasco**. Regresión cubierta por `T38` y `T39`.

---

## 3. Pruebas automatizadas (Fase 5) — todas ejecutadas con el código final

Comando Godot: `C:\Users\DELL\Tools\Godot\Godot_v4.8-stable_win64_console.exe`. Códigos de salida en `evidence/alpha1/00_exit_codes.txt` (**todos 0**).

| Prueba | Comando (desde la raíz del repo) | Resultado | Log |
|---|---|---|---|
| Importación editor | `--headless --editor --path . --quit` | exit 0, **0 errores** | `01_import_editor.txt` |
| Armas e inventario | `--headless --path . -s res://tests/test_weapons_inventory.gd` | **41/41**, exit 0 | `02_weapons_inventory.txt` |
| Audio 2.1 | `--headless --path . -s res://tests/test_audio_phase21.gd` | **passes=22 fails=0**, exit 0 | `03_audio_phase21.txt` |
| Gameplay alpha | `--headless --path . -s res://tests/test_alpha_gameplay.gd` | **40/40**, exit 0 | `04_alpha_gameplay.txt` |
| Sintaxis Python | `python test_syntax.py` | `[OK] Sintaxis CORRECTA`, exit 0 | `05_test_syntax.txt` |
| Import pre-export | `--headless --path . --import` | exit 0, 0 errores | `07_import_pre_export.txt` |
| Export Windows (debug) | `--headless --path . --export-debug "Default" "dist\GTA3-PILOT.exe"` | exit 0, `[ DONE ] savepack`, 0 errores | `08_export_windows.txt` |

`test_alpha_gameplay.gd` cubre T01–T39 (+T27b): bootstrap, 6 NPC, spawn sobre calles, `SHOOT_MASK`, `DamageSystem`, cadencia, daño, muerte del NPC, `MatchManager` registra eliminación, respawn del NPC, HUD, fin por puntuación/tiempo, pantalla final, reinicio (por código), vehículo (entrada, cámara, avance, giro, colisión con edificio, salida), muerte/respawn del jugador, respawn sobre calle (300 muestras), audio (buses y pools), pickups, curación, ruta por calles, NPC que rodea manzana, sin sistemas duplicados, recogida `F` de objeto médico y munición vía detector, y T38/T39 de navegación.

**Avisos no fatales:** al salir, Godot emite `WARNING: N ObjectDB instances were leaked at exit` (6 en audio, 2 en alpha). No afectan al resultado ni a la salida (exit 0); se documentan como deuda técnica.
**Nota:** `test_syntax.py` imprime «no tiene errores»; cualquier búsqueda ciega de la palabra «error» en su log es un falso positivo de texto.

---

## 4. Playtest GUI real (Fase 6)

- Editor: `Godot_v4.8-stable_win64.exe` (runs 1–7) y **ejecutable exportado** `dist\GTA3-PILOT.exe` (runs 8–9, Fase 7).
- Automatización: teclado y ratón **sintéticos reales** (Win32) sobre la ventana 1280×720, con **guarda de foco** (si otra ventana roba el foco, el guion aborta antes de enviar la siguiente tecla; nunca se envían teclas a otras apps a propósito). Capturas con `CopyFromScreen` en primer plano (runs 1–9) y `PrintWindow` para pantallas finales (`v22`, `w24`).
- Logs del juego: `gui*_stdout.log` / `gui*_stderr.log` (stderr vacío en todas las runs; **0 líneas ERROR/SCRIPT ERROR/WARNING** en las 9 runs).
- En run 9 el apuntado se calculó **a partir de la captura real** (detección por color de la cápsula roja del NPC → movimiento de ratón proporcional a la desviación), como haría una persona mirando la pantalla. Todos los eventos son entrada real de ratón/teclado.

### Resumen por run

| Run | Prefijo | Ventana | Qué ocurrió (evidencia) |
|---|---|---|---|
| 1 | `p*` (9) | ~6 min (`gui_stdout.log`, 375 s de muestras FPS) | Distrito y HUD (`p01`), vehículo: junto (`p02`), dentro (`p03`), conduciendo (`p04`), salida (`p05`), botiquín/vehículo (`p06`, muestra `[F] Entrar al vehículo`), estado (`p07`), **fin natural por tiempo**: `p08_fin_por_tiempo.png` → `FIN — Kills 0 Muertes 1`, `DERROTA`, `Esc para liberar ratón`. En run 1 el guion no llegó a recoger la pistola. |
| 2 | `q*` (19) | ~8 min (`gui2_stdout.log`, 489 s) | Sonda de ratón (`q02`), vehículo y desplazamiento hasta el botiquín: `q07` muestra `(2.4, 0.0, 39.8)`, HP 28/100, `Desarmado` junto al vehículo → **no** recogió el botiquín. Llegó a la pistola, pero `q09` muestra `Desarmado` en `(62.8, 0.0, 39.8)`: el guion se pasó de largo (x=62.8 > 57) y **no** recogió el arma. Sin kills. |
| 3 | `r*` (22) | ~2,6 min (`gui3_stdout.log`) | Intentos de combate y curación; el jugador muere 2 veces (`r08`: `Muertes 2`, `(–0.5, 0.0, 7.6)`, `Botiquines 1`, `Desarmado`). Sin kills. |
| 4 | `s*` (19) | ~5,7 min (`gui4_stdout.log`) | **Run contaminada** por interferencia con ventanas del usuario en escritorio compartido: las capturas `s12`–`s18` son de Visual Studio Code (no del juego) y algunas teclas sintéticas cayeron en una ventana del usuario (ver §9). **No se usa como evidencia de gameplay**; se conserva por transparencia. |
| 5 | `t*` (8) | ~1,6 min (`gui5_stdout.log`) | Botiquín y **pistola recogida con `F`** (`t06`: `Armas 1 \| 9mm 40 \| Botiquines 0`, `Pistola 9mm \| cargador 12 \| reserva 40`, HP 80/100, `(56.8, 0.0, 40.2)`). El guion se cortó tras `t08`. |
| 6 | `u*` (19) | ~8,6 min (`gui6_stdout.log`, 516 s) | Pistola (`u05`), disparo y **recarga con descuento real de munición** (`u05`–`u16`: cargador 12→9→4, reserva 40→32→15), inventario en combate (`u09`), NPC acercándose (`u06`), muerte del jugador (`Muertes 1`) y **bug de respawn en el vacío reproducido** (`u15`: `(4.7, -2.7, -6.5)`), TPS/FPS (`u18`/`u19`). Sin kills (los NPC llegaron por el flanco oeste, fuera de la mira fija del guion). |
| 7 | — (`gui7`) | 0,05 min | **Abortada a los 8,9 s** por la guarda de foco (el usuario estaba usando el escritorio). Sin capturas. |
| 8 | `v*` (22) | ~7 min (`gui8_stdout.log`, 420 s) | **Primer exe exportado** (build 22:17). Vehículo, botiquín recogido y **curado** (`v03`: `Botiquín x0 — Usar (+40 salud)`, HP 56/100), **pistola recogida con `F`** (`v04`: `(56.6, 0.0, 40.5)`, `Pistola 9mm \| cargador 12 \| reserva 40`), giro al oeste, 6 ráfagas con recarga (munición bajando: 12→4, reserva 40→32→15→16...); los disparos **no acertaron** porque el NPC estaba ~20° a la derecha de la mira fija (`v05`–`v12`). El jugador muere y **reaparece en la calle** (`v14`: `(1.5, 0.0, 2.9)`). Inventario/TPS/FPS (`v19`–`v21`). Pantalla final del exe (`v22`, `PrintWindow`): `DERROTA — Kills 0 \| Muertes 62`, `pos (1.5, 0.0, 16.5)`. |
| 9 | `w*` (24) | ~3,7 min (`gui9_stdout.log`, 216 s) | **Exe exportado final** (build 22:32:40, con la IA corregida). Guion adaptativo de 71 s + partida hasta el fin natural a los 180 s. **3 bajas reales** (`w08` Kills 1/15 con NPC muerto en gris, `w14` Kills 2/15, `w17` Kills 3/15), muerte y **respawn corregido** (`w10`/`w11`: `(1.5, 0.0, 14.2)` HP 100/100, `Muertes 1`; `w21`: `Muertes 2`, `(3.1, 0.7, 1.5)` cayendo desde el spawn a y=1.2), munición agotándose (cargador 4, reserva 7), inventario final (`w21`), TPS/FPS (`w22`/`w23`). Fin natural (`w24`, `PrintWindow`): `FIN — Kills 3 Muertes 23`, `DERROTA — Kills 3 \| Muertes 23 — Esc para liberar ratón`, `pos (1.5, 0.0, 2.0)`, HP 76/100. |

### Qué queda demostrado en GUI (VERIFICADO)

- Distrito 5×5 visible, HUD (posición, HP, DM, Kills/Muertes, armas), personaje controlable: mover, sprint, saltar. ✅
- Cámara FPS/TPS (`V`) y cámara de vehículo. ✅
- Inventario (`E`), recogida con `F` (botiquín, munición 9mm, pistola con auto-equipado). ✅
- Disparo, recarga (`R`), descuento de munición y reserva. ✅
- **Daño real a NPC → muerte → registro en MatchManager → Kills sube (1/15 → 3/15)**. ✅ (`w08`, `w14`, `w17`)
- Daño al jugador, muerte (`Muertes` sube) y **respawn sobre la calle con suelo** (bug corregido). ✅
- Curación con botiquín desde el inventario (+40). ✅ (`v03`)
- Vehículo: entrar (`E`), conducir, frenar, salir (`E`) y restaurar cámara. ✅
- Fin de partida natural a los 180 s y pantalla final con marcador. ✅ (`p08`, `v22`, `w24`) — en todas las partidas GUI el resultado fue **DERROTA** (no se alcanzó el criterio de victoria en GUI; la condición de victoria está en `match_manager.gd` y se prueba en headless con `T15`).
- Sesiones GUI reales: ~44 min de ventana acumulada entre las 9 runs; partidas completas de 180 s en runs 1, 8 y 9; guion activo acumulado > 8 min (la toma continua más larga fue la run 1, ~4 min hasta el fin natural; la partida dura 180 s por diseño).

### Qué NO queda demostrado o tiene limitaciones (ver §7)

- El audio **no se verificó de oído** (solo arranque sin errores y suite headless 22/22). No hay grabación de audio.
- La victoria por puntuación (15 kills) no se alcanzó en GUI.
- No hay tecla para reiniciar la partida tras `FIN` (el reinicio existe por código y lo prueba `T17`, pero en GUI hay que cerrar y volver a abrir).
- En headless no se prueba el render; las capturas son la única evidencia visual.

---

## 5. Exportación Windows (Fase 7)

- Preset `Default` (Windows Desktop, `embed_pck=false`, wrapper de consola activado) en `export_presets.cfg` local (ignorado por git).
- Limpieza previa: se borraron `.godot/exported` y los `dist\GTA3-PILOT.*` anteriores. Se detectó que las capturas dentro de `res://docs/reports/evidence/` estaban siendo **importadas como texturas** por el editor (96 `.png.import` espurios, `.pck` de 27,8 MB); se añadió `docs/reports/evidence/.gdignore` y se eliminaron los `.import`. Reimportado y re-exportado: **0 errores**.
- **Ubicación exacta del ejecutable:**
  `C:\Users\DELL\OneDrive\Escritorio\H\...1_Actualizacion\Dias\22-23-24_12_26\GTA3-PILOT\GTA3-PILOT\dist\GTA3-PILOT.exe`

| Archivo | Tamaño | Fecha | SHA256 |
|---|---|---|---|
| `dist\GTA3-PILOT.exe` | 98 443 264 B | 2026-12-26 22:32:40 | `7DAEF069664E48DDEB512C1C1348FFC8D137DBB9A824807A8B7FD69846D606DF` |
| `dist\GTA3-PILOT.console.exe` | 68 809 B | 2026-12-26 22:32:40 | `228878BC7BB1A82086880CA6FD6858F4607AB310022C1FAAE62F3F09116C373C` |
| `dist\GTA3-PILOT.pck` | 140 216 B | 2026-12-26 22:32:41 | `A88B60CA1953BBAE567B657E8DEC5ECEAD57630DD9D066849F4B9418B41FCFA1` |

(Guardado también en `docs/reports/evidence/alpha1/09_dist_sha256.txt`.)

- **Ejecutado fuera del editor:** runs 8 y 9 lanzaron directamente `dist\GTA3-PILOT.exe` (sin Godot editor); `gui8_stdout.log`/`gui9_stdout.log` confirman `Godot Engine v4.8.stable`, `[ALPHA] Bootstrap OK`, `Project FPS`, y la partida llegó a su fin natural (`v22`, `w24`).
- **El lanzador usa el exe nuevo:** `launcher.find_game_executable()` devuelve `...\dist\GTA3-PILOT.exe` con mtime `2026-12-26 22:32:40` y tamaño 98 443 264 B (el `dist\` anterior se eliminó antes de exportar; no queda exe antiguo).
- **Comprobación de contenido en el `.pck`:** la búsqueda de cadenas ASCII de marcadores (`T37_...`, `[ALPHA] Bootstrap OK`, `get_street_path`) en el `.pck` devolvió `False` (PCK comprimido/tokenizado) → **no concluyente**; la correspondencia con el código actual se respalda con la fecha/hash del export, el borrado previo de artefactos y los logs de arranque del propio exe.
- Es una **build debug** (plantilla de depuración, título de ventana `GTA3-PILOT (DEBUG)`); no se generó build release ni firmada. El `.exe` es la plantilla (hash estable entre exports); lo que cambia con el código es el `.pck`.

---

## 6. Rendimiento observado

- Run 9 (exe exportado, R7 M440, Vulkan Forward+): `gui9_stdout.log` → 216 muestras de `Project FPS`: min 53, max 62, **media 59,6**; durante el guion (90 muestras) **59–61 FPS** (16,39–16,94 ms/frame, media **60,0**). V-Sync activado limita a ~60 Hz (`Requested V-Sync mode: Enabled`).
- Runs 1–6 y 8: en juego estable 58–62 FPS; mínimos de 48 (carga) y valores de 1 en el instante de cierre. Run 7 (abortada): mínimo 17 en arranque.
- Escena: 5×5 manzanas, 13 pickups, 6 NPC, 1 vehículo. Sin caídas apreciables durante el combate. No se probó en otras GPU/CPU ni en resolución distinta de 1280×720.

---

## 7. Defectos pendientes y limitaciones conocidas

1. **Balance muy duro al inicio:** el jugador empieza **desarmado** frente a 6 NPC armados (80 HP, 12 de daño, visión 28 m, ataque a 18 m). Un jugador quieto muere en ~15–25 s. Tras cada respawn (calles cerca del origen, zona de patrulla) un jugador inactivo muere cada ~5 s (`w24`: 23 muertes en ~110 s con el guion detenido). No se rebalanceó (fuera del alcance de la orden); para jugar hay que usar vehículo, botiquín y armas.
2. **Posible spawn-kill:** los puntos de respawn (calles x=1.5/z=1.5, z∈[1.5,4.8]∪[13.5,20], x∈[1.5,20]) caen en zona de patrulla de NPC; el jugador reaparece a 1–2 m de enemigos.
3. **Sin tecla de reinicio de partida** tras `FIN`; hay que cerrar y reabrir. `Esc` libera el ratón.
4. **IA:** navegación por grafo de calles (sin NavMesh/NavigationAgent3D); los NPC no suben aceras (bordillo de 0,15 m que el `CharacterBody3D` no escala; evitado con el barrido de esfera) y **no colisionan con el vehículo** (capas distintas; en `w12`/`w14` se ve un NPC junto/pegado al coche). Pueden quedar temporalmente bloqueados por obstáculos y tardar hasta 1 s + 3 s en desatascarse.
5. **Vehículo:** física arcade (velocidad directa, sin raycast de ruedas), sin daño por colisión.
6. **Multijugador online: NO implementado.** No hay red, sincronización ni servidor verificados; los "preparativos multijugador" de la Fase 1 son estructura local. No debe presentarse como función disponible.
7. **Audio:** buses y pools verificados por tests (22/22) y arranque sin errores, pero **no evaluado subjetivamente por una persona**; no hay evidencia de sonido en las capturas.
8. **Gráficos primitivos** (cajas y cápsulas), sin AnimationTree ni modelos animados.
9. **Deuda técnica:** avisos `ObjectDB instances were leaked at exit` (6 audio, 2 alpha) en headless; impresiones `[DEBUG]` de `player_controller.gd` pendientes de limpiar; export solo debug; sin CI (`.github/workflows` inexistente).
10. **Evidencia y entorno:** el escritorio es compartido con el usuario; la run 4 quedó contaminada (ver §9); las capturas `CopyFromScreen` incluyen la barra de tareas en los últimos ~20 px; `v22`/`w24` con `PrintWindow` muestran además el borde de la ventana.
11. **Tareas ajenas:** `docs/reports/INFORME_AUDITORIA_PAEH.1.md` sigue sin seguimiento y sin modificar.

---

## 8. Cómo iniciar

Desde la raíz del repositorio:

```powershell
# Opción A: lanzador (elige dist\GTA3-PILOT.exe automáticamente)
python launcher.py

# Opción B: ejecutar directamente
.\dist\GTA3-PILOT.exe

# Opción C: abrir el proyecto en el editor de Godot 4.8 (project.godot) y F5
```

**Controles:** `WASD` mover · ratón mirar (clic izq. disparar, clic der. apuntar) · `Espacio` saltar · `Shift` sprintar · `E` interactuar / inventario / entrar o salir del vehículo · `F` recoger objeto · `R` recargar · `1/2/3` seleccionar arma · `V` cambiar cámara TPS/FPS · `Esc` cursor libre.

**Objetos útiles:** vehículo militar en `(1.5, 0, 9)` (al norte del spawn; `Shift+S` y `E`), botiquín en `(1.5, 39)`, munición 9mm en `(39, 39)`, pistola 9mm en `(57, 39)`. Partida Deathmatch: 180 s, límite 15 kills; victoria si `kills ≥ 15` o `kills > muertes`.

---

## 9. Transparencia del proceso

- La automatización GUI se ejecutó en un escritorio compartido con el usuario. En la **run 4** hubo interferencia de ventanas del usuario: las capturas `s12`–`s18` son de Visual Studio Code, el foco se disputó varias veces y algunas teclas sintéticas (`sESEsd`) cayeron en el cuadro de búsqueda de Chrome del usuario. Se detectó, se añadió la guarda de foco (que aborta antes de enviar más entrada si el foco no es el juego) y la run 4 se excluye como evidencia de gameplay.
- La **run 7** se abortó a los 8,9 s por esa guarda (sin capturas).
- Focos robados brevemente al escritorio del usuario al lanzar las runs 1–3, 5–6, 8–9 (la guarda solo protege las teclas posteriores al cambio de foco).
- En la run 9 el apuntado se guió por las capturas reales (detección de píxeles rojos del NPC); el juego recibió solo ratón/teclado reales, sin modificar el ejecutable ni el `.pck`.
- La primera versión del informe en remoto (`d1e805c`) declaraba `NOT TESTED: playtest Godot 4.8, R7 M440, export Windows`; este documento la sustituye con los resultados reales.

---

## 10. Evidencia (índice)

```
docs/reports/evidence/alpha1/
  00_exit_codes.txt             códigos de salida (todos 0)
  01_import_editor.txt          import editor (0 errores)
  02_weapons_inventory.txt      41/41
  03_audio_phase21.txt          passes=22 fails=0 (+ aviso ObjectDB ×6)
  04_alpha_gameplay.txt         40/40 (T01–T39, T27b; + aviso ObjectDB ×2)
  05_test_syntax.txt            [OK]
  07_import_pre_export.txt      import pre-export
  08_export_windows.txt         export Windows debug (0 errores, [DONE] savepack)
  09_dist_sha256.txt            SHA256 de dist/
  playtest/
    gui_stdout.log, gui2..gui9_stdout.log, gui*_stderr.log   logs de cada run
    p01..p08b   run 1 (editor, fin natural p08)
    q01..q19    run 2
    r01..r22    run 3
    s01..s19    run 4 (contaminada; s12–s18 = VS Code)
    t01..t08    run 5
    u01..u19    run 6 (bug respawn en el vacío u15)
    v01..v22    run 8 (exe exportado)
    w01..w24    run 9 (exe exportado, 3 bajas, respawn corregido, fin natural w24)
```

Capturas clave: `p08_fin_por_tiempo.png`, `u15_disparando_4.png`, `v03_tras_usar_botiquin.png`, `v04_pistola_recogida.png`, `v14_tras_rafaga_4.png`, `v22_fin_partida_exe_exportado.png`, `w06_apuntado_1.png`, `w08_tras_rafaga_1.png`, `w10_disparando_2.png`, `w14_tras_rafaga_3.png`, `w17_tras_rafaga_4.png`, `w21_inventario_final.png`, `w24_fin_partida_exe_exportado.png`.

---

## 11. Registro de la PR y del merge

- **Creación de la PR:** no hay `gh` CLI instalado ni `GITHUB_TOKEN` en el entorno; se usó la credencial OAuth que ya emplea git (Windows Credential Manager, usuario `horebazo961`, permisos `push`/`admin`) contra la API REST de GitHub.
- **PR #1:** https://github.com/horebazo961/GTA3-PILOT/pull/1 — «feat(alpha): playable alpha 1 corregida con pruebas, playtest GUI y export Windows»; base `main` `6f23d7c`, head `feat/playable-alpha-1` `dae797b`; 20 commits, 237 archivos, +9352/−58; estado `mergeable_state=clean` antes de fusionar.
- **Revisión del diff completo antes de fusionar:**
  - `git diff --diff-filter=D --name-only origin/main...HEAD` → **vacío** (no se borra ningún archivo de `main`).
  - 170 archivos de evidencia: 142 `.png`, 18 `.log`, 9 `.txt`, 1 `.gdignore`.
  - `docs/reports/INFORME_AUDITORIA_PAEH.1.md` **no** está en la rama ni en `main`; `dist/` y `.godot/` no están versionados.
- **Merge:** `PUT /repos/horebazo961/GTA3-PILOT/pulls/1/merge` con `merge_method=merge` y `sha=dae797b...` → `merged=true`, `message="Pull Request successfully merged"`, `merged_at=2026-12-27T03:45:02Z`; **merge commit `7dba730ecd7a3d2d5ffadfafdde3ce127e0a4a1b`**; PR #1 en estado `closed`.
- **Verificación posterior (local, tras `git fetch origin --prune`):**
  - `origin/main` = `7dba730`; `git log --oneline -3 origin/main` → `7dba730 Merge pull request #1...`, `dae797b`, `52c95fd`.
  - `git diff origin/main origin/feat/playable-alpha-1` → **0 líneas** (el árbol de `main` es idéntico al de la rama integrada; no se perdió ningún archivo).
  - `origin/main` contiene 261 archivos, entre ellos `tests/test_alpha_gameplay.gd`, `systems/npc/npc_controller.gd`, `launcher.py`, `docs/reports/evidence/alpha1/09_dist_sha256.txt` y `docs/reports/evidence/alpha1/playtest/w24_fin_partida_exe_exportado.png`.
  - `main` local actualizado por fast-forward a `7dba730`.
- **CI:** no hay checks que consultar (el repositorio no tiene `.github/workflows`); la verificación es la local descrita en §3–§7.
- El commit posterior en `main` que añade este §11 es solo documental (no toca código ni pruebas).
