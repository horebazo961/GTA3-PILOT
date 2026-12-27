# INFORME FASE 1 — SISTEMA DE ARMAS, INVENTARIO Y ARQUITECTURA MULTIJUGADOR

**Proyecto:** GTA3-PILOT · **Motor:** Godot 4.8 · **Lenguaje:** GDScript
**Rama:** `feat/weapons-inventory` (creada desde `6f23d7c` según §3 de la orden)
**Fecha:** 2026-12-26 · **Responsable de implementación:** OpenCode

---

## 1. Arquitectura implementada

Tres capas separadas, sin APIs inventadas y con un único punto de validación:

```
Entrada (player_controller)  ──request_*──►  WeaponManager (AUTORIDAD)  ──►  WeaponBase (runtime del arma)
       │                                          │                               │
       │                                          ├──► Ammunition (reservas)      ├──► raycast hitscan
       │                                          ├──► HealthComponent (salud)     └──► SfxBank (feedback)
       │                                          └──► items (médicos/reservados)
       │
       ├──► InteractionDetector (Area3D, capa 5) ──► PickupInteraction ──► request_pickup
       └──► InventoryUI (tecla E) ──► request_equip/use/unequip

WeaponSpawner (Fase B)  ──genera──►  PickupInteraction en calles del distrito (semilla 777)
DamageSystem  ──aplica daño sobre──►  HealthComponent (independiente del modelo visual)
```

- **Single writer:** todo el estado de combate/inventario vive en `WeaponManager`; ni el HUD, ni el inventario, ni el jugador modifican datos directamente.
- **Deny-by-default:** cada `request_*` valida antes de aplicar (arma desconocida, ya poseída, munición inválida, límite de botiquines, cargador vacío, recarga en curso, cadencia).
- **Sin duplicados:** recoger un pickup ya recogido o un arma ya poseída se rechaza (`already_owned`).

## 2. Archivos creados

| Fichero | Rol |
|---|---|
| `systems/combat/weapon_data.gd` | Datos independientes por arma + registro estático (Pistola 9mm, Rifle 5.56, Escopeta 12ga) |
| `systems/combat/weapon_base.gd` | Instancia equipada: cadencia, cargador, cono de dispersión, retroceso, recarga, flash/tracer/sonido |
| `systems/combat/weapon_manager.gd` | **Autoridad lógica**: inventario, equipar/cambiar/desequipar, API `request_*` (futuras RPC) |
| `systems/combat/weapon_spawner.gd` | Distribución en calles del distrito: semilla reproducible, separación mínima, respawn configurable, puntos manuales |
| `systems/combat/ammunition.gd` | Reservas por tipo (`9mm`, `556`, `12ga`) con validación |
| `systems/combat/damage_system.gd` | Daño independiente del modelo visual (busca `HealthComponent` por hijo/grupo) |
| `systems/combat/health_component.gd` | Salud, curación con tope, muerte/respawn (interfaz compartida jugador/futuros NPC) |
| `systems/combat/pickup_interaction.gd` | Pickup en mundo: detección por capa 5, recogida vía manager, reaparición |
| `systems/combat/sfx_bank.gd` | **SFX originales generados en memoria** (PCM16): disparo, vacío, recarga, recogida, curación, daño |
| `systems/ui/inventory_ui.gd` | Inventario (tecla E): 5 categorías, botones que llaman a `request_*`, rebuild diferido |
| `tests/test_weapons_inventory.gd` | Suite automatizada headless de los 14 puntos del §10 + contrato §9 |

## 3. Archivos modificados (aditivo, sin eliminar funcionalidad)

| Fichero | Cambio |
|---|---|
| `project.godot` | +7 acciones: `fire` (Ratón I), `aim` (Ratón D), `reload` (R), `pickup` (F), `weapon_1/2/3` (1/2/3). La acción existente `interact` (E, antes sin cablear) abre/cierra el inventario según §6. **No se borró ninguna acción.** |
| `scenes/main.tscn` | Nodos nuevos: `WeaponSpawner` (hijo de Main), `WeaponManager` + `Health` (bajo Player), `InventoryUI` (grupo `inventory_ui`, layer 10). Nodos existentes intactos |
| `scripts/player/player_controller.gd` | Integración aditiva: setup del manager, detector de interacción, E/F/R/1-2-3, disparo semiautomático/automático, ADS, retroceso, sonido de daño, muerte→respawn. **Movimiento, cámara, Esc, salto, sprint y respawn por caída intactos** |
| `scripts/core/hud.gd` | +barra de salud, arma/cargador/reserva, estado de recarga, indicador `[F] Recoger`, resumen de inventario. **La línea de depuración original intacta** |

No se tocó: `district_generator.gd`, `.paeh/**`, `.opencode/**`, `opencode.jsonc`, documentos PAEH (§3.6 protección cumplida).

## 4. Funcionamiento (decisiones de diseño documentadas)

- **Jugador desarmado al inicio** → primera recogida auto-equipa; las siguientes requieren equipar (Fase C).
- **Arma encontrada con cargador lleno; reserva 0** → obliga a recoger munición para recargar.
- **Teclas:** E = inventario (§6) · F = recoger (`pickup`) · R = recargar · Click = disparar (mantener = automático con rifle) · Ratón D = apuntar (ADS reduce FOV y dispersión) · 1/2/3 = cambio rápido.
- **Muerte → respawn en `SPAWN_POSITION` con salud restaurada; el inventario se conserva** (decisión reversible).
- **Reaparición de pickups:** arma 45 s, munición 25 s, botiquín 60 s (configurable por nodo).
- **Sin assets de terceros:** mallas de arma/pickups procedurales, SFX sintetizados originales, `animations`/`sounds` en `WeaponData` quedan reservados.

## 5. Pruebas ejecutadas y resultados

### 5.1 Suite automatizada (§10) — `tests/test_weapons_inventory.gd`

Ejecución: `Godot_v4.8-stable_win64.exe --headless --path . --script res://tests/test_weapons_inventory.gd`
**Resultado: 41/41 PASS, exit 0, 0 SCRIPT ERROR, 0 ERROR, 0 WARNING — VERIFIED**

| §10 | Prueba | Resultado |
|---|---|---|
| 1 | Empieza desarmado (`T01`) | VERIFIED |
| 2 | Armas aparecen en el distrito — 3 armas + 6 munición + 4 botiquines = 13 (`T02`) | VERIFIED |
| 3 | Se pueden recoger (`T03`) | VERIFIED |
| 4 | Se añaden al inventario (`T04`) | VERIFIED |
| 5 | Equipar/desequipar (`T05a-c`) | VERIFIED |
| 6 | Cambiar de arma + slots 1/2/3 (`T06a-d`) | VERIFIED |
| 7 | Munición consume + bloqueo por cadencia (`T07a-b`) | VERIFIED |
| 8 | Recarga: sin reserva falla, con reserva llena, vacío bloqueado, 12/28 tras recargar (`T08a-g`) | VERIFIED |
| 9 | Daño aplicado (directo + vía colisionador con hijo `Health`) (`T09a-b`) | VERIFIED |
| 10 | Botiquines curan con tope y se bloquean a salud llena (`T10a-d`) | VERIFIED |
| 11 | Sin duplicados: pickup recogido falla, arma poseída rechazada, reaparece y sigue sin duplicar (`T11a-e`) | VERIFIED |
| 12 | Posiciones válidas: y>0, en calzada, fuera de manzanas, separación ≥7 m (`T12`) | VERIFIED |
| 13 | Distrito ≥50 nodos, `on_floor`, movimiento W 3.0→-2.5 (Δz 3.15 m), sin caída (`T13a-d`) | VERIFIED |
| 14 | Interfaz: E abre/cierra inventario por pipeline real de input + datos reales (`T14a-c`) | VERIFIED |
| §9 | Contrato `request_*` completo (`T15`) | VERIFIED |

**Honestidad de pruebas (§10):** T14 son pruebas funcionales de lógica + entrada programática (`Input.parse_input_event`), no estáticas. La verificación **visual** del HUD y del panel se hizo con capturas del ejecutable real (§5.2).

### 5.2 Ejecutable real (re-export obligatorio tras cambios de escena)

- `--export-debug "Default"` → **exit 0** (exe 93,88 MB, `.pck` 82 KB, 26/12 18:57, caché limpiada).
- Consola 10 s: `[DistrictGenerator] Generated 5x5 blocks (seed=42)` · `[WeaponSpawner] 13 pickups (seed=777)` · `Player _ready (3.0,1.2,3.0)` · `on_floor=true` · **stderr vacío — VERIFIED**.
- Captura de ventana (AMD Radeon R7 M440, Vulkan Forward+): distrito renderizando + HUD completo (barra `100/100`, `Armas 0`, `Desarmado`, línea original intacta) — **VERIFIED**.
- Teclado real: W mantenido 1.2 s → `pos` de z=3.0 a z=-2.5 (≈4.5 m/s, velocidad exacta de caminar) — **VERIFIED**.
- Inventario en el ejecutable: panel `INVENTARIO` visible con las 5 categorías y HUD atenuado — **VERIFIED (captura)**. Cierre con E: **VERIFIED en headless (T14b)** y consistente con la captura de vuelta a línea base; la captura del ciclo completo en el ejecutable quedó **NOT TESTED visualmente** porque `PrintWindow` sobre Vulkan pierde de forma intermitente la capa de UI (limitación de la herramienta de captura, no del juego).

### 5.3 Regresiones

- Movimiento, cámara, salto, sprint, Esc, respawn por caída: **sin cambios de código y VERIFIED** en pruebas (T13) y en ejecutable.
- Distrito procedural: sin cambios de archivo, regenera idéntico (seed 42).

## 6. Rendimiento (§11 — AMD Radeon R7 M440)

- Verificado ejecutando en la GPU objetivo (captura Vulkan Forward+).
- 13 pickups con materiales compartidos por tipo; `_process` de pickups = 1 sin() + rotación por nodo (despreciable).
- **Sin raycasts por frame:** raycast solo al disparar; detección de pickups por overlap de `Area3D` (sin `update` por frame en el jugador).
- Temporizadores O(1) (cadencia/recarga por delta); HUD actualiza por señales, no por frame; rebuild del inventario diferido y solo en cambios.
- Viewmodel/flash/tracer reutilizados (sin asignaciones por disparo salvo el `ImmediateMesh` del tracer).

## 7. Compatibilidad multijugador (§9 — documentado, sin red)

Primera versión: misma separación lógica sin conexión. Componentes que deberán convertirse en **autoridad del servidor**:

| Componente | Hoy (local) | Futuro servidor |
|---|---|---|
| `WeaponManager.request_pickup/equip/switch/fire/reload/use_item/unequip` | Valida y aplica en cliente | **RPC de cliente→servidor**: el servidor valida el payload y aplica; el cliente solo recibe estado |
| `Ammunition` (reservas) | Estado local | Estado del servidor; el cliente solo muestra réplicas |
| `HealthComponent` (salud, muerte) | Local | Solo el servidor aplica daño/curación (vía `DamageSystem` resuelto en servidor) |
| `DamageSystem` | Raycast en cliente | Resultado de disparo validado en servidor (posición/origen/arma según registro) |
| `magazines`/`owned` (inventario) | Local | Inventario del servidor; `request_*` son las únicas mutaciones |
| `WeaponSpawner` (estado de pickups, respawn) | Local | Simulación del servidor; `request_pickup` solo pide |
| Cámara, viewmodel, HUD, inventario UI, input | Cliente | **Se quedan en cliente** (sin sincronización innecesaria) |

Ningún cliente podrá fijar su propia salud, munición, armas ni eliminaciones: todo pasa por `request_*` (único seam, hoy local; mañana RPC).

## 8. Errores pendientes y limitaciones

**Errores pendientes:** ninguno bloqueante. Suite 41/41, export 0, ejecución sin errores.

**Limitaciones conocidas:**
1. **Sin NPC/enemigos aún (PvE):** el daño se verifica contra salud del jugador y un objetivo de prueba; no hay fuentes de daño enemigas en el mundo (esperado: PvE es una fase posterior).
2. **Sin assets de audio/modelos:** SFX procedural original y mallas de caja; `animations`/`sounds` de `WeaponData` reservados.
3. **Solo hitscan:** `projectile_type` soporta `PROJECTILE` pero las 3 armas usan `HITSCAN`.
4. **Categorías `consumable` y `special`** existen diferenciadas pero vacías (reservadas).
5. **Cambio de arma sin animación** (swap instantáneo).
6. **Captura de UI en Vulkan:** `PrintWindow` pierde intermitentemente la capa de UI; no afecta al juego.
7. `test_syntax.py` (cp1252/emoji) sigue **FAILED** — fuera de alcance, requiere autorización.
8. **`[DEBUG]` en `player_controller.gd`** se mantienen a propósito (backlog de release, §3 no permite limpieza sin petición).

## 9. Estado Git — publicado con autorización (2026-12-26)

El responsable autorizó la publicación en GitHub ("Actualiza en la repo de GitHub también"). Estado final:

- **Rama:** `feat/weapons-inventory` sobre `6f23d7c` (creación de rama según §3). Commits en la rama:
  1. `ac226b1` — `feat(paeh)`: adaptador OpenCode PAEH (trabajo previo pendiente, commiteado separado de esta fase para no mezclar).
  2. `79ba3f3` — `chore(godot)`: uid generado de `district_generator.gd`.
  3. Commit de esta Fase 1: `systems/`, `tests/`, `project.godot`, `scenes/main.tscn`, `scripts/core/hud.gd`, `scripts/player/player_controller.gd` y este informe (ver `git log`).
- **Empujado a `origin` (github.com/horebazo961/GTA3-PILOT):** la rama `feat/weapons-inventory` completa, y `main` en fast-forward de `bfec679` a `6f23d7c` (los commits del distrito que ya existían en la remota `feat/urban-district-generator`).
- **No se hizo merge de la rama en `main`** — pendiente de decisión del responsable (un fast-forward no crearía commit).
- **Puerta final antes del push:** suite re-ejecutada → 41/41 PASS, exit 0, 0 SCRIPT ERROR. Escaneo de secretos en los ficheros a publicar: sin coincidencias.
- **Excluido:** `docs/reports/INFORME_AUDITORIA_PAEH.1.md` (orden de auditoría de "PAEH Core" para la rama `feat/core-hardening` de otro proyecto; ajena a este repo, se conserva local sin trackear).

## 10. Cómo jugar la versión nueva

1. `dist\GTA3-PILOT.exe` (re-exportado tras esta fase; **re-exportar de nuevo tras cualquier cambio de escena** porque `dist/` está en `.gitignore`).
2. Recorre las calles: pickups de arma (ámbar), munición (oliva) y botiquines (rojo). **F** recoger · **E** inventario · **R** recargar · **1/2/3** cambiar · click disparar · ratón D apuntar.
