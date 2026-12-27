# Universal Animation Library (UAL1) — Quaternius (CC0 1.0)

- Origen: https://quaternius.itch.io/universal-animation-library (version Standard gratuita).
- Fecha de descarga: 2026-12-27.
- Archivo original: `Universal Animation Library[Standard].zip` (15 904 933 bytes,
  SHA-256 `CC73FC4E495B82958207316596317A3F40B9FA38065BDE1027937452DA537724`).
- Archivo usado: `Universal Animation Library[Standard]/Unreal-Godot/UAL1_Standard.glb`
  (7,6 MB, se conserva sin modificar). Es la version **sin root motion**, con 43
  clips in-place; no se usa `UAL1_Standard_RM.glb`.
- Licencia: CC0 1.0 Universal, texto original en `LICENSE_UniversalAnimationLibrary.txt`.
- README original del autor en `README_UniversalAnimationLibrary.txt`.

## Uso en el juego

`CharacterRig` instancia una vez el GLB para extraer su `AnimationPlayer` y copia sus
`AnimationLibrary` a cada rig (jugador y NPC). Las pistas apuntan a
`Armature/Skeleton3D:<hueso>`, la misma ruta del esqueleto de los personajes
Quaternius, por lo que no hace falta retargeting.

Clips disponibles (43): A_TPose, Crouch_Fwd, Crouch_Idle, Dance, Death01, Driving,
Fixing_Kneeling, Hit_Chest, Hit_Head, Idle, Idle_Talking, Idle_Torch, Interact,
Jog_Fwd, Jump, Jump_Land, Jump_Start, PickUp_Table, Pistol_Aim_Down,
Pistol_Aim_Neutral, Pistol_Aim_Up, Pistol_Idle, Pistol_Reload, Pistol_Shoot,
Punch_Cross, Punch_Jab, Push, Roll, Sitting_Enter, Sitting_Exit, Sitting_Idle,
Sitting_Talking, Spell_Simple_Enter, Spell_Simple_Exit, Spell_Simple_Idle,
Spell_Simple_Shoot, Sprint, Swim_Fwd, Swim_Idle, Sword_Attack, Sword_Idle, Walk,
Walk_Formal.

En Fase 1 se usan: Idle, Walk, Jog_Fwd, Sprint, Jump, Jump_Land, Pistol_Idle,
Pistol_Aim_Neutral, Pistol_Shoot, Pistol_Reload, Hit_Chest y Death01. El resto
(Crouch_*, Roll, Driving, Interact, PickUp_Table, Hit_Head...) queda disponible para
las fases siguientes sin cambiar de fuente.

Nota: la version Standard no trae clips especificos de rifle/escopeta; el apuntado y
disparo de todas las armas reutiliza de momento la familia `Pistol_*`.
