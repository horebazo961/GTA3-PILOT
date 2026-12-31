# Auditoría de código — GTA3-PILOT

Este documento describe cómo cualquier persona puede **auditar el repositorio
sin confiar en la palabra de quien lo modificó**: qué se comprueba de forma
automática, con qué comandos, qué evidencia queda y qué queda fuera del alcance
de la automatización.

Regla de trabajo: **VERIFICADO** significa que existe un comando ejecutado y su
log; lo que no tiene log o captura se declara **NO VERIFICADO**.

## 1. Comandos rápidos

Requisitos: Git, Python 3.10+ y, para las pruebas, Godot 4.8 stable (para
auditar solo el código y los activos no hace falta Godot).

```bash
# Auditoría estática (sin Godot):
python tools/audit.py
python tools/audit.py --json docs/reports/evidence/audit/audit_report.json

# Verificación completa (auditoría + import + 6 suites headless):
python tools/verify.py --godot /ruta/a/Godot_v4.8-stable_console.exe \
  --out-dir docs/reports/evidence/audit

# Regenerar el manifiesto de activos después de añadir/quitar un activo:
python tools/audit.py --update-manifest
```

`tools/audit.py` termina con código 0 solo si no hay ningún `FAIL`.
`tools/verify.py` termina con código 0 solo si la auditoría pasa, la importación
headless termina con código 0 y las seis suites dan el número exacto de
comprobaciones esperado sin ningún `FAIL`.

## 2. Qué comprueba `tools/audit.py`

| Comprobación | Qué verifica |
|---|---|
| `git.repo` | El directorio es un repositorio Git válido. |
| `git.no_build_artifacts` | No hay `dist/`, `build/`, `.godot/`, `artifacts/` ni `.exe/.pck/.dll/.zip/...` versionados. |
| `git.no_env_files` | No hay archivos `.env` versionados. |
| `git.clean_tracked` | Aviso (`WARN`) si hay cambios locales en archivos versionados; no es fallo para permitir auditar antes de commitear. |
| `assets.untracked` | No hay activos sin versionar bajo `assets/` (evita activos “fantasma” fuera del manifiesto). |
| `assets.size_limit` | Ningún archivo de `assets/` supera 20 MiB (límite de higiene del repo). |
| `assets.manifest_integrity` | Cada archivo versionado bajo `assets/` está en `docs/audit/asset_manifest.json` con el mismo tamaño y SHA-256 canónicos (en texto se normaliza CRLF→LF antes de medir); no sobran ni faltan entradas; todos los grupos tienen autor, licencia permitida (`CC0-1.0` o `MIT`), pack y origen. |
| `assets.original_names` | Ninguna ruta de activo contiene marcas o nombres de terceros prohibidos (`gta`, `rockstar`, `take2`, `rstar`, `grand_theft`). |
| `licenses.files` | Existen `LICENSE` (MIT), `assets/visual/LICENSES.md`, `docs/resources_licenses.md` y las licencias de Quaternius. |
| `licenses.visual_glb_inventory` | Los 14 `.glb` de `assets/visual/` aparecen documentados en `assets/visual/LICENSES.md`. |
| `project.config` | `project.godot` usa `res://scenes/main.tscn` como escena principal y Forward Plus. |
| `project.res_references` | Todas las referencias `res://` de scripts y escenas existen en disco (43 en la versión actual; 41 en la línea base 0.1). |
| `gameplay.*` (18 contratos) | Siguen existiendo los nodos/clases protegidos: `Player` (`CharacterBody3D`), `Collision` (`CollisionShape3D`), `HealthComponent`, `WeaponManager`, `DamageSystem`, `MatchManager`, `NpcController` (`CharacterBody3D`), `MilitaryVehicle` (`RigidBody3D`), `PickupInteraction` (`Area3D`), `CharacterRig`, `VisualAssets` y el arranque de NPC/vehículo/match en `GameBootstrap`. |
| `tests.inventory` | Están presentes las seis suites headless esperadas. |
| `python.syntax` | Todos los `.py` versionados compilan (sin generar `__pycache__`). |
| `secrets.scan` | Ningún archivo de texto versionado contiene patrones de claves/tokens (`AKIA...`, `ghp_...`, claves privadas PEM, credenciales embebidas en URL de GitHub, etc.). |
| `audit.files` | Existen `AUDIT.md`, el manifiesto, `tools/audit.py`, `tools/verify.py` y `.github/workflows/ci.yml`. |

El informe JSON incluye commit, rama, resumen (`PASS/FAIL/WARN`) y el detalle
de cada comprobación.

## 3. Qué comprueba `tools/verify.py`

1. Ejecuta `tools/audit.py` y falla si la auditoría falla.
2. Ejecuta `Godot --headless --path . --import` para regenerar `.import`,
   texturas extraídas de los `.glb` y la caché de clases (todo ignorado por
   Git; no se versiona).
3. Ejecuta las seis suites headless y exige **cifras exactas**:

| Suite | Comprobaciones esperadas | Cobertura |
|---|---:|---|
| `tests/test_weapons_inventory.gd` | 41 | Armas, inventario, munición, recarga, daño, botiquín, respawn de pickups, distrito, movimiento, UI de inventario |
| `tests/test_alpha_gameplay.gd` | 40 | Bootstrap, 6 NPC, spawn en calle, impactos, daño/muerte/respawn, marcador, fin de partida, vehículo, audio, navegación por calles |
| `tests/test_spawn_protection.gd` | 16 | Protección de aparición, bloqueo de daño, expiración, respawn lejos de NPC/vehículo |
| `tests/test_characters_rig.gd` | 31 | Rigs 3D articulados, animaciones, reacciones de NPC |
| `tests/test_audio_phase21.gd` | 22 | Buses, pools, síntesis y variantes de audio |
| `tests/test_gameplay_upgrade.gd` | 32 | Registro de 6 armas y perfiles, caída de daño, perdigones, bloom, equipado sin cooldown heredado, alineación del viewmodel/ADS sin arma fantasma, pestillo semi-auto vs automático, dispersión, movimiento (arranque, sprint, diagonal, frenada, ADS), salto con impulso y sin doble salto, y NPC (cono de visión, oído, memoria, búsqueda, alerta a aliados, reacción, strafe y repliegue al recargar) |
| **Total** | **182** | |

Cada suite se considera aprobada solo si su código de salida es 0, no hay
timeout, el resumen impreso coincide exactamente con lo esperado y no hay
`FAIL`. Los diagnósticos del motor (`ERROR:`/`WARNING:` en consola) se guardan
en el informe como transparencia, pero no cambian el veredicto por sí solos;
los conocidos de la línea base son:

- `test_alpha_gameplay`: `ERROR: Parameter "material" is null.` en headless
  (40/40 correctas; no aparece en ventana ni en el ejecutable exportado).
- Avisos `WARNING: N ObjectDB instances were leaked at exit` al cerrar en
  headless (`test_alpha_gameplay`, `test_spawn_protection`,
  `test_characters_rig` y `test_audio_phase21`); todas las suites terminan con
  exit 0 y el número exacto de comprobaciones correctas.
- `test_gameplay_upgrade` (32/32) no emite ni `ERROR:` ni `WARNING:` en la
  ejecución headless de referencia; los saltos sintéticos usan eventos
  `KEY_SPACE` físicos y esperan de forma acotada al impulso, porque el evento
  inyectado con `Input.parse_input_event` tarda un paso de física en ser
  consumido por `_physics_process` del jugador.

`--out-dir` guarda `audit_report.json`, `verify_report.json` y los `.txt` /
`.stderr.txt` de importación y de cada suite (extensión `.txt` para que Git no
los ignore con `*.log`). `--skip-import` omite el paso 2 si
ya se importó antes. `--timeout` ajusta el límite por paso (300 s por defecto).

## 4. Integración continua (GitHub Actions)

`.github/workflows/ci.yml` se ejecuta en `push` a `main`, en cada
`pull_request` y manualmente (`workflow_dispatch`), con permisos de solo
lectura:

- Job **audit**: `python tools/audit.py --json artifacts/audit_report.json` y
  publicación del informe como artefacto.
- Job **tests** (depende de `audit`): descarga Godot 4.8-stable Linux oficial,
  ejecuta `python tools/verify.py --godot ... --out-dir artifacts/verify` y
  publica todos los logs e informes como artefacto `verify-evidence`.

Un fallo de auditoría, de importación o de cualquier suite pone el check en
rojo. El resultado más reciente está en la pestaña **Actions** del repositorio:
<https://github.com/horebazo961/GTA3-PILOT/actions>.

## 5. Procedencia e integridad de los activos

`docs/audit/asset_manifest.json` (formato `schema: 1`) contiene:

- `groups`: prefijo de ruta, pack, autor, licencia (`CC0-1.0` o `MIT`) y origen
  de cada grupo de `assets/`;
- `files`: ruta relativa, tamaño y SHA-256 canónicos de cada archivo versionado
  bajo `assets/` (72 archivos en la línea base: personajes/animaciones de
  Quaternius, 14 `.glb` visuales CC0 y `.gitkeep`). En los archivos de texto
  (`.md`, `.txt`, `.gltf`, ...) se normaliza CRLF→LF antes de calcular tamaño y
  hash, de modo que el resultado es idéntico en Windows y Linux aunque
  `core.autocrlf` esté activo. `.gitattributes` fija además `eol=lf` para texto
  y `binary` para `.glb/.bin/.png/...` en los checkouts nuevos.
  Los `.import`, las texturas `*_T_*.png` extraídas por Godot y
`.godot/` están ignorados por `.gitignore` y se regeneran con `--import`. El detalle por modelo
de `assets/visual/` (autor, pack, URL de origen y licencia) está en
`assets/visual/LICENSES.md`; el inventario general, en
`docs/resources_licenses.md`.

La mejora de gameplay 0.2 **no añadió ni modificó archivos bajo `assets/`**:
las tres armas nuevas (`smg`, `dmr`, `auto_shotgun`) reutilizan los GLB CC0
existentes de rifle y escopeta mediante el campo `model_key`, y los efectos
siguen siendo procedurales. Por eso el manifiesto y sus 72 entradas y hashes
permanecen exactamente iguales.

**Para añadir o cambiar un activo:**

1. Verifica que su licencia sea compatible (CC0/MIT) y documenta autor, pack,
   origen y licencia en `assets/visual/LICENSES.md` y/o
   `docs/resources_licenses.md`.
2. Copia el archivo a `assets/` y añádelo con `git add`.
3. Ejecuta `python tools/audit.py --update-manifest`.
4. Ejecuta `python tools/audit.py` y `python tools/verify.py ...`.
5. Versiona el activo, `docs/audit/asset_manifest.json` y la documentación en
   el mismo commit o commits trazables.

No se versionan recursos de Rockstar Games / Take-Two: los personajes y
animaciones son de Quaternius; armas, munición, botiquín, SUV, edificios y
atrezo son de Quaternius/Kenney (CC0) vía
`Touhid-HZ/shooter-asset-library`; el audio es procedural propio.

## 6. Contratos de juego protegidos

La lógica jugable se valida en dos capas:

- **Estática** (`gameplay.*` en `tools/audit.py`): los 18 contratos de la tabla
  de la sección 2.
- **Funcional** (suites headless de la sección 3): combate, daño, salud,
  inventario, IA por calles, vehículo, match, protección de aparición y rigs.

La Visual Realism Upgrade 0.1 solo sustituyó mallas/materiales en tiempo de
ejecución y la orientación inicial del jugador; no cambió colisiones, capas,
`CharacterBody3D`, `HealthComponent`, `WeaponManager`, `DamageSystem`,
`MatchManager`, IA, física del vehículo ni pickups (`Area3D`/payload). El
detalle y las capturas están en
`docs/reports/VISUAL_REALISM_UPGRADE_0_1.md` y
`docs/reports/evidence/alpha1_1/visual_3d/`.

La **Gameplay Upgrade 0.2** (rama `feat/gameplay-upgrade-0.2`) tampoco tocó
colisiones, capas, escenas ni los nodos protegidos; amplió la lógica de
`player_controller.gd`, `weapon_data.gd`, `weapon_base.gd`,
`weapon_manager.gd`, `hud.gd`, `inventory_ui.gd`, `pickup_interaction.gd` y
`npc_controller.gd`:

- **Movimiento:** aceleración/frenada exponenciales independientes del
  framerate, rampa de sprint, diagonal normalizada, ralentización en ADS,
  coyote time y buffer de salto, y conservación parcial del impulso al aterrizar
  fuerte. Se mantienen `CharacterBody3D`, `move_and_slide`, la capa de
  colisión y el nodo `CollisionShape3D`.
- **Armas:** registro ampliado de 3 a 6 armas (SMG, DMR y escopeta automática)
  con `pellets`, caída de daño, `bloom`, radio de ruido y `model_key`; las
  escopetas disparan varios perdigones con rayos independientes; el fuego
  semi-auto exige soltar el gatillo y el automático repite mientras se mantiene.
- **Viewmodel y cámara:** el cañón se alinea a `-Z` (yaw 90°), el ADS coloca la
  boca cerca del eje de cámara, no quedan modelos fantasma al cambiar de arma y
  el origen del disparo en TPS nace en los ojos del jugador hacia el punto
  apuntado por la cámara.
- **NPC:** cono de visión de 140° con conciencia cercana a 5 m, audición de
  disparos según el radio de ruido del arma, memoria del último punto visto,
  búsqueda con temporizador, alerta a aliados en 14 m, reacción antes del primer
  disparo, strafe con gestión de distancia, repliegue durante la recarga y
  error de puntería escalado con la distancia.

Toda esta lógica queda cubierta por las 32 comprobaciones de
`tests/test_gameplay_upgrade.gd` (W01-W14, M01-M08, N01-N10), además de las
cifras actualizadas de pickups/armas en `test_weapons_inventory.gd` y
`test_alpha_gameplay.gd` (16 pickups y 6 armas).

## 7. Verificaciones locales registradas

### 2026-12-31 — Gameplay Upgrade 0.2 (rama `feat/gameplay-upgrade-0.2`, merge `4975358`)

- **Código base:** rama `feat/gameplay-upgrade-0.2` con el commit de función
  `801dc27` (15 archivos, +1344/−116) y el de evidencia `60ceb8f` (14
  archivos), fusionados a `main` con merge `--no-ff` `4975358` sobre
  `92da96e`.
- **Auditoría estática local:** **34 `OK`, 0 `FAIL`, 0 `WARN`** con el árbol
  versionado limpio (ver
  `docs/reports/evidence/audit/audit_report.json`): 43 referencias `res://`
  resueltas, 121 archivos de texto escaneados, 72 activos del manifiesto
  íntegros y los 18 contratos de gameplay presentes.
- **Importación headless:** `Godot --headless --import` correcto en 20,8 s.
- **Pruebas:** **182/182** en **6 suites**, exit 0
  (`docs/reports/evidence/audit/verify_report.json` y logs `.txt`):
  `test_weapons_inventory` 41/41 (11,3 s), `test_alpha_gameplay` 40/40
  (13,5 s), `test_spawn_protection` 16/16 (8,6 s), `test_characters_rig`
  31/31 (6,4 s), `test_audio_phase21` 22/22 (3,7 s) y
  `test_gameplay_upgrade` 32/32 (13,7 s). La suite nueva no emite ningún
  diagnóstico; el único mensaje conocido sigue siendo el
  `ERROR: Parameter "material" is null.` de `test_alpha_gameplay`.
- **CI (GitHub Actions):** workflow «CI - Auditoria y pruebas» ejecutado con
  éxito en `main` para el push del merge `4975358` (run #5,
  <https://github.com/horebazo961/GTA3-PILOT/actions/runs/52916192471>):
  job de auditoría y job de pruebas Godot headless en Linux, ambos `success`.

### 2026-12-30 — Visual Realism Upgrade 0.1 (`main`, merge `496eafc`)

- **Código base:** `main`, merge `496eafc` de
  `feat/visual-realism-upgrade-0.1` (visuales `c0aed03`, informe `63b556f`,
  base `4f7b1ca`). Utillaje de auditoría: `e7f8e9e`; normalización de EOL y
  hash canónico: `6db43e1` y `428daf3`.
- **Auditoría estática:** 34 `OK`, 0 `FAIL`, 0 `WARN` en local (ver
  `docs/reports/evidence/audit/audit_report.json`).
- **Importación headless + pruebas:** **150/150** en 5 suites, exit 0
  (`docs/reports/evidence/audit/verify_report.json` y logs `.txt`).
- **CI (GitHub Actions):** workflow «CI - Auditoria y pruebas» ejecutado con
  éxito en `main` (`push` `d49e591`, run
  <https://github.com/horebazo961/GTA3-PILOT/actions/runs/52895805290>):
  job de auditoría y job de pruebas Godot headless en Linux, ambos en verde.
- **Capturas y FPS (ventana real, AMD Radeon R7 M440, 1280×720, Forward+):**
  17 capturas y `fps_log.txt` en
  `docs/reports/evidence/alpha1_1/visual_3d/`; 43,1 FPS en spawn, 48,2 en
  panorámica, 42,4 con rifle y 42,0 en tercera persona (medición no cerrada;
  la primera pasada en frío marcó 24,8 FPS).
- **Ejecutable Windows exportado:** `dist/GTA3-PILOT.exe`
  (104 418 304 B, SHA-256 `32A5AF32DDCCCAF2B4A5A8A114594EC52D3F492C7D406806D87BCC445E4D4249`),
  `dist/GTA3-PILOT.pck` (38 215 132 B, SHA-256
  `BF26BDC08E417BE3756453AE77EC538778199F1AE118EEF590BA683F9A091C9F`) y
  `dist/GTA3-PILOT.console.exe` (68 809 B). `dist/` está ignorado por Git; los
  hashes y logs de exportación/ejecución están en
  `docs/reports/evidence/alpha1_1/visual_3d/`. El rendimiento del `.exe`
  exportado no se ha medido por separado (solo el de la escena en ventana).

## 8. Límites de la auditoría automática

Lo que estos comandos **no** prueban:

- Que el juego se vea bien o sea divertido: las capturas y el playtest en
  ventana/ejecutable son revisión humana y quedan documentados aparte.
- El rendimiento del `.exe` exportado ni otras GPU/resoluciones/mandos.
- Correctitud legal más allá de la procedencia declarada: el manifiesto
  demuestra integridad (SHA-256) y que la documentación de licencias existe,
  no sustituye una revisión legal de cada pack.
- La lógica de juego más allá de lo que cubren las 182 comprobaciones y los
  contratos estáticos; cambios de balance o nuevas funciones requieren pruebas
  nuevas (y actualizar las cifras esperadas en `tools/verify.py` y este
  documento de forma deliberada).
- La ejecución en Linux de las suites se valida en CI; la verificación local
  de referencia (capturas, FPS, export y `.exe`) es Windows con Godot 4.8.
- Los patrones de secretos son heurísticos y solo cubren archivos de texto
  versionados.

## 9. Reproducir desde un clon limpio

```bash
git clone https://github.com/horebazo961/GTA3-PILOT.git
cd GTA3-PILOT
python tools/audit.py
# Con Godot 4.8 stable en el PATH (o pasando --godot):
python tools/verify.py --out-dir /tmp/gta3pilot-verify
```

La primera ejecución de `verify.py` ejecuta `--import`, que genera los archivos
necesarios para abrir el proyecto en Godot 4.8 (Forward Plus). Los archivos
generados no se versionan y no son necesarios para `audit.py`.
