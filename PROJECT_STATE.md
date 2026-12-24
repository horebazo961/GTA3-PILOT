# Project state — GTA3-PILOT

**Updated:** 2026-12-24

## Current objective

Foundation repo ready. Next: Phase 1 vertical slice (interactable + polish) when authorized.

## Stack and versions

- Godot 4.3+ / Forward Plus
- GDScript
- Jolt Physics
- PAEH Context Engine

## Architecture snapshot

- `scenes/main.tscn` — ground, blocks, player, HUD
- `scripts/player/player_controller.gd` — movement + mouse look
- `scripts/core/hud.gd` — debug overlay
- Reserved: camera/, world/, vehicle/, assets/*

## Working tree status

- Git `main` @ bootstrap commit
- Remote: none yet

## Known issues / risks

- Godot editor playtest not run in this sandbox
- Interact (E) mapped but not implemented
- No GitHub remote

## Next actions

1. Open in Godot 4.3+ and press F5
2. Create GitHub repo and push when desired
3. Phase 1: interactable + camera polish
4. Update PAEH state after verified milestones
