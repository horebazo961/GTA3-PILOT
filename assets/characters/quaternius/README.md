# Personajes Quaternius (CC0 1.0)

Recursos 3D de terceros usados por Alpha 1.1 (Fase 1). Todos son **CC0 1.0 Universal**
(dominio público) y se usan sin obligación de atribución; se documenta la procedencia
por trazabilidad.

## Packs de origen

Descargados el 2026-12-27 desde itch.io (versión Standard gratuita):

| Pack | URL | ZIP | Bytes | SHA-256 |
|---|---|---|---|---|
| Universal Base Characters [Standard] | https://quaternius.itch.io/universal-base-characters | `Universal Base Characters[Standard].zip` | 128 968 391 | `FDBF1804C90DFC1EA03E992BFF7DA2DFD1A79318E13270A660180F9308455F40` |
| Modular Character Outfits - Fantasy [Standard] | https://quaternius.itch.io/modular-character-outfits-fantasy | `Modular Character Outfits - Fantasy[Standard].zip` | 268 858 174 | `D7D1196601DDEADEDFB7288F8E5624C35AD1A7287FC68DE97C223B6E8CE2B926` |
| Universal Animation Library [Standard] | https://quaternius.itch.io/universal-animation-library | `Universal Animation Library[Standard].zip` | 15 904 933 | `CC73FC4E495B82958207316596317A3F40B9FA38065BDE1027937452DA537724` |

Licencias originales en `licenses/`. El paquete de animaciones se guarda en
`assets/animations/quaternius/`.

## Que se incluye

- `characters/survivor_male_ranger.gltf` (+ `.bin`): jugador. Cabeza Superhero Male +
  outfit Legacy `Male_Ranger` (capucha, peto, hombrera, brazales, cinturones, botas).
- `characters/bandit_male_peasant.gltf` (+ `.bin`): NPC. Cabeza Superhero Male +
  outfit Legacy `Male_Peasant` + pelo `Hair_SimpleParted`.
- `characters/bandit_female_peasant.gltf` (+ `.bin`): NPC. Cabeza Superhero Female +
  outfit Legacy `Female_Peasant` + pelo `Hair_Buns`.
- `textures/`: 24 mapas PBR (BaseColor, Normal, Roughness/ORM) compartidos.
- `source/`: glTF + bin originales sin modificar de los que salen los personajes
  (cabezas base, outfits Legacy, pelos), para poder regenerarlos sin los ZIP.
- `licenses/`: textos de licencia originales.

## Transformaciones aplicadas

Script reproducible: `tools/merge_quaternius_characters.py` (desde la raíz del repo:
`python tools/merge_quaternius_characters.py assets/characters/quaternius/source assets/characters/quaternius`).

1. **Fusion** de cabeza + outfit + pelo en un unico glTF con un solo esqueleto
   `Armature` de 65 huesos (el rig de los tres packs es identico y en el mismo orden).
2. **Recorte de la malla base**: de la malla `Superhero_*_FullBody` solo se conservan
   los triangulos con peso `Head + neck_01 > 0.5` (~2.800-3.000 triangulos por cabeza);
   el cuerpo lo aporta el outfit, evitando que la piel desnuda atraviese la ropa.
3. **Correccion de URIs**: el glTF `Godot - UE` del pack base referencia
   `T_Hair_1_Normal_png.png` y `T_Eye_Normal_png.png`, que no existen en el ZIP; se
   apuntan a `T_Hair_1_Normal.png` y `T_Eye_Normal.png`.
4. **Texturas**: mapas originales de 2048-4096 px reducidos a 1024 px con
   `ffmpeg -vf scale=1024:1024:flags=lanczos` (los ojos se mantienen a 256 px) para
   el presupuesto de VRAM de la Radeon R7 M440. No se modifican colores.
5. Se descartan atributos `COLOR_0/COLOR_1` de los outfits (vertex colors de Blender
   sin uso en el shader PBR) y se mantienen POSITION, NORMAL, TEXCOORD_0, JOINTS_0,
   WEIGHTS_0. Los outfits Legacy no tienen shape keys.
6. El pelo y las cejas se tiñen en tiempo de ejecucion a marron oscuro
   (`CharacterRig.HAIR_TINT`) porque la textura base es gris claro.
7. El nodo de malla de la cabeza se llama `Base_Head` (no `Head`): con el nombre
   duplicado, Godot renombraba el hueso `Head` a `Head_2` y las pistas de animacion
   UAL de la cabeza (`Armature/Skeleton3D:Head`) no se aplicaban.

## Rig y animaciones

- 65 huesos: `root`, `pelvis`, `spine_01..03`, `neck_01`, `Head`, claviculas, brazos,
  manos y dedos, piernas y pies. Fisica del cuerpo: capsula `CapsuleShape3D` aparte
  (el rig es puramente visual).
- Animaciones: `assets/animations/quaternius/UAL1_Standard.glb` (43 clips in-place,
  sin root motion), inyectadas en un `AnimationPlayer` por rig. Ver
  `assets/animations/quaternius/README.md`.
- Escala real: ~1,81 m (masculino) / ~1,77 m (femenino); origen en los pies; el nodo
  raiz del modelo se gira 180 grados porque el glTF mira a +Z y el juego usa -Z.
