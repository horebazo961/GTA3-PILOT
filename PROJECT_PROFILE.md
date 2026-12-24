# PROJECT PROFILE — GTA3-PILOT

**ID:** gta3-pilot  
**Name:** GTA3-PILOT  
**Status:** active  
**Managed by:** PAEH Core (Context Engine schema 1.0)

## Goal

Develop an **original** 3D urban open-world game inspired by the *experience* of Grand Theft Auto III, using PAEH for engineering context, verification and learning.

## Hard constraints

- No Rockstar proprietary code, models, textures, music, maps or assets.
- No reuse of WWII Combat / PVE requirements or assets.
- Independent repository from PAEH Core and from PVE.
- Original content only.

## Repository location

**Local:** `/home/workdir/artifacts/GTA3-PILOT`  
**Git:** branch `main`, commit `1a4d18b`  
**Remote:** not configured (create on GitHub and `git remote add origin <url>` when ready)

## Engine

| Field | Value | Classification |
|-------|--------|----------------|
| Engine | Godot | VERIFIED |
| Version | 4.3+ (Forward Plus) | VERIFIED |
| Main scene | `res://scenes/main.tscn` | VERIFIED |
| Playable foundation | Walk + look + jump on test ground | VERIFIED (source; run in Godot editor) |

## Related projects (independent)

| Project | Path | Relation |
|---------|------|----------|
| PAEH Core | `artifacts/PAEH_CORE_v0.3` | Harness only |
| PVE | `artifacts/PVE` | Different product |

## PAEH state

`.paeh/state.json`
