# Alpha 1.1 — Auditoría de línea base (Fase 0)

- **Fecha:** 2026-12-27 (hora local). Esta auditoría no modifica código de juego; solo inspecciona y mide.
- **Rama de trabajo:** `feat/playable-alpha-1.1` @ `6f6c7dc` (`docs(alpha): exportar Windows Alpha 1.1 y verificar el exe con el P0`), sin upstream configurado.
- **`main` / `origin/main`:** `c1d157c27664da1ec3d3b40c49873a812f40d490` (`docs(alpha): registrar PR #1 y merge 7dba730 en el informe de aceptacion`). La rama va 3 commits por delante; **no se ha hecho push, merge ni release**.
- **Ejecutable local:** `dist\GTA3-PILOT.exe` — 98.443.264 bytes, 2026-12-26 23:48:19, SHA-256 `7DAEF069664E48DDEB512C1C1348FFC8D137DBB9A824807A8B7FD69846D606DF`; `dist\GTA3-PILOT.pck` — 149.340 bytes, SHA-256 `518CA0EFE21AAD0DF2C92D100D1997B4BEE7C1014FFC7843286E82E3BE3D3570`; `dist\GTA3-PILOT.console.exe` — 68.809 bytes. Build **debug** de Alpha 1.1 con el P0 (protección de respawn), verificado en `docs/reports/ALPHA_1_1_P0_LOCAL_VERIFICATION.md` §10.
- **Motor y plataforma:** Godot 4.8 (`4.8.stable.official.6b1d9928d`), GDScript, Jolt Physics, Forward+, ventana 1280×720 (`canvas_items`), Windows, GPU AMD Radeon R7 M440.
- **Árbol de trabajo:** limpio salvo `?? docs/reports/INFORME_AUDITORIA_PAEH.1.md` (archivo ajeno, sin tocar, nunca se añade a git).

## 1. Resumen ejecutivo

GTA3-PILOT es un prototipo jugable y **funcionalmente sólido** (Alpha 1.0 + P0) con sistemas bien separados y una única autoridad por área (salud, armas/munición, puntuación, navegación). Su deuda principal es **visual y de sensaciones**, no de arquitectura:

1. **Todo el arte visible es geometría primitiva procedural**: el jugador y los NPC son cápsulas (el NPC lleva además una esfera de cabeza suelta), las armas y pickups son cajas, el vehículo son dos cajas con cuatro cilindros y los edificios son bloques de un solo color. `assets/` está vacío (solo `.gitkeep`); no hay mallas, texturas, esqueletos ni animaciones; el único SVG es `icon.svg`.
2. **No existe ningún esqueleto ni animación** (jugador, NPC, armas o puertas). La muerte de un NPC solo lo pinta de gris 4 s; la cabeza no cambia.
3. **No hay retícula** en el HUD. El disparo sale del centro exacto de la cámara (correcto como base), pero el arma visual está colgada del `CameraPivot` (no de la cámara), no hay nodo de boca de cañón, no se comprueba obstrucción del cañón y el retroceso se disipa en ~4 ms (imperceptible).
4. **Banderas de datos ignoradas por el código**: `WeaponData.automatic` no se consulta; el jugador dispara mientras mantiene el botón y la cadencia del arma es lo único que limita. La escopeta es un único raycast (sin perdigones). El cargador es la única munición consumida; `projectile_type` solo define `HITSCAN`.
5. **HUD de combate mínimo**: salud, munición en texto, recarga, marcador, protección de respawn y pantalla final; sin retícula, sin barras de salud de NPC, sin indicador de impacto/eliminación, sin feedback de daño recibido, y con una línea de depuración permanente (`GTA3-PILOT | pos … | V FPS/TPS | E vehiculo/inv`).
6. **Vehículo**: `RigidBody3D` estable con velocidad horizontal controlada por código y eje de giro bloqueado en X/Z (no vuelca). Le faltan conducción progresiva real (frenado/marcha atrás diferenciados, dirección suavizada, agarre/deslizamiento), suspensión funcional, cámara con colisión, sonido de motor, y la salida usa un desplazamiento fijo a la derecha sin comprobar hueco.
7. **Audio 100 % sintetizado en runtime** (`SfxBank`: 22 tipos, osciladores/ruido, WAV 16 bits 22050 Hz mono) con buses y pools (`AudioManager`). No hay samples, música, ambiente, pasos ni motor.
8. **Mundo plano**: cielo procedural, un sol direccional, asfalto/acera/fachada de color plano; sin texturas, ventanas, puertas, señalización, props, vegetación ni luces.
9. **IA**: patrulla → chase → attack → reload → dead por grafo de calles, con detección por línea de visión y P0 funcionando. En `CHASE` persigue la posición exacta del jugador aunque no lo vea (sin estado de búsqueda); los disparos NPC no tienen efecto visual; las balas NPC ignoran vehículos y otros NPC.
10. **Balance**: el jugador empieza desarmado frente a 6 NPC (80 HP, 12 de daño, 1,4 disparos/s, visión 28 m) y muere en unos segundos tras expirar la protección si no se mueve. La protección P0 (7 s) y el respawn alejado son la única mitigación.

**Línea base verificada hoy (sin cambios de código):**

| Comprobación | Resultado |
|---|---|
| `--headless --import` | exit 0, 0 `ERROR`, stderr 0 bytes |
| `tests/test_weapons_inventory.gd` | exit 0, **41/41**, stderr 0 bytes |
| `tests/test_audio_phase21.gd` | exit 0, **22 PASS / 0 FAIL**, stderr 0 bytes |
| `tests/test_alpha_gameplay.gd` | exit 0, **40/40**, stderr 133 bytes (`ObjectDB instances were leaked at exit`, preexistente) |
| `tests/test_spawn_protection.gd` | exit 0, **16/16**, stderr 133 bytes (mismo aviso preexistente) |
| `test_syntax.py` | exit 0, `[OK] Sintaxis CORRECTA` (`launcher.py`) |

Resumen en `docs/reports/evidence/alpha1_1/14_baseline_tests.txt`.

## 2. Inventario técnico

### 2.1 Código (23 scripts GDScript, 1 escena)

| Archivo | Líneas | Responsabilidad | Estado |
|---|---|---|---|
| `scenes/main.tscn` | 115 | Escena raíz: entorno, distrito, spawner, jugador (cápsula + cámara), HUD, inventario | Primitivas |
| `scripts/core/game_bootstrap.gd` | 36 | Crea `NpcSpawner` (6), `MilitaryVehicle` en `(1.5, 0.8, 9)`, `MatchManager` | OK; valores fijos en código |
| `scripts/core/hud.gd` | 221 | HUD construido en código: salud, arma/munición, recarga, pista, inventario, marcador, protección, fin | Funcional, sin retícula ni feedback |
| `scripts/player/player_controller.gd` | 303 | Movimiento, ratón, FPS/TPS, ADS (FOV), disparo, vehículo, detector de pickups, respawn y protección P0 | Funcional; base a ampliar |
| `scripts/world/district_generator.gd` | 291 | Rejilla 5×5 de manzanas, calles, grafo de calles, rutas, punto aleatorio en calzada | Funcional; arte plano |
| `scripts/vehicle/.gitkeep`, `scripts/camera/.gitkeep` | 0 | Directorios reservados | Vacíos |
| `systems/combat/weapon_data.gd` | 119 | `WeaponData` (Resource) + registro de 3 armas (pistola, rifle, escopeta) | OK; `animations`/`sounds` vacíos |
| `systems/combat/weapon_manager.gd` | 258 | Autoridad de armas, munición, objetos; API `request_*` | OK; no tocar autoridad |
| `systems/combat/weapon_base.gd` | 248 | Nodo de arma: `try_fire` (raycast + dispersión + daño), recarga, flash/tracer/audio | Funcional; visual caja; ver §3.C |
| `systems/combat/weapon_spawner.gd` | 215 | 3 armas + 6 munición + 4 botiquines sobre calle, separación mínima, respawn | OK |
| `systems/combat/ammunition.gd` | 52 | Reservas por tipo (`9mm`, `556`, `12ga`) | OK |
| `systems/combat/damage_system.gd` | 38 | Puerta única de daño; busca `HealthComponent`; respeta `is_spawn_protected()` | OK (P0) |
| `systems/combat/health_component.gd` | 56 | Salud como fuente de verdad; señales `changed/damaged/healed/died` | OK |
| `systems/combat/audio_manager.gd` | 156 | 5 buses, pool 12×2D + 16×3D, `play_ui/weapon/impact` | OK |
| `systems/combat/sfx_bank.gd` | 199 | Síntesis procedural de todos los sonidos (WAV 16 bits, 22050 Hz) | Provisional (sin samples) |
| `systems/combat/pickup_interaction.gd` | 149 | Pickups `Area3D` (capa 5), caja emisiva flotante, respawn | Funcional; visual caja |
| `systems/npc/npc_controller.gd` | 352 | FSM IDLE/PATROL/CHASE/ATTACK/RELOAD/DEAD, navegación por calles, disparo, P0 | Funcional; cápsula; IA a mejorar |
| `systems/npc/npc_spawner.gd` | 87 | 6 NPC iniciales (semilla 4242) y respawn tras muerte | OK |
| `systems/match/match_manager.gd` | 139 | Deathmatch 180 s / 15 kills, marcador, respawn P0, `get_status_text` | OK; sin reinicio por tecla |
| `systems/ui/inventory_ui.gd` | 211 | Inventario con botones que llaman a `request_*` | OK; estilo básico |
| `systems/vehicle/military_vehicle.gd` | 174 | Vehículo `RigidBody3D` arcade, cámara de seguimiento, entrada/salida | Funcional; ver §3.G |
| `launcher.py` | ~470 | Lanzador Python: busca exe en `dist/` (prefiere `GTA3-PILOT.exe`), actualizaciones | No se toca salvo necesidad |

### 2.2 Recursos

- `assets/audio`, `assets/materials`, `assets/meshes`, `assets/textures`: **vacíos** (solo `.gitkeep`).
- Extensiones de arte en el repo (fuera de `.godot`, `dist`, evidencia): **0** `.glb/.gltf/.fbx/.blend/.obj`, **0** texturas (`png/jpg/webp`), **0** audio (`wav/ogg/mp3`). Solo `icon.svg` (icono del proyecto).
- Por tanto **no hay recursos de terceros** que auditar por licencia: todo el arte y el audio actual es procedural y original (MIT del repo).

### 2.3 Pruebas existentes

| Suite | Checks | Cobertura |
|---|---|---|
| `test_alpha_gameplay.gd` | 40 | T01–T39: bootstrap, 6 NPC, spawn en calle, `SHOOT_MASK`, daño/muerte/respawn NPC, marcador, fin por puntuación/tiempo, reinicio por código, vehículo (entrar, cámara, avanzar, girar, colisión, salir), muerte/respawn jugador, calles, audio, curación, ruta de calles, sin sistemas duplicados, detector F, `_has_clear_line`, `_track_stuck` |
| `test_weapons_inventory.gd` | 41 | Recogida, inventario, equipar/cambiar, munición, recarga, daño directo y por colisionador, botiquín, respawn de pickups, distrito, movimiento, inventario UI E, API `request_*` |
| `test_audio_phase21.gd` | 22 | Buses, pools, síntesis, impacto por colisionador |
| `test_spawn_protection.gd` | 16 | Protección inicial y tras muerte, bloqueo de daño, NPC no ve/no dispara, expiración, HUD, respawn en calle lejos de NPC y vehículo |
| `test_syntax.py` | 1 | Sintaxis de `launcher.py` |

**Invariantes que ninguna fase puede romper:** todos estos checks deben seguir en verde y ninguno se puede debilitar o desactivar.

## 3. Diagnóstico detallado (A–J)

### A. Modelos que son cápsulas, cajas, esferas o primitivas

| # | Problema | Causa raíz | Archivo afectado | Solución propuesta | Dependencias | Prueba de aceptación |
|---|---|---|---|---|---|---|
| A1 | Jugador es una `CapsuleMesh` r 0,35 / h 1,6 sin brazos, piernas ni rostro; oculta en FPS, visible como cápsula en TPS | Placeholder de Alpha 1.0 en `main.tscn` | `scenes/main.tscn` (30–36, 67–92); `player_controller.gd` (39, 154–163) | Sustituir solo la parte visual por un personaje articulado (rig + animaciones); conservar `CapsuleShape3D` física, capas y lógica | Fase 1 | Escena de jugador con `Skeleton3D` ≥ 15 huesos y mallas humanas; `CapsuleMesh` ya no es hija de `Player`; captura FPS/TPS |
| A2 | NPC = `CapsuleMesh` r 0,35 / h 1,6 + `SphereMesh` r 0,18 como cabeza suelta (sin cuello, brazos, piernas) | Construcción procedural en `_ready()` | `systems/npc/npc_controller.gd` (62–87) | Instanciar el mismo rig humano que el jugador (variantes de ropa/color de equipo); la cabeza deja de ser un nodo aparte | Fase 1 | Test: NPC tiene rig esquelético y ≥ 15 huesos, sin `CapsuleMesh` visible; animaciones cambian con el estado |
| A3 | Armas = `BoxMesh` con color plano (`model_size` 0,07–0,09 × 0,13–0,14 × 0,26–0,6 m); sin cañón, corredera, cargador, culata ni manos | `WeaponBase.equip()` crea una caja por arma | `systems/combat/weapon_base.gd` (33–38, 79–92); `weapon_data.gd` (30–32, 74–119) | Modelos de arma segmentados (cañón, corredera, empuñadura, cargador, culata) con materiales PBR o glTF original; manos/brazos en FPS; nodo `Muzzle` real | Fases 1 y 4 | Cada arma tiene `Muzzle` y ≥ 4 piezas; captura FPS/TPS; trayectoria/tracer nace en `Muzzle` |
| A4 | Pickups = cajas emisivas de 0,28–0,66 m (arma/ammo/botiquín comparten forma de caja) | `PickupInteraction._build_mesh()` | `systems/combat/pickup_interaction.gd` (117–149) | Mallas distintas y legibles por tipo (pistola/rifle/escopeta, caja de munición, botiquín) con material PBR y luz/brillo contenido | Fase 6 | 3 armas + 2 tipos de caja con mallas distintas; test de tipo→malla |
| A5 | Vehículo = 2 `BoxMesh` (carrocería 2,0×0,9×4,0 y cabina 1,7×0,7×1,6) + 4 `CylinderMesh` de rueda; sin faros, cristales ni bajos | `_build_mesh()` y ruedas creados en `_ready()` | `systems/vehicle/military_vehicle.gd` (49–98) | Modelo modular (carrocería, cabina con cristales, 4 ruedas hijas con giro/dirección, faros, parachoques); materiales PBR | Fases 5 y 6 | Ruedas como nodos hijos animados; giro visual y dirección; captura |
| A6 | Edificios = un `BoxMesh` de un solo color; acera = losa gris; calle = un plano marrón oscuro; sin ventanas, puertas, esquinas ni detalles | `_generate_block()` / `_add_box()` | `scripts/world/district_generator.gd` (32–123); `scenes/main.tscn` (13–52) | Fachadas por plantas con ventanas/puertas (texturas procedurales o CC0), aceras con bordillo, asfalto con textura y marcas, props, farolas, vegetación; materiales compartidos | Fase 6 | Captura de distrito; materiales PBR (albedo/normal/roughness); sin pérdida de colisión ni de `get_street_path` (T04/T19/T27b/T33/T34) |
| A7 | Cielo y luz: `ProceduralSkyMaterial` simple, un `DirectionalLight3D` con sombra, `ambient_light_energy` 0,8, tonemap Filmic; sin niebla, SSAO, glow ni luces locales | `main.tscn` (13–52) | `scenes/main.tscn` | Ajustar entorno (niebla ligera, contraste, sombras y oclusión) con presupuesto para R7 M440 | Fases 6 y 8 | Capturas de referencia y medición de FPS (§5) |

**Conclusión A:** el 100 % de la geometría visible son primitivas (`BoxMesh`, `CapsuleMesh`, `SphereMesh`, `CylinderMesh`) con `StandardMaterial3D` de color plano o emisivo.

### B. Personajes con esqueletos y animaciones

| # | Problema | Causa raíz | Archivo afectado | Solución propuesta | Dependencias | Prueba de aceptación |
|---|---|---|---|---|---|---|
| B1 | **Ningún** personaje tiene esqueleto ni animación; no hay `Skeleton3D`, `AnimationPlayer`, `AnimationTree` ni archivos `.glb/.gltf` en todo el proyecto | Alpha 1.0 usó cápsulas provisionales | Proyecto completo (`assets/` vacío) | Crear una arquitectura reutilizable de personaje: `CharacterRig` con esqueleto y mallas humanas (cabeza/rostro, torso, brazos/manos, piernas/pies, ropa/equipamiento) compartida por jugador y NPC; `AnimationTree`/`AnimationPlayer` o animador procedural con estados: idle, caminar, correr/sprint, saltar, agacharse (si viable), apuntar, disparar, recargar, recibir impacto, morir | Fase 1 (requiere decidir fuente: glTF CC0 con procedencia/licencia documentada o rig procedural articulado provisional, nunca cápsula) | Test headless: escena contiene `Skeleton3D` con ≥ 15 huesos, ≥ 6 mallas; mapa de estado→animación; test de que `walk` y `run` cambian con la velocidad; captura GUI |
| B2 | NPC sin animación de movimiento: solo traslada y gira la cápsula; al morir solo cambia `albedo_color` a gris y `queue_free` a los 4 s; la esfera de cabeza no cambia | No hay rig; `head` es variable local no retenida en `_ready()` | `systems/npc/npc_controller.gd` (69–87, 333–341) | Con el rig de B1: animar según estado/velocidad; animación de muerte y cadáver; retirar la cabeza flotante | B1, Fase 1 | Captura NPC vivo/muerto; test: `state == DEAD` activa animación de muerte; no quedan mallas de cabeza sin teñir |
| B3 | Jugador: sin brazos ni arma visible en FPS (solo el bloque del arma); en TPS cápsula; sin animación de piernas, salto, recarga ni apuntado | Sin rig ni viewmodel | `main.tscn`, `player_controller.gd`, `weapon_base.gd` | Rig completo para TPS; viewmodel de brazos+arma para FPS; animaciones conectadas a velocidad, salto, ADS, disparo, recarga, daño, muerte | B1, Fases 1, 2 y 4 | Capturas FPS/TPS con brazos y arma; test de estado de animación según movimiento/ADS/disparo/recarga |

### C. Cómo se calcula la dirección del disparo

| # | Problema | Causa raíz | Archivo afectado | Solución propuesta | Dependencias | Prueba de aceptación |
|---|---|---|---|---|---|---|
| C1 | El disparo del jugador **sí** sale del centro de la cámara: `from = camera.global_position`, `dir = -camera.global_transform.basis.z`, con dispersión aleatoria en cono (`±tan(spread)` en ejes derecha/arriba) y raycast contra capas `1\|4\|8` (mundo, vehículo, NPC) hasta `data.range` | Implementación actual correcta como base | `player_controller.gd` (141–148); `weapon_base.gd` (112–151, 191–202) | Conservar la cámara como origen de la mira; extraer el cálculo a un único resolutor de disparo (ver C3/C4) | Fase 2 | Tests de objetivo centrado/lateral/distancia/obstáculo/NPC en movimiento/FPS-TPS/ADS |
| C2 | **No existe retícula** en el HUD: el jugador no tiene punto de mira visible; solo hay etiquetas | `hud.gd` nunca creó un control de retícula | `scripts/core/hud.gd` (107–215) | Añadir retícula central (Control/`_draw` o textura) que refleje la dispersión (hueco dinámico) y el estado ADS/recarga; estable al mover | Fase 2 | Test: nodo retícula visible, centrado en el viewport; captura FPS/TPS y ADS |
| C3 | El arma visual cuelga de `CameraPivot` (`_view_mesh` en `(0.28,-0.22,-0.55)`), no de la cámara; en TPS queda flotando junto a la cabeza del jugador; el flash está en `(0.28,-0.2,-0.9)` y el tracer nace ahí, mientras el rayo nace en la cámara (en TPS hay ~3,2 m de diferencia) | `WeaponManager.setup()` hace `_weapon_node = WeaponBase.new()` hijo de `camera.get_parent()` (`CameraPivot`) | `systems/combat/weapon_manager.gd` (30–46); `weapon_base.gd` (36–73, 204–216) | En FPS: viewmodel hijo de la cámara con `Muzzle` real; en TPS: arma anclada a la mano derecha del rig; flash/tracer desde el `Muzzle`; en ambos casos el rayo principal sigue saliendo de la cámara | Fases 1, 2 y 4 | Captura FPS/TPS con arma y tracer alineados; test: `Muzzle` es hijo del arma y su posición global cambia con la perspectiva |
| C4 | No se comprueba la obstrucción del cañón: si el jugador está pegado a una pared o el arma sobresale, el rayo solo mira desde la cámara; no hay regla cañón→objetivo | No existe nodo de boca de cañón ni segundo raycast | `weapon_base.gd` (126–146) | Resolutor en dos pasos: (1) rayo de cámara → punto objetivo (máscara `1\|4\|8`); (2) rayo desde `Muzzle` → punto objetivo (misma máscara, excluido el tirador); si (2) choca antes con mundo/vehículo, el impacto es ahí y no se daña al objetivo; si el objetivo es el primer impacto de (2), se aplica daño | Fase 2 (y 4 para `Muzzle`) | Test: pared entre jugador y NPC → 0 daño; NPC lateral/centrado/distinto rango con impacto correcto; cambio FPS/TPS conserva el resultado |
| C5 | ADS solo interpola FOV (75→52 con `10·delta`), ralentiza al 55 % y multiplica dispersión/retroceso por 0,55; el arma no se alinea a miras; `_ads` se calcula después de mover (1 frame de retardo) | Implementación mínima | `player_controller.gd` (130–150, 163) | ADS suave con `Tween`/lerp de pose del arma, FOV y sensibilidad; calcular `_ads` al principio del frame; transición de cámara TPS opcional; dispersión dependiente de arma, movimiento y ADS | Fases 2 y 4 | Test: manteniendo `aim` el FOV converge a 52 y la pose cambia; disparo ADS más preciso que cadera (dispersión efectiva menor) |
| C6 | Retroceso casi inexistente en pantalla: `_recoil_offset += deg_to_rad(recoil_deg) * 0.55` y decae a `delta * 6.0` rad/s (≈344°/s) → 1,4° se recupera en ~4 ms; sin acumulación ni límite | Constante de recuperación mal escalada | `player_controller.gd` (29, 146–150) | Retroceso por disparo según arma con subida de cámara/arma, recuperación más lenta (p. ej. 8–12°/s) y retorno parcial; tope; prueba de que el retroceso es perceptible y se recupera | Fase 2 (datos en Fase 4) | Test: tras disparo la rotación de cámara sube y tarda > 0,15 s en volver; captura/secuencia |
| C7 | `WeaponData.automatic` se ignora: `player_controller` consulta `Input.is_action_pressed("fire")` cada frame y `WeaponBase.try_fire` solo limita por cadencia; pistola (3/s) y escopeta (1,1/s) disparan solas manteniendo pulsado | No hay comprobación de `data.automatic` ni de flanco de pulsación | `player_controller.gd` (141–148); `weapon_base.gd` (109–125) | Respetar `automatic`: armas semiautomáticas exigen nueva pulsación (flanco en `WeaponManager`/`Player`); automáticas mantienen fuego; añadir a `WeaponManager.request_fire` un parámetro/estado de gatillo | Fase 4 | Test: pistola/escopeta no disparan en segundo intento con botón mantenido; rifle sí respeta cadencia; T10/T07b siguen pasando |
| C8 | Escopeta = un único raycast de 55 de daño; sin perdigones ni caída de daño; `projectile_type` sin uso | Implementación hitscan única | `weapon_base.gd` (112–151); `weapon_data.gd` | Para escopeta: N rayos (perdigones) con daño repartido y dispersión; hitmarker agrega daño; mantener alcance corto; resto hitscan con caída opcional | Fase 4 | Test: a 5 m suma de daño esperada; a 25 m daño menor; munición baja 1 por disparo |
| C9 | Cámara TPS: colisión por rayo desde el pivote hasta `(0.55, 0.15, 3.2)` con máscara por defecto (puede chocar con NPC/vehículos y acercar la cámara), `exclude = [self]`; interpolación 12·delta | Correcto en lo básico | `player_controller.gd` (165–176) | Restringir la máscara de cámara a mundo (`1`) y suavizar; evitar que NPC/vehículos muevan la cámara; conservar TPS/FPS | Fase 2 | Test: NPC detrás no altera la distancia de cámara; pared sí |

**Nota FPS/TPS:** en FPS la cámara está en el pivote (`(0,1.5,0)` local, `camera.position = 0`); en TPS el pivote pasa a `(0,1.35,0)` y la cámara a `(0.55, 0.15, 3.2)`. La dirección de disparo es siempre `-camera.global_transform.basis.z`, por lo que **el rayo coincide con el centro de la pantalla en ambas vistas**; lo que no coincide es el arma visual, el tracer y la boca del cañón.

### D. Cómo se sincronizan cámara, retícula, arma y raycast

| Pieza | Estado real | Archivo |
|---|---|---|
| Cámara | Hija de `CameraPivot` (hijo de `Player`); yaw en `Player.rotation.y`, pitch en `CameraPivot.rotation.x` (±80°, sin inversión); FPS: pivote 1,5 m, cámara en el pivote; TPS: pivote 1,35 m, cámara desplazada 0,55 m a la derecha y 3,2 m atrás con raycast de colisión | `player_controller.gd` (65–81, 154–176); `main.tscn` (86–92) |
| Retícula | **No existe** | `hud.gd` |
| Arma | `WeaponBase` hijo de `CameraPivot`; malla caja en `(0.28,-0.22,-0.55)`; visible en FPS y TPS en la misma posición relativa al pivote | `weapon_manager.gd` (33–37); `weapon_base.gd` (36–38, 52, 79–92) |
| Raycast | `from = camera.global_position`, `to = from + spread(dir) * range`, máscara `1\|4\|8`, excluye solo al jugador; sin verificación desde el cañón | `player_controller.gd` (143–145); `weapon_base.gd` (126–146) |
| Flash / tracer | Malla esfera emisiva + `OmniLight3D` en `(0.28,-0.2,-0.9)` del pivote; tracer `ImmediateMesh` de una línea desde `_flash.global_position` al impacto, 0,05 s | `weapon_base.gd` (39–73, 204–216) |

| # | Problema | Causa raíz | Archivo afectado | Solución propuesta | Dependencias | Prueba de aceptación |
|---|---|---|---|---|---|---|
| D1 | La cadena cámara→retícula→arma→rayo está incompleta: falta retícula, el arma no apunta al objetivo de la retícula y el tracer no nace del cañón real | No hay nodo `Muzzle`, el arma no es hija de la cámara y no existe retícula | `hud.gd`, `weapon_base.gd`, `weapon_manager.gd`, `player_controller.gd` | Unificar en Fase 2: retícula central estable; arma orientada desde `Muzzle` al punto objetivo; flash/tracer desde `Muzzle`; mantener el rayo principal de cámara→objetivo (C4) | Fases 1, 2, 4 | Tests C1/C3/C4/C5 y captura GUI con impacto en retícula |
| D2 | En TPS el arma está junto a la cabeza del jugador (hijo del pivote) y no en la mano; el jugador no tiene mano | Sin rig | `weapon_base.gd`, `weapon_manager.gd` | Anclar el arma al hueso de mano derecha del rig en TPS; ocultar viewmodel FPS al cambiar de perspectiva | Fases 1 y 2 | Test: al cambiar a TPS el padre del arma visual es el hueso de mano; captura |

### E. Cómo se aplica el daño a los NPC

| # | Problema | Causa raíz | Archivo afectado | Solución propuesta | Dependencias | Prueba de aceptación |
|---|---|---|---|---|---|---|
| E1 | Flujo actual correcto: `WeaponBase.try_fire` → raycast → `DamageSystem.apply_damage(collider, data.damage, shooter)` → `HealthComponent.apply_damage` → señales → `NpcController._on_damaged` (pasa a CHASE) / `_on_died` (DEAD, gris, `died` a los 4 s) → `NpcSpawner._on_npc_died` → `MatchManager.register_kill` (si el killer es el jugador) → `respawn_one()` | Diseño Alpha 1.0 | `weapon_base.gd` (132–146); `damage_system.gd`; `health_component.gd`; `npc_controller.gd` (324–341); `npc_spawner.gd` (58–62); `match_manager.gd` (58–73) | Conservar; añadir reacción al impacto, barra de salud y confirmación de baja | Fases 3 y 4 | T08/T09/T11/T12/T13 y tests nuevos de barra/hitmarker |
| E2 | Los NPC no muestran salud ni reacción visual al impacto; no hay barra sobre ellos | No existe UI de mundo ni señales conectadas a ella | `hud.gd` (sin barras); `npc_controller.gd` | Barra de salud mundo (billboard hacia la cámara) conectada a `_health.changed/damaged/died`; ocultar a > 25–30 m; color verde/amarillo/rojo; desaparecer al morir; actualización inmediata | Fase 3 | Test: barra visible al dañar, valor = `current/max`, se oculta/cambia a muerto; proyección a pantalla; captura con NPC dañado |
| E3 | Daño NPC→jugador: `_fire_at_player` nace en `global_position + (0,1.4,0)`, apunta a jugador `+ (0,1.2,0)` con ruido `±0.06/±0.04`, máscara `1\|2`, `DAMAGE = 12`, cadencia 1,4/s, cargador 12, recarga 2 s; sin tracer, flash, sonido direccional ya sí (`shot_rifle`); la protección P0 bloquea el daño en `DamageSystem` | Diseño Alpha 1.0 | `npc_controller.gd` (155–193) | Añadir flash/tracer visible al disparo NPC; mantener daño y P0; ajustar precisión/agresividad en Fase 7 con dificultad configurable | Fases 3 y 7 | Test existente `npc_sees_and_attacks_after_protection` + captura de disparo NPC |
| E4 | Las balas NPC usan máscara `1\|2`: no alcanzan vehículos ni otros NPC (pueden atravesar el coche del jugador) | Máscara deliberada de Alpha 1.0 | `npc_controller.gd` (183) | Decidir en Fase 7: incluir vehículo (`4`) para que el coche bloquee balas; NPC-vs-NPC no es necesario | Fase 7 | Test: NPC dispara con vehículo en medio → jugador no recibe daño |
| E5 | Daño a zonas/falloff inexistente; todas las armas aplican `data.damage` plano en cualquier impacto | Hitscan simple | `weapon_base.gd` | Fase 4: multiplicador cabeza (opcional, documentado) o falloff por distancia; que el daño aplicado sea trazable al arma/munición | Fase 4 | Test: daño aplicado == tabla de arma en rango de referencia; caída a distancia máxima |

**Salud (F):** única fuente de verdad `HealthComponent` (hijo `Health` en jugador y en cada NPC; grupo `damageable`). Jugador: 100 HP (`reset_to_full()` al respawn). NPC: 80 HP (`max_health` exportado). Señales `changed/damaged/healed/died`. Daño siempre por `DamageSystem.apply_damage` (puerta P0). **No crear barras de salud con estado paralelo**: deben leer `HealthComponent`.

| # | Problema | Causa raíz | Archivo afectado | Solución propuesta | Dependencias | Prueba de aceptación |
|---|---|---|---|---|---|---|
| F1 | No hay feedback de daño recibido en el HUD (solo sonido `hurt`); sin indicador de impacto ni confirmación de baja | HUD mínimo | `hud.gd`; `player_controller.gd` (54); `weapon_base.gd` | Tinte/vignette rojo breve al recibir daño, indicador de impacto (hitmarker) al acertar NPC, confirmación de baja (feed o flash); conectar por señales de `HealthComponent.damaged/died` y `WeaponBase` (resultado del disparo) | Fase 3 | Test: `DamageSystem` al jugador activa el flash; disparo con impacto activa hitmarker; muerte NPC activa confirmación; captura |
| F2 | El HUD conserva la línea de depuración permanente `GTA3-PILOT \| pos (…) \| V FPS/TPS \| E vehiculo/inv` | Placeholder de desarrollo | `hud.gd` (39–40); `main.tscn` (105–111) | Reorganizar HUD: salud, munición (cargador/reserva), arma, recarga, retícula, protección, marcador; mover depuración a opcional (tecla) sin romper T14 | Fase 3 | T14 sigue verde; captura HUD limpio legible |

### G. Cómo funciona la física del vehículo

Estado real de `systems/vehicle/military_vehicle.gd`:

- `RigidBody3D`, masa 1200, `continuous_cd`, `axis_lock_angular_x/z = true` (no vuelca), material `friction 0.05`, `bounce 0`; colisión caja `2.2 × 1.2 × 4.2` centrada en `y = 0.6` (su base coincide con el suelo: el coche se apoya en la caja, no en las ruedas); ruedas puramente visuales en `(±0.9, 0.35, ±1.4)` radio 0,38 (no giran ni dirigen visualmente).
- Aceleración: si hay acelerador (`forward` +1, `back` −0.6), `linear_velocity` horizontal se mueve hacia `forward * 16` (o `-7`) con tasa 11 m/s² o 16 m/s² si va en sentido contrario; sin acelerador frena a 3 m/s². No hay diferencia explícita entre frenar y cambiar a marcha atrás (se trata como velocidad objetivo opuesta).
- Dirección: solo con velocidad > 0,6 m/s; `angular_velocity.y = 1.5 · steer · sign(avance) · lerp(1.0, 0.6, speed_factor)` (1,5 rad/s a baja velocidad; 0,9 rad/s a máxima). Es instantánea: sin suavizado de volante ni resistencia; la dirección no depende del agarre porque la velocidad se fuerza hacia `forward` (no hay deslizamiento lateral real).
- Cámara: hija del vehículo; en `_physics_process` se coloca en `vehicle.pos + basis.z * 6.5 + (0,3,0)` con lerp `4·delta`, mirando a `pos + (0,1.2,0)`; **sin raycast de colisión** (atraviesa paredes); `_cam_pivot` se crea pero no se usa; sin mirada con ratón.
- Entrada/salida: `enter()` activa cámara y conductor; el jugador se oculta y desactiva su colisión pero **no se mueve con el coche** (queda en la posición anterior). `exit()` devuelve `pos + basis * (2.2, 0.5, 0)` (lado derecho fijo), **sin comprobar si hay hueco** (pared, NPC, otro coche). Mientras conduce, `_unhandled_input` solo atiende `E` (salir); `Esc` no funciona; el temporizador de protección sigue corriendo (P0).
- Sin sonido de motor (el bus `Vehicles` existe pero no se usa), sin daño/efecto por colisión, sin claxon. Máscaras: vehículo `1|2|4` (no choca con NPC); NPC `1|2` (no choca con vehículo).

| # | Problema | Causa raíz | Archivo afectado | Solución propuesta | Dependencias | Prueba de aceptación |
|---|---|---|---|---|---|---|
| G1 | El coche se apoya en la caja de carrocería; ruedas sin física ni animación | Caja de colisión centrada en 0,6 y ruedas decorativas | `military_vehicle.gd` (42–73) | Mantener `RigidBody3D` con bloqueo X/Z (estabilidad) pero añadir suspensión visual/funcional ligera (muelle+amortiguación sobre altura objetivo, inclinación por aceleración/giro) y ruedas hijas que giran/dirigen; centro de masa bajo (`center_of_mass_mode`/`center_of_mass`) | Fase 5 | Test: tras bache/giro brusco el coche no salta ni vuelca; ruedas giran proporcional a velocidad y dirigen con volante; captura |
| G2 | Aceleración/frenado/marcha atrás poco diferenciados; dirección instantánea | Velocidad objetivo directa | `military_vehicle.gd` (113–132) | Modelo arcade: aceleración progresiva con curva (par decreciente a alta velocidad), freno proporcional al soltar/pulsar atrás (primero frena, luego marcha atrás tras umbral), dirección con tasa máxima y suavizado + límite por velocidad, agarre lateral (decaimiento de velocidad lateral) y resistencia | Fase 5 | Tests: aceleración (0→50 % en tiempo esperado), frenado más corto que rodadura, marcha atrás con umbral, giro lento vs rápido (radio menor a baja velocidad), no giro sobre sí mismo a alta velocidad |
| G3 | Cámara atraviesa paredes | Sin raycast de cámara | `military_vehicle.gd` (133–138) | Raycast desde el coche a la posición deseada (máscara mundo), acortar con margen y suavizar; FOV ligado a velocidad; opcional mirada con ratón limitada | Fase 5 | Test: edificio detrás → cámara nunca dentro; captura junto a pared |
| G4 | Salida a punto fijo sin comprobar hueco; jugador queda atrapado si hay pared/coche | `ENTER_OFFSET` fijo | `military_vehicle.gd` (168–174) | Probar posiciones de salida (derecha, izquierda, detrás) con formas de colisión/sonda; elegir la primera libre; devolver posición válida sobre calle/suelo | Fase 5 | Test: coche pegado a pared a la derecha → jugador sale por la izquierda sin solaparse; T25 sigue verde |
| G5 | Sin sonido de motor ni feedback de colisión; bus `Vehicles` sin uso | No implementado | `military_vehicle.gd`, `audio_manager.gd` | Motor sintetizado en bucle con tono/volumen según velocidad (o sample CC0 documentado); impacto de colisión con umbral | Fase 5 | Test: nodo de audio de motor activo solo con conductor; bus `Vehicles`; captura/log sin errores |
| G6 | NPC y vehículo se atraviesan | Máscaras `1\|2\|4` y `1\|2` | `npc_controller.gd` (53), `military_vehicle.gd` (36) | Fase 7: incluir capa 8 en el vehículo o resolver empuje/daño al atropellar; como mínimo, que el coche no atraviese NPC sin reacción | Fase 7 | Test: vehículo avanza contra NPC → colisión/empuje, no solapamiento |
| G7 | El jugador dentro del coche queda en la posición antigua (oculto, colisión desactivada) y los NPC pueden seguir apuntando ahí | No se sincroniza `global_position` con el vehículo | `player_controller.gd` (278–300) | Mover `global_position` del jugador al del vehículo mientras conduce (o marcar estado "en vehículo" que la IA ignore); al salir restaurar; P0 sigue | Fase 5 (y 7 IA) | Test: NPC no persigue la posición antigua; al salir el jugador aparece en la salida; `get_player_spawn` sigue evitando el coche |

**Pruebas pedidas para Fase 5:** aceleración, frenado, marcha atrás, giro lento, giro rápido, colisión, entrada y salida, cámara y recuperación tras vuelco (con bloqueo X/Z el vuelco no ocurre; se probará que tras impacto lateral/rampa no hay vuelco ni vibración sostenida y que el coche vuelve a altura estable).

### H. Recursos de audio y gráficos reales vs. provisionales

| Área | Qué hay | Real / Provisional |
|---|---|---|
| Mallas | Solo primitivas creadas por código (`BoxMesh`, `CapsuleMesh`, `SphereMesh`, `CylinderMesh`) | Provisional |
| Materiales | `StandardMaterial3D` con `albedo_color`; unos pocos con `roughness`/`metallic` y emisión (pickups) | Provisional |
| Texturas | Ninguna (solo `icon.svg`) | Provisional |
| Cielo/entorno | `ProceduralSkyMaterial`, `Environment` con luz ambiental y `tonemap_mode = 2`; un `DirectionalLight3D` con sombra | Provisional |
| Animaciones | Ninguna | Provisional |
| Sonido | `SfxBank` sintetiza 22 tipos (disparos pistola/rifle/escopeta, recarga, dry fire, impactos hormigón/metal/madera/carne, pickup, heal, hurt, equip/unequip) en WAV 16 bits 22050 Hz mono; `AudioManager` con 5 buses y pools 12×2D + 16×3D | Provisional (original y sin licencias externas) |
| Música/ambiente/pasos/motor | No existen | Pendiente |

| # | Problema | Causa raíz | Archivo afectado | Solución propuesta | Dependencias | Prueba de aceptación |
|---|---|---|---|---|---|---|
| H1 | Cero recursos artísticos reales; sin PBR ni texturas | Todo generado en código | `assets/`; `district_generator.gd`; etc. | Incorporar recursos CC0/MIT con procedencia y licencia documentadas (personajes GLB con esqueleto/animaciones si es viable) o, como mínimo provisional documentado, modelos articulados por código; texturas procedurales/PBR para entorno y materiales compartidos | Fases 1, 4, 5 y 6 | Inventario de recursos con licencia/procedencia; test de carga; capturas |
| H2 | `SfxBank.get_stream_variant()` regenera el WAV cuando la variante ≠ 0 (solo cachea la variante 0); asigna memoria en cada disparo | Caché parcial | `systems/combat/sfx_bank.gd` (19–25) | Cachear las 7 variantes por tipo (clave tipo+variante) o pregenerarlas; medir asignaciones/FPS | Fase 8 | Test: dos llamadas con la misma variante devuelven el mismo recurso; sin caída de FPS en ráfaga |

### I. Errores de integración y defectos detectados (priorizados)

| # | Gravedad | Problema | Causa raíz | Archivo afectado | Solución propuesta | Dependencias | Prueba de aceptación |
|---|---|---|---|---|---|---|---|
| I1 | Alta | No hay retícula (ver C2) | HUD sin Control de mira | `hud.gd` | Retícula dinámica | Fase 2 | Test + captura |
| I2 | Alta | Armas semiautomáticas disparan en automático al mantener pulsado (ver C7) | `automatic` ignorado | `player_controller.gd`, `weapon_base.gd` | Flanco de gatillo según `automatic` | Fase 4 | Test pistola/escopeta/rifle |
| I3 | Media | Retroceso imperceptible (ver C6) | Recuperación a 6 rad/s | `player_controller.gd` | Recuperación lenta y retorno parcial | Fase 2 | Test de duración del retroceso |
| I4 | Media | Arma/tracer/flash desalineados en TPS y sin `Muzzle` (ver C3) | Arma hija de `CameraPivot` | `weapon_base.gd`, `weapon_manager.gd` | Viewmodel FPS + anclaje a mano en TPS + `Muzzle` | Fases 1, 2, 4 | Test + capturas |
| I5 | Media | Disparo no comprueba cañón obstruido (ver C4) | Sin segundo rayo desde boca | `weapon_base.gd` | Resolutor cámara→objetivo + cañón→objetivo | Fase 2 | Test con pared |
| I6 | Media | Cabeza del NPC no se tiñe ni desaparece con la muerte; cuerpo gris 4 s sin animación | `head` local no retenido | `npc_controller.gd` | Rig con animación de muerte/cadáver | Fase 1 | Test + captura |
| I7 | Media | En `CHASE` el NPC conoce la posición exacta del jugador aunque no lo vea (hasta 40 m); no hay estado de búsqueda ni último punto visto | `_tick_chase` va directo a `_player.global_position` | `npc_controller.gd` (118–131, 150–153) | Último punto visto + temporizador de búsqueda; en `CHASE` sin LOS ir al último punto y luego patrullar | Fase 7 | Test: jugador oculto tras pared → NPC va al último punto y deja de perseguir |
| I8 | Media | Disparos NPC sin flash/tracer | Solo audio en `_fire_at_player` | `npc_controller.gd` | Efecto visual de disparo NPC (billboard/quad + línea) | Fase 3 | Test + captura |
| I9 | Baja | Las balas NPC no chocan con vehículos (máscara `1\|2`) | Máscara reducida | `npc_controller.gd` (183) | Incluir capa 4 | Fase 7 | Test coche como cobertura |
| I10 | Media | Jugador dentro del coche queda en la posición antigua (invisible e invulnerable por colisión desactivada); NPC apuntan allí | No se sincroniza posición | `player_controller.gd` | Sincronizar posición/estado en vehículo | Fase 5 | Test |
| I11 | Media | Cámara del vehículo atraviesa paredes | Sin raycast | `military_vehicle.gd` | Raycast de cámara | Fase 5 | Test |
| I12 | Media | Vehículo: sin suspensión, dirección instantánea, velocidad forzada, ruedas estáticas, salida sin hueco | Modelo arcade mínimo | `military_vehicle.gd` | Fase 5 | Tests Fase 5 |
| I13 | Media | Al terminar la partida (`ENDED`) el jugador y los NPC siguen activos; no hay tecla de reinicio | `_end_match` solo emite señal y el HUD muestra el texto | `match_manager.gd`, `hud.gd`, `player_controller.gd` | Congelar/entrada bloqueada en `ENDED` (manteniendo `restart_match` por código y T17) y tecla de reinicio | Fase 3 o 7 | Test: en ENDED no se dispara ni se recibe daño; tecla reinicia (sin romper T15–T18) |
| I14 | Baja | HUD con línea de depuración permanente y estilo por defecto | Placeholder | `hud.gd` | HUD limpio (F2) | Fase 3 | Captura + T14 |
| I15 | Baja | Documentación y lanzador desactualizados (`README` habla de Godot 4.3 y fases 0–3; `CONFIGURED_VERSION = "0.1.0"`) | Sin mantenimiento | `README.md`, `launcher.py`, `project.godot` | Actualizar en la fase de documentación/aceptación | Fase 9 | Revisión |
| I16 | Baja | `AudioManager.play_weapon(kind, Vector3.ZERO)` interpreta origen (0,0,0) como sonido 2D | Centinela ambiguo | `audio_manager.gd` (116–117) | Usar método explícito o parámetro booleano | Fase 4 | Test: disparo en origen sigue siendo 3D |
| I17 | Baja | `Player` calcula `_ads` después de mover (1 frame de retardo) y solo FOV | Orden en `_physics_process` | `player_controller.gd` (130–150) | Reordenar y ampliar ADS | Fase 2 | Test de estado ADS en el mismo frame |

**Comprobaciones adicionales:** el modo de daño/golpe `test_alpha_gameplay` T05 valida que `SHOOT_MASK` incluye la capa NPC (8); T10 valida cadencia; las suites de armas validan recarga y munición. Todo ello debe seguir cumpliéndose con el nuevo resolutor.

### J. Sistemas de Alpha 1.0 que deben preservarse

| Sistema | Invariante a conservar |
|---|---|
| Salud | `HealthComponent` única fuente (jugador 100 HP; NPC 80 HP); señales `changed/damaged/healed/died`; `reset_to_full()` al respawn |
| Daño | `DamageSystem.apply_damage()` como puerta única; respeta `is_spawn_protected()` de la entidad dueña del `HealthComponent` |
| Protección P0 | 7 s inicial y tras respawn; HUD visible con cuenta atrás; NPC no detecta ni ataca al protegido; expira con tiempo de física; respawn en calle lejos de NPC vivos y del vehículo (`get_player_spawn`) |
| Armas/inventario | `WeaponManager` autoridad (`request_pickup/equip/unequip/switch_slot/fire/reload/use_item`); `WeaponData` registro único de 3 armas con datos diferenciados; `Ammunition` reservas por tipo; pickups validados y sin duplicados |
| Jugador | Movimiento WASD, sprint, salto, ratón con captura, `V` FPS/TPS, `E` interactuar/entrar-salir/inventario, `F` recoger, `R` recargar, `1/2/3` armas, `Esc` cursor; aceleración/deceleración; detector de pickups (área radio 3, capa 5) |
| Vehículo | Entrada con E, cámara propia, salida restaura jugador/cámara/colisión, no atraviesa edificios, estable en el distrito |
| NPC | 6 NPC; spawn sobre calzada; FSM con patrulla, detección por LOS (28 m), persecución, ataque (18 m), recarga (2 s, cargador 12), muerte, respawn; navegación por grafo de calles, `_has_clear_line` con esfera, `_track_stuck`; sin detección mágica fuera de vista (mejorar en Fase 7 sin romper T34/T38/T39) |
| Match | Deathmatch 180 s, límite 15 kills, marcador, `register_kill` solo cuenta bajas del jugador, `respawn_one()` tras baja, fin por tiempo/puntuación, `restart_match` por código, señales y textos del HUD |
| Mundo | `district_generator` determinista (semilla 42, 5×5, manzana 12, calle 6), `get_street_lines_x/z`, `snap_to_street`, `get_street_path`, `random_street_point`; calles transitables; 51 cuerpos estáticos actuales |
| Pickups | 3 armas + 6 munición + 4 botiquines = 13, solo sobre calzada, `min_spacing` 7 m, respawn (45/25/60 s), recogida con F vía detector |
| Audio | `AudioManager` con buses Master/Weapons/Impacts/Environment/UI/Vehicles, pools 12×2D y 16×3D, `SfxBank` sin recursos externos |
| HUD | Salud numérica y barra, arma + cargador + reserva, `RECARGANDO...`, pista de interacción, resumen de inventario, marcador `DM m:ss | Kills x/15 | Muertes y`, protección, pantalla final `VICTORIA/DERROTA` |
| Inventario UI | Abre/cierra con E/`Esc`, botones llaman a `request_*`, datos en vivo |
| Lanzador/export | `launcher.py` busca `dist\GTA3-PILOT.exe` (prefiere el no-console); export debug Windows con `export_presets.cfg` (`Default`, consola, pck externo); sin remotos ni push sin autorización |
| Licencias | Contenido original; cualquier recurso externo debe ser compatible (CC0/MIT/equivalente) y documentar procedencia |

## 4. Riesgos y restricciones para la implementación

1. **Presupuesto de rendimiento (Radeon R7 M440, 1280×720, objetivo 60 FPS):** limitar luces dinámicas con sombra, usar materiales compartidos, `MultiMesh`/instancias para props repetidos, texturas pequeñas (256–512 px), modelos de personaje de baja poligonía (≤ ~8–15 k triángulos), sombras a distancia corta y niebla para ocultar el borde del distrito. Medir antes/después con `--print-fps` y escena reproducible.
2. **Recursos externos:** el repo no tiene arte. Si se incorporan modelos/animaciones CC0 (glTF) hay que verificar la licencia en la fuente, descargar solo lo necesario y documentar procedencia, licencia y hashes en el informe. Si no hay red o los modelos no encajan con el estilo, la alternativa es un rig humano articulado por código (huesos + mallas segmentadas con proporciones humanas, cabeza con rostro simple, ropa por colores/materiales) y animación procedural; **nunca** una cápsula ni una caja con textura.
3. **No romper pruebas ni autoridades:** las fases 2–5 deben cambiar la capa visual y la capa de presentación/control, no la propiedad de la salud/munición/inventario ni las reglas del match. Los tests T01–T39, 41 de armas, 22 de audio y 16 de P0 son el contrato mínimo.
4. **Rig compartido:** jugador y NPC deben compartir escena/animaciones; evitar duplicar lógica de animación NPC/jugador.
5. **Cámara/arma:** el resolutor de disparo debe ser único para FPS y TPS. No crear dos verdades de "dónde disparo".
6. **Rendimiento del HUD de barras NPC:** con 6 NPC no es crítico; usar `Sprite3D`/`QuadMesh` con `billboard` o `Control` proyectado y ocultar por distancia, sin instanciar nodos por frame.
7. **Compatibilidad de escenas de prueba:** los tests instancian `scenes/main.tscn` y buscan nodos por ruta (`Player/CameraPivot/Camera3D`, `Player/Health`, `Player/WeaponManager`, `HUD/InventoryUI`, `Player/Mesh`, `Player/Collision`). Al sustituir `Mesh` por el rig, conservar los nombres/rutas que usan los tests o actualizarlos de forma justificada (T20–T25 usan `player.get_node("Collision")`, `player.visible`, `vehicle._camera`, `vehicle._cam_pivot`? Revisar antes de tocar nombres).
8. **Git:** commits pequeños por fase en `feat/playable-alpha-1.1`; sin push, merge ni release.

## 5. Plan de fases propuesto (orden de ejecución)

| Fase | Alcance mínimo | Archivos principales | Pruebas nuevas | Riesgo |
|---|---|---|---|---|
| **1. Personajes y animaciones** | Rig articulado compartido (esqueleto + mallas humanas + ropa/equipo), animaciones idle/walk/run/sprint/jump/aim/fire/reload/hit/die; integración jugador (FPS viewmodel + TPS) y NPC (muñeco completo, muerte) | Nuevas escenas `assets/characters/*` o `scenes/characters/*`, `scripts/player/character_rig.gd`, `npc_controller.gd`, `player_controller.gd`, `main.tscn` | `test_characters_rig.gd`: huesos, mallas, estado→animación, no cápsulas visibles | Alto (visual); mitigar con incremental y capturas |
| **2. Cámara y apuntado** | Retícula dinámica, ADS suave con pose, retroceso perceptible, resolutor cámara→objetivo + cañón→objetivo (`Muzzle`), TPS/FPS coherentes, cámara TPS solo contra mundo | `hud.gd`, `weapon_base.gd`, `weapon_manager.gd`, `player_controller.gd`, `weapon_data.gd` | `test_aim_camera.gd`: centrado, lateral, distancias, obstáculo, NPC móvil, FPS/TPS, ADS vs cadera, pared bloquea cañón | Medio |
| **3. Salud, combate e interfaz** | Barra de salud billboard por NPC (desde `HealthComponent`), hitmarker, confirmación de baja, feedback de daño, HUD limpio (salud/munición/arma/recarga/retícula/protección/marcador), flash/tracer NPC | `hud.gd`, `npc_controller.gd`, `weapon_base.gd`, `main.tscn` | `test_health_bars_hud.gd`: barra = salud real, color/estado, ocultar por distancia, muerte, hitmarker, daño recibido | Medio |
| **4. Armas y combate** | Modelos de arma (segmentados/GLB), viewmodel FPS y anclaje TPS, animaciones de arma, `automatic` real, perdigones escopeta, retroceso/dispersión por arma, muzzle flash/tracer/impactos por superficie, recarga/cambio visibles; daño coherente con arma | `weapon_base.gd`, `weapon_data.gd`, `weapon_manager.gd`, `player_controller.gd`, `npc_controller.gd` | `test_combat_weapons.gd`: semiauto vs auto, escopeta, daño por arma/rango, Muzzle, recarga/cambio animados | Medio-Alto |
| **5. Vehículo y conducción** | Aceleración progresiva, freno, marcha atrás con umbral, dirección suavizada y limitada por velocidad, agarre/deslizamiento, suspensión/inclinación, ruedas animadas, cámara con colisión y FOV, salida con hueco, motor/colisión audio, sincronizar jugador en coche | `military_vehicle.gd`, `player_controller.gd`, `audio_manager.gd`, `sfx_bank.gd` | `test_vehicle_driving.gd`: aceleración, freno, reversa, giro lento/rápido, colisión, entrada/salida, cámara, estabilidad sin vuelco | Alto |
| **6. Entorno y calidad visual** | Materiales PBR/texturas (asfalto, acera, fachadas, ventanas/puertas), edificios con identidad, señalización, iluminación/niebla/sombras, props urbanos, vegetación, decoración; materiales compartidos | `district_generator.gd`, `assets/textures/*`, `assets/meshes/*`, `main.tscn` | `test_environment_visual.gd` (estructura, materiales compartidos, `get_street_path` intacto) + medición FPS | Medio |
| **7. IA y balance** | Búsqueda tras perder LOS, último punto visto, reacción a impactos, cobertura básica si viable, dificultad configurable, daño/precisión/agresividad ajustados, tiempo razonable para armarse, sin spawn-kill (P0 ya), vehículo bloquea balas NPC | `npc_controller.gd`, `match_manager.gd`, `game_bootstrap.gd`, `weapon_spawner.gd`, `npc_spawner.gd` | Ampliar `test_alpha_gameplay`/nuevo `test_ai_balance.gd` | Medio |
| **8. Optimización** | Cache de variantes de audio, medición FPS reproducible (sin input y en combate), reducción de nodos/materiales, LOD/sombras, `MultiMesh` si aplica; antes/después | `sfx_bank.gd`, `district_generator.gd`, `hud.gd`, escenas | Script de medición + informe de FPS | Bajo-Medio |
| **9. Pruebas y aceptación** | Todas las suites + nuevas; prueba gráfica obligatoria de 12 pasos (recoger arma, apuntar, disparar, barra, matar, recibir daño, conducir, frenar/girar/salir); re-exportar Windows; comprobar que el launcher usa el exe nuevo (hash/fecha/tamaño); informe final `ALPHA_1_1_VISUAL_GAMEPLAY_REPORT.md` con PASS/FAIL/BLOCKED/NOT TESTED por criterio | `docs/reports/ALPHA_1_1_VISUAL_GAMEPLAY_REPORT.md`, evidencia, `dist/` | Verificación completa | Medio |

**Regla de trabajo:** cada fase se cierra con sus pruebas en verde, captura visual cuando aplique, informe/commit propio y sin arrastrar regresiones a las siguientes. Si una fase falla o queda a medias, se corrige antes de avanzar.

## 6. Decisiones pendientes antes de Fase 1

1. **Fuente de los personajes:** glTF CC0 con esqueleto y animaciones (preferido si la licencia es verificable y el estilo encaja) o rig humano procedural articulado por código como provisional documentado. En ambos casos: cabeza con rostro, torso, brazos/manos, piernas/pies, ropa/equipamiento y proporciones humanas.
2. **Alcance de agacharse:** solo si el rig y la colisión lo permiten sin romper el movimiento actual.
3. **Armas:** modelos procedurales segmentados vs glTF CC0; en ambos casos con `Muzzle` real.
4. **Vehículo:** mantener `RigidBody3D` con bloqueo X/Z y añadir suspensión/inclinación visual-funcional (recomendado para estabilidad en R7 M440) frente a física de ruedas completa (raycasts de suspensión).
5. **Dificultad configurable:** exponer `@export`/constantes en `MatchManager` o nuevo `DifficultyConfig` sin romper el arranque de `GameBootstrap`.
