# INFORME FASE 2.1 — SISTEMA DE AUDIO PROFESIONAL

**Proyecto:** GTA3-PILOT · Godot 4.8 · Rama `feat/playable-alpha-1`

## Resumen

- SfxBank ampliado: identidad por arma (pistola/rifle/escopeta), recargas, impactos, variaciones
- AudioManager: buses Weapons/Impacts/Environment/UI/Vehicles, pool 2D/3D, espacial
- API legacy (`get_stream`, kinds shot/dry/reload) intacta
- Recursos: 100% sinteticos originales PCM16

## Kinds

shot, shot_pistol, shot_rifle, shot_shotgun, dry, dry_fire, reload_*, impact_concrete/metal/wood/soft, pickup, heal, hurt, equip

## Archivos

- systems/combat/sfx_bank.gd
- systems/combat/audio_manager.gd
- cableado en weapon_base, weapon_manager, player_controller
- tests/test_audio_phase21.gd

## Estado

IMPLEMENTED / NOT TESTED en GPU objetivo (playtest humano pendiente)
