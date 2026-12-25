# Root cause — Executable does not show urban district

**Date:** 2026-12-25  
**Repo:** https://github.com/horebazo961/GTA3-PILOT  
**Branch investigated:** `main` @ `bfec679`

## Symptom

Running the game (exported executable or editor) still shows the old **two-block** test scene, despite reports that an urban district generator had been developed.

## Investigation (evidence)

| Check | Result |
|-------|--------|
| `scripts/world/` on `main` | Only `.gitkeep` — **no generator script** |
| `scenes/main.tscn` on `main` | Ground + **BlockA** + **BlockB** + Player + HUD |
| `git log --all` | 3 commits; none add a district/city generator |
| Grep district/generator in code | No implementation — only roadmap/docs mentions |
| Roadmap | “Small district stub” listed under **Phase 3** (not done) |

## Root cause (verified)

1. **The urban district generator never existed in this GitHub repository.**  
   Claims that it was “developed” were not backed by commits on `main` (or any other branch present on the remote).

2. **The two-block scene is exactly what `main.tscn` contains.**  
   Therefore any export made from this source **correctly** shows two blocks. This is not a silent export cache bug for a missing feature that was never in the tree.

3. **Secondary risk (still real for future work):**  
   If source is updated but the Windows export is **not** rebuilt, an old `dist/*.exe` will keep showing the previous scene. The launcher prefers exported `.exe` (Modalidad A) over running the Godot editor project. After any world change, a **re-export is mandatory**.

## Classification

| Statement | Type |
|-----------|------|
| No `district_generator` in repo history examined | **HECHO VERIFICADO** |
| `main.tscn` only has BlockA/BlockB as props | **HECHO VERIFICADO** |
| “Generator was developed but executable is stale” as sole explanation | **REFUTADO** for this remote (generator was absent) |
| Old export can lag behind source after real changes | **HECHO VERIFICADO** (launcher design) |

## Fix applied (this delivery)

- Branch: `feat/urban-district-generator`
- Added `scripts/world/district_generator.gd` (seeded 5×5 blocks, streets, sidewalks, variable-height buildings)
- Replaced BlockA/BlockB in `scenes/main.tscn` with a `District` node using that script
- Updated player spawn to street near origin
- Updated `PROJECT_STATE.md`

## Required on the Windows machine

1. Checkout / pull `feat/urban-district-generator` (or merge to `main` after review).
2. Open project in **Godot 4.8** → press **F5** → confirm district appears.
3. **Project → Export → Windows Desktop** and overwrite the previous executable under `dist/` (or wherever the launcher searches).
4. Run via `launcher.py` or the new `.exe` and confirm the district is visible.

Until step 3 is done, any old executable will keep showing the previous content.
