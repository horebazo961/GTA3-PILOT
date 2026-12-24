# GTA3-PILOT

**Original** 3D urban open-world game inspired by the *experience* of Grand Theft Auto III.

Managed with **PAEH** (Personal AI Engineering Harness) for context, verification and learning.

> This project does **not** contain Rockstar Games / Take-Two assets, code, maps, audio or trademarks. All content must remain original.

## Status

| Phase | Name | State |
|-------|------|--------|
| 0 | Onboarding / foundation repo | **Done** (this tree) |
| 1 | Vertical slice (move + camera + interact) | In progress (basic move + look) |
| 2 | Vehicle prototype | Not started |
| 3 | World stub | Not started |

## Requirements

- **Godot 4.3+** (project configured for 4.3, Forward Plus)
- No mandatory addons

## Open in Godot

1. Install [Godot 4.3+](https://godotengine.org/download/).
2. Import → select this folder (`project.godot`).
3. Press **F5** (main scene: `scenes/main.tscn`).

### Controls (foundation)

| Input | Action |
|-------|--------|
| WASD | Move |
| Mouse | Look |
| Space | Jump |
| Shift | Sprint |
| Esc | Toggle free cursor |
| E | Interact (reserved for Phase 1) |

## Layout

```
.
├── project.godot          # Godot 4.3 project
├── scenes/main.tscn       # Test ground + player
├── scripts/
│   ├── player/            # On-foot controller
│   ├── camera/
│   ├── core/              # HUD, shared
│   ├── world/
│   └── vehicle/
├── assets/                # Original meshes, textures, audio
├── docs/                  # Architecture, decisions, reports
├── .paeh/state.json       # PAEH project state
├── PROJECT_PROFILE.md
└── PROJECT_STATE.md
```

## PAEH

From PAEH Core root:

```bash
PYTHONPATH=<path-to-PAEH_CORE_v0.3> python -m paeh status --project-root <this-repo>
```

## Independence

- Separate from **PAEH Core** (harness only).
- Separate from **PVE** (firearm training simulator).
- Do not mix assets, scenes or state files across those projects.

## License

MIT — see `LICENSE`. Original content only.
