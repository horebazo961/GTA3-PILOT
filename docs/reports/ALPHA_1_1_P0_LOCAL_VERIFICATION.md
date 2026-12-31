# Alpha 1.1 — Verificación local del parche P0 (protección de respawn)

- **Fecha:** 2026-12-26 (hora local).
- **Repositorio:** `C:\Users\DELL\OneDrive\Escritorio\H\...1_Actualizacion\Dias\22-23-24_12_26\GTA3-PILOT\GTA3-PILOT`.
- **Rama:** `feat/playable-alpha-1.1`, creada desde `origin/main` = `c1d157c27664da1ec3d3b40c49873a812f40d490`. Se le quitó el upstream (`git branch --unset-upstream`) para que un `git push` accidental no apunte a `origin/main`.
- **Parche de entrada:** `C:\Users\DELL\OneDrive\Escritorio\H\...1_Actualizacion\Dias\26_12_26\GTA3-PILOT-alpha1.1-p0.patch` (9.765 bytes, LF, 230 líneas, sin BOM).
- **Estado:** corrección aplicada y validada en local (headless + GUI real). Ejecutable Windows re-exportado con el P0 (2026-12-26 23:48) y verificado en ejecución real (§10). **No se ha hecho push ni merge** (según instrucción). Los commits son locales en `feat/playable-alpha-1.1`.

## 1. Resumen ejecutivo

| Comprobación | Resultado |
|---|---|
| `git apply --check` del parche original | ❌ **FALLA** (exit 128, parche sintácticamente mal formado). No se forzó su aplicación. |
| Corrección equivalente basada en el código real | ✅ Aplicada: 5 archivos de código, 1 test nuevo y 2 suites existentes ajustadas. |
| Importación headless Godot 4.8 (`--headless --import`) | ✅ exit 0, 0 `ERROR` (log: `evidence/alpha1_1/import_headless.log`). |
| `tests/test_weapons_inventory.gd` | ✅ exit 0, **41/41**. |
| `tests/test_audio_phase21.gd` | ✅ exit 0, **22 PASS / 0 FAIL**. |
| `tests/test_alpha_gameplay.gd` | ✅ exit 0, **40/40**. |
| `tests/test_spawn_protection.gd` (nuevo, 16 comprobaciones) | ✅ exit 0, **16/16**, stderr vacío. |
| `test_syntax.py` (en la raíz del repo) | ✅ exit 0, `[OK] Sintaxis CORRECTA` (`launcher.py`). |
| Validación gráfica real (Godot 4.8 GUI, ventana `GTA3-PILOT (DEBUG)`) | ✅ Indicador visible y cuenta atrás; spawn sobre calle; HP 100/100 sin daño durante las 4 ventanas de protección observadas; combate reanudado justo al expirar; nueva protección tras cada muerte. |
| Export a Windows con el P0 | ✅ **Realizado** (2026-12-26 23:48, `--export-debug "Default"`): exit 0, 0 `ERROR`, 43,7 s. `dist\GTA3-PILOT.exe` (98.443.264 bytes, SHA-256 `7DAEF069…6DF`) + `.pck` (149.340 bytes) + `.console.exe`. Verificado en ejecución real (§10). |
| Verificación del ejecutable exportado | ✅ Ventana real `GTA3-PILOT (DEBUG)`; indicador `PROTECCION DE RESPAWN` con cuenta atrás, expiración, daño tras expirar y protección nueva tras morir y reaparecer en la calle (`pos (6.1, 0.0, 1.5)`, `Muertes 1`, `6.3 s`). 2 tandas, 40 capturas, stderr 0 bytes. |
| Push / merge | ⏳ No realizados (por instrucción). |

Los logs completos y las 57 capturas de la validación gráfica en editor están en `docs/reports/evidence/alpha1_1/`; la exportación y las capturas del exe están en la misma carpeta (§10 y §9).

## 2. Punto de partida (protección de cambios)

- `git status --short` inicial: solo `?? docs/reports/INFORME_AUDITORIA_PAEH.1.md` (archivo ajeno sin seguimiento; **no se tocó, no se añadió a git y sigue sin seguimiento**). No había cambios locales que conservar.
- `git fetch origin --prune`: sin novedades.
- `origin/main` = `c1d157c27664da1ec3d3b40c49873a812f40d490` — `docs(alpha): registrar PR #1 y merge 7dba730 en el informe de aceptacion`. Es el commit inmediatamente posterior al merge del PR #1 (Alpha 1.0, `7dba730`); su único cambio respecto al merge es la actualización del informe de aceptación. Se considera, por tanto, la versión Alpha 1.0 publicada.
- `feat/playable-alpha-1.1` no existía; se creó con `git switch -c feat/playable-alpha-1.1 origin/main` (el archivo ajeno permaneció intacto).

## 3. Aplicación del parche

### 3.1 `git apply --check` — resultado

```
$ git apply --check --verbose GTA3-PILOT-alpha1.1-p0.patch
error: patch fragment without header at C:/Users/DELL/OneDrive/Escritorio/H/...1_Actualizacion/Dias/26_12_26/GTA3-PILOT-alpha1.1-p0.patch:17: @@ -27,6 +29,7 @@ var _ads: bool = false
exit = 128
```

No se forzó: no se usó `--recount`, `--fuzz`, `patch -l` ni aplicación manual ciega.

### 3.2 Diagnóstico: el fallo es de formato, no de contexto

El parche es UTF-8 válido, con LF y sin BOM, pero **todos los hunks tienen recuentos de líneas que no cuadran con su propio cuerpo** y varias líneas de contexto en blanco van sin el prefijo de espacio obligatorio (una línea vacía dentro de un hunk no es una línea de contexto válida). Además, los números de línea son de una versión distinta del código. Recuento real del cuerpo frente a la cabecera (contando las líneas en blanco como contexto):

| Archivo | Hunks | Cabecera del parche vs. cuerpo real (`-viejo,+nuevo` lineas) | Observaciones |
|---|---|---|---|
| `scripts/player/player_controller.gd` | 5 | h1 `-6/+8` vs `-9/+11`; h2 `-6/+7` vs `-5/+6`; h3 `-6/+9` vs `-5/+8`; h4 `-6/+15` vs `-6/+16`; h5 `-6/+7` vs `-5/+6` | 3 líneas en blanco sin prefijo. h1 empieza en la línea 17, pero su primer contexto (`const TPS_HEIGHT`) es la línea 16 real y `TPS_DISTANCE` la 15; h3 apunta a la 78 y el bloque real está en la 109. |
| `systems/combat/damage_system.gd` | 1 | `-5/+11` vs `-4/+10` | — |
| `systems/npc/npc_controller.gd` | 2 | h1 `-6/+13` vs `-5/+12`; h2 `-6/+9` vs `-5/+8` | h1 dice línea 65 y el punto real es la 104; h2 dice 286 y el real es 302. |
| `systems/match/match_manager.gd` | 1 | `-18/+42` vs `-17/+32` | 1 línea en blanco sin prefijo; el hunk dice línea 75 y el real es 92. |
| `scripts/core/hud.gd` | 3 | h1 `-6/+7` vs `-4/+5`; h2 `-6/+12` vs `-4/+9`; h3 `-6/+18` vs `-5/+17` | 1 línea en blanco sin prefijo. |
| `tests/test_spawn_protection.gd` | 1 | `-0/+67` vs `-0/+39` | La cabecera declara 67 líneas y el cuerpo trae 39 (el archivo termina en `quit(...)`, por lo que el contenido está completo pero mal contado). |

**Conclusión:** el parche no es aplicable por `git apply` tal cual, aunque su **intención** coincide con el código real. Se preparó la corrección sobre el código real (apartado 4).

### 3.3 Contraste de la intención con el código real

Se leyó el código de `origin/main` antes de editar. Hallazgos:

1. **Contexto:** todos los bloques que el parche quería tocar existen en el código real (`player_controller.gd`: constantes, `_physics_process`, `_on_death`, `_respawn`; `damage_system.gd`: `apply_damage`; `npc_controller.gd`: `_physics_process` y `_can_see_player`; `match_manager.gd`: `get_player_spawn`; `hud.gd`: `_process` con la variable local `player` ya definida y `_build_combat_ui`). `NpcController.State.DEAD` existe y el grupo `"vehicle"` es el que usa el jugador para el vehículo.
2. **Desfase temporal dentro del vehículo (defecto del parche):** el parche insertaba el descuento del temporizador **después** de `if _in_vehicle: return`, de modo que la protección se congelaba mientras el jugador conducía. La corrección lo descuenta al principio de `_physics_process`, antes del retorno del vehículo.
3. **Test del parche insuficiente y frágil:**
   - Solo traía 6 comprobaciones. No comprobaba que el NPC *no dispara* (solo `_can_see_player()`), probaba la expiración escribiendo `_spawn_protection_left = 0.0` a mano (no el paso del tiempo) y no cubría la selección de respawn.
   - Llamaba a `npc.setup(player)` sin recolocar el NPC: según dónde nazca (aleatorio), podía estar a más de `SIGHT_RANGE` (28 m) y `_can_see_player()` devolver `false` por distancia, no por la protección (falso PASS).
   - No probaba el ciclo muerte real → respawn.
   - Por eso se reconstruyó `tests/test_spawn_protection.gd` con 16 comprobaciones deterministas (apartado 5).
4. **Regresiones en suites existentes (consecuencia esperada de la protección inicial):**
   - `tests/test_weapons_inventory.gd` T09a/T10d aplican daño directo al jugador. Antes de T09a transcurren ~6,5–7 s de frames de física (T08d/T08f esperan ~390 frames), justo en el borde de los 7 s de protección inicial → resultado dependiente del tiempo.
   - `tests/test_alpha_gameplay.gd` T26 aplica 999 de daño nada más empezar (~4 s desde el arranque) → bloqueado por la protección inicial; y tras el respawn de T26/T28 se volvía a conceder protección, con lo que T32 (daño + botiquín) y T34 (el NPC debe perseguir al jugador) fallarían o quedarían indefinidos.
   - Se corrigieron ambas suites expirando explícitamente la protección (`grant_spawn_protection(0.0)`) **solo** antes de las pruebas que miden daño directo o persecución.
5. **`get_player_spawn()`:** se revisó el `+ 4.0` del vehículo (`minf(clearance, distance_to(vehicle) + 4.0)`). Al estar dentro de un `minf` actúa como **tope** de holgura (cuanto más cerca del coche, menor holgura), no como bonus: penaliza la proximidad al vehículo. Queda verificado por la prueba `respawn_avoids_vehicle`.
6. **Señal sin uso:** `spawn_protection_changed` se emite pero el HUD consulta `get_spawn_protection_remaining()` cada frame (igual que en el parche). Es inocuo; se mantiene por si se conecta en el futuro.

## 4. Corrección aplicada (basada en el código real)

Diff completo guardado en `docs/reports/evidence/alpha1_1/cambios_alpha1_1_p0.patch` (UTF-8/LF, 23 KB) y verificado con `git apply --reverse --check` (exit 0).

| Archivo | Cambio | Δ |
|---|---|---|
| `scripts/player/player_controller.gd` | `SPAWN_PROTECTION_SECONDS := 7.0`; señal `spawn_protection_changed(remaining)`; `_spawn_protection_left = 7.0`; descuento por `delta` al **inicio** de `_physics_process` (también dentro del vehículo); `is_spawn_protected()`, `get_spawn_protection_remaining()`, `grant_spawn_protection(seconds = 7.0)`; `_respawn()` llama a `grant_spawn_protection()` tras `health.reset_to_full()`. | +20 |
| `systems/combat/damage_system.gd` | Puerta única en `apply_damage()`: tras resolver `HealthComponent`, mira `health.get_parent()`; si tiene `is_spawn_protected()` y devuelve `true`, retorna `false` sin dañar. | +6 |
| `systems/npc/npc_controller.gd` | En `_physics_process`, si el jugador está protegido, los estados `CHASE`/`ATTACK`/`RELOAD` pasan a `PATROL` con `_pick_patrol()` (no se conserva una orden de ataque previa); `_can_see_player()` devuelve `false` mientras dura la protección. | +10 |
| `systems/match/match_manager.gd` | `get_player_spawn()` muestrea 32 candidatos en las mismas calles validadas (horizontal `z=1.5, x∈[1.5,20]`; vertical `x=1.5, z∈[1.5,4.8]∪[13.5,20]`) y elige el de **mayor holgura**: mínimo entre la distancia al NPC vivo más cercano (se ignoran los `State.DEAD`) y `distancia_al_vehículo + 4.0`. | +28/−13 |
| `scripts/core/hud.gd` | Nueva etiqueta `_protection_label` (centrada arriba, `y` 76–102, 16 px, cian `Color(0.35, 0.9, 1.0)`, oculta por defecto). En `_process`, si `remaining > 0` muestra `PROTECCION DE RESPAWN  %.1f s`; al llegar a 0 se oculta. | +18 |
| `tests/test_spawn_protection.gd` (+ `.uid`) | Test nuevo reconstruido y ampliado: 16 comprobaciones (ver §5). Genera `scene.free()` antes de salir para no dejar nodos colgando. `.uid` creado por la importación de Godot 4.8. | +265 |
| `tests/test_alpha_gameplay.gd` | `player.grant_spawn_protection(0.0)` antes de T26 (muerte por daño directo) y tras T28 (antes de T32/T34). | +7 |
| `tests/test_weapons_inventory.gd` | `if player.has_method("grant_spawn_protection"): player.grant_spawn_protection(0.0)` antes de T09a/T10d. | +5 |

**Desviaciones conscientes respecto al parche de ChatGPT:** (a) temporizador activo también en vehículo; (b) test reconstruido y ampliado; (c) caducidad explícita de la protección en las dos suites existentes; (d) comentarios en español y líneas/contexto corregidos. La lógica de protección, puerta de daño, comportamiento NPC, selección de respawn y HUD es fiel a la intención del parche.

## 5. Verificación headless (Godot 4.8)

Comandos (desde la raíz del repo; binaria `Godot_v4.8-stable_win64_console.exe`):

```
godot --headless --path . --import
godot --headless --path . -s res://tests/test_weapons_inventory.gd
godot --headless --path . -s res://tests/test_audio_phase21.gd
godot --headless --path . -s res://tests/test_alpha_gameplay.gd
godot --headless --path . -s res://tests/test_spawn_protection.gd
python test_syntax.py
```

| Prueba | Exit | Resultado | stderr | Log |
|---|---|---|---|---|
| Importación headless | 0 | 0 `ERROR`, 2 `[ DONE ]` (first_scan + update_scripts_classes) | 0 bytes | `evidence/alpha1_1/import_headless.log` |
| `test_weapons_inventory.gd` | 0 | 41/41 (`TODAS LAS PRUEBAS OK`) | 0 bytes | `evidence/alpha1_1/test_weapons_inventory.log` |
| `test_audio_phase21.gd` | 0 | 22 PASS / 0 FAIL | `WARNING: 6 ObjectDB instances were leaked at exit` (preexistente) | `evidence/alpha1_1/test_audio_phase21.log` |
| `test_alpha_gameplay.gd` | 0 | 40/40 (`TODAS LAS PRUEBAS OK`) | `WARNING: 2 ObjectDB instances were leaked at exit` (preexistente) | `evidence/alpha1_1/test_alpha_gameplay.log` |
| `test_spawn_protection.gd` | 0 | **16/16** (`TODAS LAS PRUEBAS OK`) | 0 bytes | `evidence/alpha1_1/test_spawn_protection.log` |
| `test_syntax.py` (raíz) | 0 | `[OK] Sintaxis CORRECTA` (`launcher.py`) | 0 bytes | `evidence/alpha1_1/test_syntax.log` |

`00_exit_codes.txt` recoge los seis códigos de salida. No hay ningún `SCRIPT ERROR` ni `ERROR` en los logs. Los avisos de `ObjectDB` de audio (6) y alpha (2) son los mismos que ya existían en Alpha 1.0 (no los introduce el P0); el test nuevo sale con stderr vacío.

### 5.1 Comprobaciones pedidas y dónde se verifican

| Requisito | Comprobaciones en `test_spawn_protection.gd` | Qué hace |
|---|---|---|
| Protección inicial | `initial_spawn_protected`, `initial_spawn_on_street`, `hud_indicator_visible_at_start` | Recién arrancada `main.tscn`: `is_spawn_protected()`, restante > 5 s y ≤ 7 s; el jugador está sobre calle (regla réplica independiente de `district_generator`); la etiqueta del HUD es visible y su texto empieza por `PROTECCION DE RESPAWN` y termina en ` s`. |
| Protección después de morir | `death_then_respawn_grants_protection`, `respawn_grants_protection` | Expira la protección, aplica 999 de daño con `DamageSystem` (muerte real → `_on_death` → `_respawn`): HP vuelve a 100, `player_deaths` sube, protección > 6 s. Después expira y llama a `_respawn(null)` directamente: protege y restaura HP. |
| Bloqueo de daño | `damage_blocked_during_initial_protection`, `damage_allowed_after_protection` | Con protección, `DamageSystem.apply_damage(player, 25)` devuelve `false` y el HP no cambia; tras expirar, 10 de daño devuelve `true` y el HP baja exactamente 10. |
| NPC no detectan ni atacan | `npc_cannot_see_protected_player`, `npc_in_attack_resets_to_patrol_while_protected`, `npc_does_not_fire_while_protected`, `npc_sees_and_attacks_after_protection` | NPC colocado a 10,5 m en la misma calle con línea de visión despejada (sin protección vería al jugador): `_can_see_player()` es `false`. Durante 90 frames (1,5 s) se le fuerza `state = ATTACK` antes de cada frame: siempre acaba en `PATROL` y su cargador no baja (no dispara). Tras expirar, a 4,5 m con la calle `x=3` despejada: `_can_see_player()` es `true`, dispara y el HP del jugador baja. |
| Expiración de la protección | `protection_expires_with_physics_time`, `hud_indicator_hidden_after_expiry` | Se conceden 0,25 s y se esperan 30 frames de física (0,5 s a 60 Hz): expira sola y la etiqueta del HUD se oculta. El resto de pruebas no toca la variable a mano. |
| Selección de puntos de respawn | `respawn_candidates_on_street` (200 muestras), `respawn_avoids_living_npcs` (40), `respawn_avoids_vehicle` (40) | (1) Todos los candidatos están sobre calle y a `y=1.2`. (2) Con todos los NPC vivos en `(10, 0, 1.5)`: cualquier candidato horizontal queda a ≤ 8,5 m del NPC; los verticales a ≥ 8,5 m (z∈[1.5,4.8]) o ≥ 14,75 m (z∈[13.5,20]); el elegido debe quedar a > 8,51 m → siempre elige un candidato vertical (rama lejana). (3) Con todos los NPC en `DEAD` y el vehículo en `(1.5, 0, 16.5)`: ningún candidato vertical supera 15 m del coche; el elegido debe ser horizontal (`z=1.5`) y quedar a ≥ 12 m → evita el coche. |

Nota sobre las pruebas probabilísticas: `get_player_spawn()` muestrea 32 candidatos aleatorios. La probabilidad de falso fallo de `respawn_avoids_living_npcs` es ≈ 6,5·10⁻¹⁰ por llamada, y la de `respawn_avoids_vehicle` ≈ 2,3·10⁻¹⁰ por llamada (fallos solo si las 32 muestras caen todas en las ramas peores). Con 40 llamadas cada una, el riesgo es despreciable.

## 6. Validación gráfica (GUI real, no headless)

### 6.1 Método

- **Binaria:** `C:\Users\DELL\Tools\Godot\Godot_v4.8-stable_win64.exe --path <repo> --print-fps` (proyecto ejecutado en **modo gráfico** con Godot 4.8, Vulkan 1.2.170 Forward+, AMD Radeon R7 M440; ventana `GTA3-PILOT (DEBUG)`, 1280×720, movida a (20,0)).
- **Observación pura:** el jugador permanece **inmóvil** en el spawn; no se inyectó teclado ni ratón. El guion solo trae la ventana al frente, espera y captura.
- **Localización de ventana por PID** del proceso Godot lanzado (prefijo `GTA3-PILOT (`).
- **Capturas:** 57 PNG (`docs/reports/evidence/alpha1_1/playtest/g01_inicio.png` … `g57_t760.png`) cada 0,8 s al principio, luego cada 1,2 s y finalmente cada 2 s, hasta 76,1 s de guion. `t0` = 5,5 s del guion (instante en que la ventana está en primer plano; el `--print-fps` y el reloj del HUD sitúan el inicio de partida ~0,5 s antes).
- **Logs:** `playtest/gui11_stdout.log` (2.473 bytes) y `playtest/gui11_stderr.log` (**0 bytes**).
- **Esto es el proyecto modificado ejecutado con la binaria GUI** (validación hecha antes de re-exportar). La verificación del **ejecutable exportado** con el P0 se documenta aparte en §10.

### 6.2 Incidencia en el primer intento (descartado)

El primer intento (`playtest10.ps1`) buscaba la ventana por prefijo `GTA3-PILOT` y encontró la ventana del IDE (`GTA3-PILOT-alpha1.1-p0.patch - Visual Studio Code`): las 60 capturas resultantes mostraban VS Code, no el juego. **Se borraron** (no son evidencia ni se adjuntan). El juego sí llegó a arrancar detrás (stdout con `[ALPHA] Bootstrap OK` y 60 FPS), pero esa ejecución **no** se computa como validación gráfica. Se corrigió el guion para localizar la ventana por PID; la ejecución válida es la del guion 11 (`gui11_*`, `g*.png`).

### 6.3 Cronología observada (todas las cifras son del HUD)

| Captura | s (reloj guion) | HUD |
|---|---|---|
| `g01_inicio` | 5,8 | `pos (3.0, 0.0, 3.0)` · HP **100/100** · `DM 2:59 | Kills 0/15 | Muertes 0` · **`PROTECCION DE RESPAWN 6.4 s`** · `Desarmado` |
| `g04_t024` | 6,4 | `5.7 s` · HP 100/100 · Muertes 0 |
| `g10_t072` | 7,4 | `4.8 s` · HP 100/100 · Muertes 0 |
| `g15_t112` | 11,4 | **`0.9 s`** · HP 100/100 · Muertes 0 |
| `g16_t120` | 12,1 | **`0.1 s`** · HP 100/100 · Muertes 0 |
| `g17_t128` | 12,9 | **Sin indicador** · HP **88/100** · Muertes 0 → primer daño justo al expirar |
| `g18_t142` | 14,3 | HP 52/100 · Muertes 0 |
| `g19_t154` | 15,5 | HP 16/100 · Muertes 0 |
| `g20_t166` | 16,7 | **`pos (14.2, 0.8, 1.5)`** · HP **100/100** · **`Muertes 1`** · **`PROTECCION DE RESPAWN 6.7 s`** → muerte 1 y respawn sobre la calle horizontal |
| `g21_t178` | 17,9 | `pos (14.2, 0.0, 1.5)` · `5.5 s` · HP 100/100 · Muertes 1 |
| `g25_t226` | 22,7 | **`0.7 s`** · HP 100/100 · Muertes 1 |
| `g26_t238` | 23,9 | **Sin indicador** · HP **88/100** · Muertes 1 → segundo ciclo: daño solo tras expirar |
| `g27_t250` | 25,1 | HP 52/100 · Muertes 1 |
| `g29_t274` | 27,5 | **`pos (1.5, 1.2, 19.7)`** · HP **100/100** · **`Muertes 2`** · **`PROTECCION DE RESPAWN 6.9 s`** → respawn sobre la calle vertical (la vista muestra calle, coche y edificio) |
| `g31_t298` | 29,9 | `pos (1.5, 0.0, 19.7)` · `4.5 s` · HP 100/100 · Muertes 2 |
| `g34_t334` | 33,5 | **`0.9 s`** · HP 100/100 · Muertes 2 |
| `g35_t346` | 34,7 | Sin indicador · HP 100/100 · Muertes 2 (aún sin impacto en ese spawn) |
| `g36_t358` | 35,9 | Sin indicador · HP 100/100 · Muertes 2 |
| `g40_t420` | 42,1 | **`pos (19.0, 0.0, 1.5)`** · HP **100/100** · **`Muertes 3`** · **`PROTECCION DE RESPAWN 5.7 s`** → respawn en el extremo este de la calle horizontal |
| `g42_t460` | 46,1 | `1.7 s` · HP 100/100 · Muertes 3 |
| `g43_t480` | 48,1 | Sin indicador · HP 100/100 · Muertes 3 |
| `g44_t500` | 50,1 | **HP 88/100** · Muertes 3 |
| `g45_t520` | 52,1 | HP 52/100 · Muertes 3 |
| `g49_t600` | 60,1 | **`pos (1.5, 0.0, 19.7)`** · HP **100/100** · **`Muertes 4`** · **`PROTECCION DE RESPAWN 3.0 s`** → cuarto respawn sobre la calle vertical |
| `g53_t680` | 68,1 | Sin indicador · HP 100/100 · Muertes 4 |
| `g57_t760` | 76,1 | `pos (1.5, 0.0, 19.7)` · HP **64/100** · `DM 1:49 | Kills 0/15 | Muertes 4` · sin indicador |

El reloj del HUD pasa de `DM 2:59` (g01) a `DM 1:49` (g57): 70 s de partida entre ambas capturas, coherente con los 70,3 s transcurridos.

### 6.4 Contraste con lo pedido en §4 de la orden

| Requisito gráfico | Resultado | Evidencia |
|---|---|---|
| Indicador de protección | ✅ Etiqueta cian centrada bajo el marcador: `PROTECCION DE RESPAWN 6.4 s` → `5.7` → `4.8` → … → `0.9` → `0.1` y desaparición. Reaparece tras cada muerte (6.7 / 6.9 / 5.7 / 3.0 s en las capturas, según cuánto antes ocurrió el respawn). | `g01`, `g04`, `g10`, `g15`, `g16`, `g20`, `g21`, `g25`, `g29`, `g31`, `g34`, `g40`, `g42`, `g49` |
| Aparición sobre una calle | ✅ Inicial en `(3.0, 0.0, 3.0)` (cruce de las calles `x=1.5` y `z=1.5`). Respawns observados: `(14.2, 0, 1.5)`, `(1.5, 0, 19.7)`, `(19.0, 0, 1.5)`, `(1.5, 0, 19.7)`: todos sobre calzada, sin caer al vacío. En `g29/g31/g34/g35/g36/g49/g53/g57` se ve la calle vertical con el vehículo y el edificio. | `g01`, `g20`, `g21`, `g29`, `g31`, `g40`, `g49`, `g57` |
| Ausencia de ataques durante la protección | ✅ En las 4 ventanas de 7 s observadas, todas las capturas inspeccionadas muestran HP **100/100** y `Muertes` sin cambios; el primer descenso de HP de cada ciclo aparece **siempre después** de desaparecer el indicador (88/100 → 52/100 → 16/100 → muerte). | `g01`–`g16`; `g20`–`g25`; `g29`–`g34`; `g40`–`g42`; `g49`–`g53` |
| Reanudación normal del combate al terminar el intervalo | ✅ Ciclo 1: expira → 88 (12,9 s) → 52 (14,3 s) → 16 (15,5 s) → muerte (16,7 s). Ciclo 2: expira → 88 (23,9 s) → 52 (25,1 s) → muerte (27,5 s). Ciclo 3: expira → 88 (50,1 s) → 52 (52,1 s) → muerte (60,1 s). Ciclo 4: expira → 64/100 (76,1 s). | `g17`–`g20`, `g26`–`g29`, `g43`–`g49`, `g57` |

### 6.5 Rendimiento y errores

- `Project FPS`: 69 muestras, **mín 32, máx 61, media 59,5** (V-Sync 60 Hz; el mínimo de 32 es una muestra aislada durante la carga inicial).
- `gui11_stdout.log`: `[DistrictGenerator] Generated 5x5 blocks (seed=42)`, `[WeaponSpawner] 13 pickups (seed=777, min_spacing=7.0)`, `[ALPHA] Bootstrap OK`, **0 `ERROR` / 0 `WARNING`**.
- `gui11_stderr.log`: **vacío (0 bytes)**.
- Procesos Godot cerrados al terminar el guion (ninguno queda en ejecución).
- La ejecución GUI duró 70,6 s de partida con el jugador completamente inactivo: `Kills 0/15`, `Muertes 4`. La protección evita el daño durante 7 s tras cada aparición, pero **no reequilibra** la letalidad de los NPC (el jugador inmóvil sigue muriendo a los pocos segundos de expirar).

## 7. Limitaciones y riesgos residuales

1. **El parche original no se aplicó literalmente** (es inválido como diff). Se aplicó una corrección equivalente sobre el código real; el diff resultante está en `evidence/alpha1_1/cambios_alpha1_1_p0.patch`.
2. **Ejecutable Windows re-exportado y verificado solo en observación inicial:** `dist\GTA3-PILOT.exe` (23:48) es un build **debug** (consola + `(DEBUG)`), no release, y no está firmado ni versionado. La verificación en el exe fue pasiva (jugador inactivo): cubre protección inicial, expiración y un respawn; la segunda tanda se interrumpió a los 28,8 s de observación porque VS Code robó el foco (el guion abortó sin capturar otra ventana; no faltaba ningún hito). La partida larga de 76 s se hizo sobre el proyecto en editor (§6), no sobre el exe.
3. **Validación gráfica con jugador inactivo:** se comprobaron indicador, spawn, ausencia de daño durante la protección, reanudación del combate y protección tras morir. No se probó en GUI mover al jugador, disparar, entrar en vehículo ni la perspectiva TPS durante la protección (la lógica correspondiente está cubierta por headless o solo por revisión de código).
4. **Temporizador dentro del vehículo:** el descuento se movió antes del retorno de `_in_vehicle` para que no se congele al conducir; es una mejora sobre el parche y no tiene una prueba automatizada específica de vehículo (sí se ejecuta T19–T25 de alpha, que entran/salen del coche con la protección activa/vencida, sin errores).
5. **Puerta de daño en `DamageSystem`:** toda la fuente de daño de juego actual (disparo NPC) pasa por `DamageSystem.apply_damage`. Una llamada directa a `HealthComponent.apply_damage()` se saltaría la protección; hoy no existe tal llamada en código de juego (solo tests y `DamageSystem`).
6. **Protección de un solo sentido:** el jugador protegido sí puede disparar y dañar a NPC; si eso pone a un NPC en `CHASE` (`_on_damaged`), su `_physics_process` lo devuelve a `PATROL` en el siguiente tick (misma rama que se prueba forzando `ATTACK` en `test_spawn_protection.gd`; no hay una prueba separada que dispare al NPC durante la protección).
7. **Respawn aleatorio por muestreo:** `get_player_spawn()` sortea 32 candidatos; las pruebas de selección son probabilísticas con riesgo de falso fallo ≈ 10⁻⁸ por ejecución. En GUI se observó repetido el punto `(1.5, 19.7)` (2 de 4 respawns) y el conjunto de puntos sigue limitado a las tres ramas de calle de Alpha 1.0; puede ser predecible.
8. **HUD:** el texto `PROTECCION DE RESPAWN` va sin tilde (igual que el parche y en línea con otros textos ASCII del HUD). La señal `spawn_protection_changed` se emite pero el HUD hace polling; queda sin consumidor.
9. **Balance:** sin cambios. Un jugador inactivo muere ~4–5 s después de expirar la protección (4 muertes en 71 s). Sigue sin haber tecla de reinicio tras `FIN` (heredado de Alpha 1.0).
10. **Avisos preexistentes:** `ObjectDB instances were leaked at exit` en `test_audio_phase21` (6) y `test_alpha_gameplay` (2); el test nuevo sale limpio (stderr 0 bytes).
11. **Entorno:** solo Windows, Godot 4.8, GPU AMD Radeon R7 M440 (Vulkan Forward+). No se probó audio subjetivamente.
12. **Git:** sin push ni merge. El archivo ajeno `docs/reports/INFORME_AUDITORIA_PAEH.1.md` sigue sin seguimiento y sin tocar.

## 8. Cómo reproducir

```powershell
$godot = "C:\Users\DELL\Tools\Godot\Godot_v4.8-stable_win64_console.exe"
& $godot --headless --path . --import
& $godot --headless --path . -s res://tests/test_weapons_inventory.gd
& $godot --headless --path . -s res://tests/test_audio_phase21.gd
& $godot --headless --path . -s res://tests/test_alpha_gameplay.gd
& $godot --headless --path . -s res://tests/test_spawn_protection.gd
python test_syntax.py
# Validación gráfica (proyecto con binaria GUI; el jugador queda inmóvil):
& "C:\Users\DELL\Tools\Godot\Godot_v4.8-stable_win64.exe" --path . --print-fps
# Exportación Windows debug (con el P0; limpieza previa de artefactos):
& $godot --headless --path . --import
Remove-Item .godot\exported -Recurse -Force
Get-ChildItem dist -Force | Remove-Item -Recurse -Force
& $godot --headless --path . --export-debug "Default" "dist\GTA3-PILOT.exe"
# Verificación del exe exportado (jugador inmóvil, ventana por PID del hijo):
& ".\dist\GTA3-PILOT.console.exe" --print-fps
```

Guiones de automatización usados (fuera del repo, en `%TEMP%\opencode`): `playtest11.ps1` (validación en editor; el `playtest10.ps1` inicial quedó descartado), `playtest_exe.ps1` y `playtest_exe_respawn.ps1` (verificación del exe exportado), `gta3_auto.ps1` (helpers Win32) y `analiza_patch.py` (recuento de hunks del parche).

## 9. Evidencia

Todo en `docs/reports/evidence/alpha1_1/` (ignorado por Godot gracias a `docs/reports/evidence/.gdignore`):

- `00_exit_codes.txt` — códigos de salida de import + 4 tests + sintaxis.
- `import_headless.log` / `.stderr.log` — importación headless.
- `test_weapons_inventory.log` / `.stderr.log`, `test_audio_phase21.log` / `.stderr.log`, `test_alpha_gameplay.log` / `.stderr.log`, `test_spawn_protection.log` / `.stderr.log`, `test_syntax.log` / `.stderr.log`.
- `cambios_alpha1_1_p0.patch` — diff correcto de la corrección (9 archivos) frente a `origin/main`, UTF-8/LF, aplicable en reverso sobre el árbol de trabajo.
- `playtest/g01_inicio.png` … `g57_t760.png` — 57 capturas de la ejecución GUI válida (ventana `GTA3-PILOT (DEBUG)`).
- `playtest/gui11_stdout.log` / `playtest/gui11_stderr.log` — salida de la ejecución GUI válida.
- `11_import_pre_export.log` / `.stderr.log` — importación headless previa a la exportación (stderr 0 bytes).
- `12_export_windows.log` / `.stderr.log` — exportación Windows debug `--export-debug "Default"` (stderr 0 bytes).
- `13_dist_sha256.txt` — SHA-256, tamaño y fecha de los tres artefactos de `dist/` exportados con el P0.
- `playtest_exe/e01_inicio.png` … `e15_t070.png` (15 PNG) + `exe_stdout.log` / `exe_stderr.log` — tanda A del exe: protección inicial, expiración y primer daño.
- `playtest_exe_respawn/r01_inicio.png` … `r25_t288.png` (25 PNG) + `exe_stdout.log` / `exe_stderr.log` — tanda B del exe: protección inicial, expiración, daño progresivo, muerte y respawn con protección nueva.

Capturas clave en editor: `g01_inicio` (spawn sobre calle + indicador 6.4 s), `g15_t112`/`g16_t120` (0.9/0.1 s, HP 100), `g17_t128` (sin indicador, HP 88), `g20_t166` (muerte 1 → respawn + 6.7 s), `g26_t238` (expiración del ciclo 2 → HP 88), `g29_t274` (respawn en la calle vertical + 6.9 s), `g40_t420` (tercer respawn en el extremo este), `g49_t600`/`g57_t760` (cuarto ciclo y estado final). Capturas clave del exe: `playtest_exe/e01_inicio` (5.8 s), `playtest_exe/e12_t055` (0.4 s), `playtest_exe/e13_t060`/`e14_t065` (sin indicador, 100 → 88), `playtest_exe_respawn/r20_t228`/`r21_t240` (16/100, `Muertes 0`), `playtest_exe_respawn/r22_t252` (respawn en `(6.1, 0, 1.5)` + 6.3 s, `Muertes 1`), `r25_t288` (2.7 s).

## 10. Exportación a Windows y verificación del ejecutable (Alpha 1.1 P0)

### 10.1 Exportación

Comandos ejecutados desde la raíz del repo con `Godot_v4.8-stable_win64_console.exe`:

```powershell
& $godot --headless --path . --import
Remove-Item .godot\exported -Recurse -Force
Get-ChildItem dist -Force | Remove-Item -Recurse -Force
& $godot --headless --path . --export-debug "Default" "dist\GTA3-PILOT.exe"
```

| Paso | Resultado | Log |
|---|---|---|
| Importación headless previa | exit 0, 0 `ERROR`, 0 `WARNING`, 2 `[ DONE ]` | `11_import_pre_export.log` / `.stderr.log` (0 bytes) |
| Limpieza de artefactos previos | `.godot\exported` y `dist\*` (build Alpha 1.0 de 22:32:40) eliminados antes de exportar | — |
| Exportación debug Windows (`preset` `Default`) | exit 0, 0 `ERROR`, `[ DONE ] savepack`, **43,7 s** | `12_export_windows.log` / `.stderr.log` (0 bytes) |

Artefactos resultantes (`13_dist_sha256.txt`; `dist/` está ignorado por git, los binarios no se versionan):

| Fichero | Bytes | Hora local | SHA-256 |
|---|---|---|---|
| `dist\GTA3-PILOT.exe` | 98.443.264 | 2026-12-26 23:48:19 | `7DAEF069664E48DDEB512C1C1348FFC8D137DBB9A824807A8B7FD69846D606DF` |
| `dist\GTA3-PILOT.pck` | 149.340 | 2026-12-26 23:48:20 | `518CA0EFE21AAD0DF2C92D100D1997B4BEE7C1014FFC7843286E82E3BE3D3570` |
| `dist\GTA3-PILOT.console.exe` | 68.809 | 2026-12-26 23:48:20 | `228878BC7BB1A82086880CA6FD6858F4607AB310022C1FAAE62F3F09116C373C` |

### 10.2 Verificación en ejecución real del exe

- **Método:** `dist\GTA3-PILOT.console.exe --print-fps` con stdout/stderr redirigidos; la ventana del **proceso hijo** `GTA3-PILOT.exe` se localiza por PID (título `GTA3-PILOT (DEBUG)`, 1280×720 en (20,0)). Jugador inmóvil, sin teclado ni ratón sintéticos; capturas `CopyFromScreen` con la misma guarda de foco que §6.
- **Incidencia descartada:** el primer intento del guion encontró a los 0,4 s la ventana de consola del wrapper (`GTA3-PILOT.console.exe`, título `GTA3-PILOT`), capturó 6 PNG negros y abortó cuando la ventana real tomó el foco. Se borraron y no forman parte de la evidencia; el guion se corrigió para localizar el PID del hijo (y se añadió reintento de reenfoque y diagnóstico de la ventana que roba el foco).
- La vista inicial del exe (HUD, horizonte y calle) coincide con la del editor en `playtest/g01_inicio.png`.

**Tanda A — protección inicial y expiración** (`playtest_exe/`, 15 PNG, ventana a 5,1 s del lanzamiento, `t0` = 5,5 s; `exe_stdout.log`, `exe_stderr.log` 0 bytes):

| Captura | s desde `t0` | HUD |
|---|---|---|
| `e01_inicio` | 0,0 | `pos (3.0, 0.0, 3.0)` · HP **100/100** · `DM 2:58 \| Kills 0/15 \| Muertes 0` · **`PROTECCION DE RESPAWN 5.8 s`** · `Desarmado` |
| `e10_t045` | 4,5 | `1.3 s` · HP 100/100 · Muertes 0 · `DM 2:54` |
| `e12_t055` | 5,5 | **`0.4 s`** · HP 100/100 · Muertes 0 |
| `e13_t060` | 6,0 | **Sin indicador** · HP 100/100 · Muertes 0 |
| `e14_t065` | 6,5 | Sin indicador · HP **88/100** (primer impacto tras expirar) |
| `e15_t070` | 7,0 | Sin indicador · HP 88/100 · `DM 2:52` |

El guion abortó a los 14,1 s de reloj al intentar la captura siguiente porque otra ventana tomó el foco (no se capturó nada ajeno).

**Tanda B — muerte y respawn** (`playtest_exe_respawn/`, 25 PNG, ventana a 4,7 s, `t0` = 5,3 s; `exe_stdout.log`, `exe_stderr.log` 0 bytes):

| Captura | s desde `t0` | HUD |
|---|---|---|
| `r01_inicio` | 0,0 | `pos (3.0, 0.0, 3.0)` · HP 100/100 · `DM 2:58 \| Muertes 0` · **`PROTECCION DE RESPAWN 5.7 s`** |
| `r07_t072` | 7,2 | Sin indicador · HP 100/100 · Muertes 0 |
| `r12_t132` | 13,2 | Sin indicador · HP 76/100 · `DM 2:45` · Muertes 0 |
| `r15_t168` | 16,8 | HP 40/100 · `DM 2:42` |
| `r18_t204` | 20,4 | HP 28/100 · `DM 2:38` |
| `r20_t228` | 22,8 | HP **16/100** · Muertes 0 |
| `r21_t240` | 24,0 | HP 16/100 · Muertes 0 |
| `r22_t252` | 25,2 | **`pos (6.1, 0.0, 1.5)`** · HP **100/100** · **`Muertes 1`** · **`PROTECCION DE RESPAWN 6.3 s`** → muerte y respawn sobre la calle horizontal |
| `r23_t264` | 26,4 | `5.1 s` · HP 100/100 · Muertes 1 |
| `r24_t276` | 27,6 | `3.9 s` · HP 100/100 · Muertes 1 |
| `r25_t288` | 28,8 | `2.7 s` · HP 100/100 · `Muertes 1` · `pos (6.1, 0.0, 1.5)` · `DM 2:30` |

El guion se detuvo al intentar la captura de 30,0 s (37,5 s de reloj) porque VS Code pasó a primer plano; el reintento de reenfoque falló y abortó sin capturar otra ventana. Todos los hitos pedidos ya estaban capturados.

- **Logs:** ambas tandas con `[DistrictGenerator] Generated 5x5 blocks (seed=42)`, `[WeaponSpawner] 13 pickups (seed=777, min_spacing=7.0)` y `[ALPHA] Bootstrap OK`; **0 `ERROR` / 0 `WARNING`**; stderr **0 bytes**. FPS: tanda A 7 muestras (60–61, media 60,1); tanda B 34 muestras (13–61, media 57,7; el mínimo coincide con la pérdida de foco/cierre).
- **Conclusión:** `dist\GTA3-PILOT.exe` (23:48) incluye el P0: protección inicial con cuenta atrás y expiración, daño solo después de expirar, y protección nueva tras morir y reaparecer sobre la calle.

### 10.3 Cómo jugar

- Doble clic en `dist\GTA3-PILOT.exe` (build **debug**; para ver logs, `dist\GTA3-PILOT.console.exe` desde una consola).
- Controles (los mismos de Alpha 1.0): `WASD` mover · ratón mirar (clic izq. disparar, clic der. apuntar) · `Espacio` saltar · `Shift` sprintar · `E` interactuar / inventario / entrar o salir del vehículo · `F` recoger objeto · `R` recargar · `1/2/3` selector de arma · `V` cámara TPS/FPS · `Esc` cursor libre.
