# Roadmap — GTA3-PILOT

**Rule:** no gameplay implementation until Phase 0 acceptance and repository inspection.

## Phase 0 — Onboarding & foundation (current)

| Field | Content |
|-------|---------|
| Objective | Locate repo, inspect engine, freeze profile, architecture notes, PAEH state |
| Scope | Docs + Context Engine state only |
| Files | PROJECT_PROFILE, PROJECT_STATE, docs/architecture/*, docs/decisions/*, `.paeh/state.json` |
| Dependencies | Repository URL or create authorization |
| Risks | Wrong engine assumptions; scope creep into assets |
| Acceptance | Repo inspected; UNKNOWNs reduced; Phase 1 written with real paths |
| Tests | PAEH status readable; docs present |
| Evidence | Inspection report path |
| Advance when | Owner accepts Phase 0 report |

## Phase 1 — Vertical slice (proposed, not started)

| Field | Content |
|-------|---------|
| Objective | Minimal playable loop: move + camera + one interaction in a tiny scene |
| Scope | Player Controller + Camera + one Interaction; no city, no traffic |
| Files (expected) | Engine project files TBD after inspection |
| Dependencies | Engine installed (authorized); Phase 0 done |
| Risks | Overbuilding city before controls feel right |
| Acceptance | Character moves; camera follows; one interactable works; recorded playtest |
| Tests | Engine launch; automated smoke if available; manual checklist |
| Evidence | Video or log + PAEH update (phase=implementation) |
| Advance when | Slice VERIFIED and user approves |

## Phase 2 — Vehicle prototype (proposed)

| Field | Content |
|-------|---------|
| Objective | Enter/exit one vehicle; basic drive in flat test area |
| Scope | Vehicle System + simple Driving Physics; no traffic AI |
| Dependencies | Phase 1 |
| Risks | Physics instability; input conflict on foot vs vehicle |
| Acceptance | Stable enter/exit; controllable drive; no critical collision bugs on test mesh |
| Tests | Deterministic spawn tests where possible; playtest |
| Advance when | VERIFIED + Decision Record if physics approach changes |

## Phase 3 — World stub (proposed)

| Field | Content |
|-------|---------|
| Objective | Small district stub with streaming strategy decided |
| Scope | World / City System prototype; no full city art |
| Dependencies | Phase 1–2 |
| Risks | Streaming complexity too early |
| Acceptance | Documented streaming approach; one loadable district stub |
| Advance when | Architecture DR accepted |

## Later phases (outline only)

- NPC / Traffic
- Mission graph
- Combat + inventory
- Audio / UI polish
- Save/Load
- QA automation expansion

Phases after 0 remain **proposals** until Phase 0 completes with a real repository.
