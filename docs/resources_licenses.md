# Recursos externos y licencias — GTA3-PILOT

Inventario de los recursos de terceros usados por el juego. Todos son **CC0 1.0
Universal** (dominio público). No hay recursos de Rockstar Games.

## 1. Personajes y animaciones (existentes en `main`, Alpha 1.1)

| Recurso | Ruta local | Autor | Licencia | Origen |
|---|---|---|---|---|
| Universal Base Characters | `assets/characters/quaternius/source/base/` | Quaternius | CC0 1.0 | Quaternius |
| Modular Character Outfits (Fantasy) | `assets/characters/quaternius/source/outfit/` | Quaternius | CC0 1.0 | Quaternius |
| Peinados | `assets/characters/quaternius/source/hair/` | Quaternius | CC0 1.0 | Quaternius |
| Universal Animation Library (UAL1) | `assets/animations/quaternius/UAL1_Standard.glb` | Quaternius | CC0 1.0 | Quaternius |
| Rigs combinados usados en juego | `assets/characters/quaternius/characters/` | Quaternius | CC0 1.0 | Generados con `tools/merge_quaternius_characters.py` |

Los textos de licencia originales están en
`assets/characters/quaternius/licenses/` y
`assets/animations/quaternius/LICENSE_UniversalAnimationLibrary.txt`.

## 2. Assets visuales 3D (Visual Realism Upgrade 0.1)

Proceden de <https://github.com/Touhid-HZ/shooter-asset-library>, que empaqueta
packs CC0 de Quaternius y Kenney. El inventario completo archivo por archivo,
con ruta de origen y pack, está en
[`assets/visual/LICENSES.md`](../assets/visual/LICENSES.md).

| Uso en juego | Archivos | Pack | Autor | Licencia |
|---|---|---|---|---|
| Viewmodel y pickup de pistola / rifle / escopeta | `assets/visual/weapons/q-guns50-*.glb` | Quaternius 50-lowpoly-guns | Quaternius | CC0 |
| Pickups de munición 9mm / 5.56 / 12ga | `assets/visual/ammo/k-weapon-ammo-*.glb` | Kenney weapon | Kenney | CC0 |
| Pickup de botiquín | `assets/visual/medical/q-scifi-ess-prop-healthpack.glb` | Quaternius sci-fi-essentials-kit | Quaternius | CC0 |
| Vehículo militar | `assets/visual/vehicles/q-cars-suv.glb` | Quaternius lowpoly-cars | Quaternius | CC0 |
| Edificios del distrito | `assets/visual/buildings/q-downtown-building-*.glb` | Quaternius downtowncitymegakit | Quaternius | CC0 |
| Farolas, jardineras y equipos de aire | `assets/visual/buildings/` | Quaternius lowpoly-modular-street / downtowncitymegakit | Quaternius | CC0 |

Los `.glb` no se han modificado en disco; los acabados PBR y tintes se aplican
en tiempo de ejecución (`systems/visuals/visual_assets.gd`).

## 3. Audio

Los efectos de sonido son procedurales y propios del proyecto
(`systems/combat/audio_manager.gd`); no hay muestras de terceros.

## 4. Herramientas

- Godot Engine 4.8 (MIT) — motor y exportación Windows.
