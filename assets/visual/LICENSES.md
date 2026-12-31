# Assets visuales 3D — procedencia y licencias

Todos los modelos de `assets/visual/` son **CC0 1.0 Universal (dominio público)**.
No se ha usado ningún recurso de Rockstar Games ni de terceros con licencia
restrictiva.

## Origen

Los `.glb` se descargaron del repositorio que empaqueta los packs originales:

- Repositorio: <https://github.com/Touhid-HZ/shooter-asset-library>
- URL base de descarga: `https://raw.githubusercontent.com/Touhid-HZ/shooter-asset-library/main/`
- Inventario de referencia: `assets/manifest.json` del mismo repositorio.

Los packs originales pertenecen a **Quaternius** (<https://quaternius.com>) y
**Kenney** (<https://kenney.nl>), ambos publicados bajo CC0 1.0 Universal.

## Inventario

| Archivo local | Ruta en el repositorio de origen | Pack original | Autor | Licencia |
|---|---|---|---|---|
| `weapons/q-guns50-pistol-1.glb` | `assets/weapons/q-guns50-pistol-1.glb` | Quaternius 50-lowpoly-guns | Quaternius | CC0 |
| `weapons/q-guns50-assaultrifle2-1.glb` | `assets/weapons/q-guns50-assaultrifle2-1.glb` | Quaternius 50-lowpoly-guns | Quaternius | CC0 |
| `weapons/q-guns50-shotgun-1.glb` | `assets/weapons/q-guns50-shotgun-1.glb` | Quaternius 50-lowpoly-guns | Quaternius | CC0 |
| `ammo/k-weapon-ammo-uzi.glb` | `assets/weapons/k-weapon-ammo-uzi.glb` | Kenney weapon | Kenney | CC0 |
| `ammo/k-weapon-ammo-machinegun.glb` | `assets/weapons/k-weapon-ammo-machinegun.glb` | Kenney weapon | Kenney | CC0 |
| `ammo/k-weapon-ammo-shotgun.glb` | `assets/weapons/k-weapon-ammo-shotgun.glb` | Kenney weapon | Kenney | CC0 |
| `medical/q-scifi-ess-prop-healthpack.glb` | `assets/sci-fi/q-scifi-ess-prop-healthpack.glb` | Quaternius sci-fi-essentials-kit | Quaternius | CC0 |
| `vehicles/q-cars-suv.glb` | `assets/vehicles/q-cars-suv.glb` | Quaternius lowpoly-cars | Quaternius | CC0 |
| `buildings/q-downtown-building-large-2.glb` | `assets/buildings/q-downtown-building-large-2.glb` | Quaternius downtowncitymegakit | Quaternius | CC0 |
| `buildings/q-downtown-building-medium-2-001.glb` | `assets/buildings/q-downtown-building-medium-2-001.glb` | Quaternius downtowncitymegakit | Quaternius | CC0 |
| `buildings/q-downtown-building-small-1.glb` | `assets/buildings/q-downtown-building-small-1.glb` | Quaternius downtowncitymegakit | Quaternius | CC0 |
| `buildings/q-street-streetlight-single.glb` | `assets/buildings/q-street-streetlight-single.glb` | Quaternius lowpoly-modular-street | Quaternius | CC0 |
| `buildings/q-downtown-prop-planter-single.glb` | `assets/buildings/q-downtown-prop-planter-single.glb` | Quaternius downtowncitymegakit | Quaternius | CC0 |
| `buildings/q-downtown-prop-acunit.glb` | `assets/buildings/q-downtown-prop-acunit.glb` | Quaternius downtowncitymegakit | Quaternius | CC0 |

Cada `.glb` tiene su `.import` generado por Godot 4.8; los recursos importados
viven en `.godot/imported/` (ignorado por git) y se empaquetan en el `.pck` al
exportar.

## Modificaciones en el juego

Los archivos `.glb` originales **no se han editado**. Los ajustes visuales se
hacen en tiempo de ejecución desde `systems/visuals/visual_assets.gd`:

- Armas y munición: se sustituyen los materiales planos por un acabado PBR
  (polímero, acero, acero pavonado y madera) y se escalan/orientan para
  viewmodels y pickups.
- SUV: la carrocería (`White`) se tiñe de verde oliva militar, las molduras
  (`Grey`) de verde oscuro y los cristales (`Windows`) de gris azulado; faros
  y pilotos conservan su material original.
- Edificios y atrezo: se usan tal cual, escalados y rotados para encajar en la
  huella de colisión de cada manzana.

## Licencia de los packs

CC0 1.0 Universal: <https://creativecommons.org/publicdomain/zero/1.0/>
