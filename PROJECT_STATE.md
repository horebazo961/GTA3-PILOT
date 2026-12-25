# Project state — GTA3-PILOT

**Updated:** 2026-12-25

## Current objective

Urban district procedural stub integrated. Verify in Godot editor (F5) and re-export Windows build so the executable matches source.

## Stack and versions

- Godot 4.8 / Forward Plus
- GDScript
- Jolt Physics
- PAEH Context Engine

## Architecture snapshot

- `scenes/main.tscn` — environment, District generator, player, HUD
- `scripts/world/district_generator.gd` — 5×5 procedural blocks + streets (seeded)
- `scripts/player/player_controller.gd` — movement + mouse look + fall respawn
- `scripts/core/hud.gd` — debug overlay
- Reserved: camera/, vehicle/, assets/*

## Working tree status

- Branch: `feat/urban-district-generator`
- Prior issue: executable showed 2 blocks because **no district generator existed in the repo** (only BlockA/BlockB in main.tscn)

## Known issues / risks

- District is box-only prototype (no real assets, no streaming yet)
- Must re-export Windows executable after pull; old `dist/*.exe` will keep the 2-block scene
- Godot editor playtest required on the developer machine (not available in this CI sandbox)
- Interact (E) still mapped but not implemented

## Next actions

1. Pull branch / open in Godot 4.8 → F5
2. Confirm district of buildings + streets appears
3. Re-export Windows desktop template → replace old exe
4. Phase 1 remaining: interactable + camera polish
