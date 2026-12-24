# PROJECT PROFILE — GTA3-PILOT

**ID:** gta3-pilot  
**Name:** GTA3-PILOT  
**Status:** active (onboarding)  
**Managed by:** PAEH Core (Context Engine schema 1.0)

## Goal

Develop an **original** 3D urban open-world game inspired by the *experience* of Grand Theft Auto III, using PAEH for engineering context, verification and learning.

## Hard constraints

- No Rockstar proprietary code, models, textures, music, maps or assets.
- No reuse of WWII Combat / PVE requirements or assets.
- Independent repository from PAEH Core and from PVE.
- Original content only.

## Repository location

**UNKNOWN** as of 2026-12-24.

Searched:

- Local workspace (`/home/workdir/artifacts`, related trees)
- Public GitHub under likely user namespaces

**Result:** no GTA3-PILOT repository available in this environment.

**Action required from owner:** provide clone URL or authorize creation of a new empty repository.

## Engine

| Field | Value | Classification |
|-------|--------|----------------|
| Engine | UNKNOWN | UNKNOWN |
| Version | UNKNOWN | UNKNOWN |
| Main scene | UNKNOWN | UNKNOWN |
| Existing playable build | UNKNOWN | UNKNOWN |

No engine files were inspected because no pilot repository was present.

## Related projects (independent)

| Project | Path / notes | Relation |
|---------|--------------|----------|
| PAEH Core | `artifacts/PAEH_CORE_v0.3` | Harness only |
| PVE | `artifacts/PVE` (Godot 4.3) | Different product (training simulator); must not share state |

## PAEH state

Path: `.paeh/state.json`  
Initialized via:

```bash
PYTHONPATH=<paeh-core> python -m paeh init --project-root <gta3-root> \
  --id gta3-pilot --name "GTA3-PILOT" \
  --description "Original 3D urban open-world game inspired by GTA III"
```
