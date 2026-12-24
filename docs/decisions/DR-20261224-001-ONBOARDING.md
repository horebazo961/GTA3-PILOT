# Decision Record

**ID:** DR-20261224-001-ONBOARDING  
**Title:** GTA3-PILOT onboarding without local repository  
**Date:** 2026-12-24  
**Project:** GTA3-PILOT  
**Status:** ACCEPTED  

---

## 1. Context and problem

PAEH Core finalization required incorporating GTA3-PILOT as an independent pilot. No repository for the pilot was present in the workspace or discoverable under known user projects.

## 2. Objective

Establish PAEH-managed identity, documentation scaffold and conceptual roadmap **without inventing engine facts** and without implementing gameplay.

## 3. Options considered

| Option | Summary |
|--------|---------|
| A | Block all work until URL provided |
| B | Create onboarding package + PAEH state with UNKNOWNs explicit |
| C | Invent a Godot/Unity project tree as placeholder |

## 4. Alternatives discarded

- **A:** unnecessarily blocks documentation of process and Core integration proof.
- **C:** inventing engine files would create false VERIFIED claims.

## 5. Decision adopted

**B** — Create `artifacts/GTA3-PILOT/` with profile, state, conceptual architecture, roadmap and PAEH `.paeh/state.json`, marking engine and repo fields as UNKNOWN.

## 6. Technical justification

PAEH’s purpose is evidence discipline. Recording UNKNOWNs is preferable to fabricated stack data. The Context Engine already supports `evidence.unknowns`.

## 7. Evidence available

| Item | Classification | Source |
|------|----------------|--------|
| No GTA3 repo in artifacts | VERIFIED | workspace listing |
| PVE is Godot 4.3 training sim, not GTA | VERIFIED | `artifacts/PVE/project.godot` |
| State file created via CLI | VERIFIED | `python -m paeh init/update` |
| Engine choice | UNKNOWN | — |

## 8. Risks and limitations

- Owner must still supply repo before any implementation phase.
- Conceptual modules may not match the eventual engine.

## 9. Consequences

- Positive: pilot is addressable by PAEH; Core CLI proven on a second project root.
- Negative: no playable artifact yet.
- Follow-up: replace UNKNOWNs after inspection.

## 10. Dependencies

PAEH Core CLI and schema 1.0.

## 11. Related decisions

PAEH Core DR-20261224-001 (Context Engine adoption).

## 12. Approval

**Responsible:** Project owner  
**Date:** 2026-12-24  
**Notes:** Onboarding package only; gameplay blocked until Phase 0 acceptance with real repo.
