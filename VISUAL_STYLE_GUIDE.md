# Guía de estilo visual — GTA3-PILOT (Visual Realism Upgrade 0.1)

Documento descriptivo del estilo **realmente implementado** en el juego. No es
una propuesta: cada regla corresponde a código versionado en la rama
`feat/visual-realism-upgrade-0.1`.

## 1. Identidad

- **Realismo estilizado low-poly con materiales PBR**: modelos CC0 de Quaternius
  y Kenney (siluetas limpias, colores planos con metálico/rugosidad) y edificios
  con texturas PBR de 512×512 incrustadas.
- **Nada de primitivas sustitutas** para personas, armas, munición, botiquín,
  vehículo o edificios: todos los elementos visibles de juego son GLB propios o
  del rig humanoide de Alpha 1.1. Las cajas solo se mantienen como *colliders*
  invisibles y como respaldo defensivo si faltara un GLB versionado.
- **Paleta**: asfalto azul-gris oscuro, acera gris claro, línea de carril ocre
  (`0.82, 0.74, 0.30`), ladrillo rojizo y molduras crema de los edificios,
  farolas verde bosque, vehículo verde oliva militar y armas en polímero negro,
  acero y madera.

## 2. Personas

- Jugador y NPC usan `CharacterRig` (Quaternius Universal Base Characters +
  Modular Outfits + animaciones UAL1), ya presente en Alpha 1.1.
- El jugador se ve en primera persona (sin rig) y en tercera persona con su
  rig; el viewmodel de arma solo se muestra en primera persona.
- Al aparecer, el jugador mira hacia el interior del distrito (`yaw = -2.35`).

## 3. Armas y viewmodels

- Un GLB por arma (`pistol`, `rifle`, `shotgun`) con orientación de cañón +X en
  el modelo original.
- En primera persona el arma se coloca en `Viewmodel` bajo `WeaponBase`:
  `rotation.y = 96°`, posición `(0.23, -0.18, -0.38)` relativa a la cámara y
  longitud aparente 0.28 m (pistola), 0.66 m (rifle) y 0.62 m (escopeta).
- Materiales PBR aplicados por nombre de malla:
  - polímero `Color(0.12, 0.13, 0.14)`, metallic 0.2, roughness 0.5;
  - acero `Color(0.42, 0.44, 0.47)`, metallic 0.8, roughness 0.32;
  - acero pavonado `Color(0.21, 0.23, 0.26)`, metallic 0.7, roughness 0.4;
  - madera `Color(0.36, 0.22, 0.12)`, metallic 0.0, roughness 0.55.
- El fogonazo y su luz se recolocan en la boca del cañón calculada desde el
  AABB del modelo y la escala.

## 4. Pickups

- **Arma**: GLB del arma centrado, inclinado 16° sobre su eje, 0.62 m
  (pistola) o 1.0 m (rifle/escopeta), con el acabado PBR de armas.
- **Munición**: 5 cartuchos reales del modelo Kenney que corresponda
  (`9mm` → uzi, `556` → machinegun, `12ga` → shotgun), escala 3.0–3.4.
- **Médico**: healthpack Quaternius a escala 1.15.
- Todos llevan un anillo emisivo sin sombra a `y = -0.34` como marcador de
  recogida: dorado para armas, amarillo para munición y rojo suave para médico.
- El giro y el bamboleo se aplican al nodo `PickupVisual`; el `Area3D`, el
  radio de 0.6 m y el `payload` no cambian.

## 5. Vehículo

- SUV CC0 de Quaternius (2.11 × 1.53 × 4.21 m), girado 180° para mirar hacia
  delante del `RigidBody3D` y elevado 2 cm.
- Carrocería `White` → verde oliva `Color(0.27, 0.32, 0.20)` (metallic 0.35,
  roughness 0.5); `Grey` → `Color(0.17, 0.19, 0.15)`; `Windows` →
  `Color(0.05, 0.08, 0.11)` (metallic 0.4, roughness 0.15).
- La caja de colisión (2.2 × 1.2 × 4.2 m) y la física no se tocan.

## 6. Distrito

- 5×5 manzanas, calles de 6 m y acera de 12 × 12 m; la capa visual de cada
  edificio es hija del `StaticBody3D` original y respeta su huella y altura.
- Variantes por número de plantas: `large-2` (≥5 plantas), `medium-2-001`
  (3–4) y `small-1` (2). El cuerpo físico y el nombre `Block_x_y_Building` se
  conservan.
- Las fachadas detalladas se orientan hacia el lado `-X/-Z` (el lado por el
  que aparece el jugador): `large-2` a 270° (sus caras +Z y -X pasan a -X y
  -Z); `medium`/`small` alternan 180° y 270° según la manzana.
- Atrezo sin colisión en `StreetDecor`: 2 farolas por manzana (escala 5.5),
  1 jardinera en manzanas con par `(col + row)` (escala 0.55) y 1 equipo de
  aire acondicionado en cada azotea (escala 2.4).
- Líneas discontinuas de carril en un único `MultiMeshInstance3D` (sin sombra).
- Iluminación y entorno sin cambios: `WorldEnvironment` existente, sol con
  sombras y tonemapping filmic de `main.tscn`.

## 7. Rendimiento y legibilidad

- Referencia: AMD Radeon R7 M440, 1280×720, Forward+ (Vulkan). La medición final
  está en `docs/reports/evidence/alpha1_1/visual_3d/fps_log.txt` (~42–48 FPS de
  media en las vistas medidas con VSync desactivado).
- Los edificios reutilizan escenas cargadas una vez; las mallas y materiales se
  comparten entre instancias. Las armas duplican materiales por instancia para
  poder teñirlos sin afectar al resto.
- Los marcadores de pickup y las líneas de carril no proyectan sombra.

## 8. Límites conocidos

- Los modelos de edificio tienen fachadas detalladas solo en una o dos caras;
  las caras traseras muestran ladrillo/molduras sin ventanas.
- El rig del jugador no sostiene el arma en tercera persona; por eso el
  viewmodel se oculta en ese modo.
- No hay LOD ni oclusión: la vista panorámica con las 25 manzanas visibles es la
  situación más costosa.
