# ADR-0001: Architecture of the manga match layer (data, characters, techniques, camera, effects)

## Status

Accepted — the user approved step 2 of the refonte plan on 2026-12-11
(`docs/migration/audit-refonte-manga.md`).

## Date

2026-12-11

## Last Verified

2026-12-11 — Godot 4.7.2, 37 unit tests and the 216-screen smoke test pass.

## Decision Makers

The user (product owner); Claude (implementation).

## Summary

The tactical game logic that already exists stays the source of truth. A new
layer, driven by JSON data, adds named teams, a "Spirit" gauge filled by good
placement, special techniques, a character state machine with a swappable
visual rig, a cinematic camera and manga effects.

## Engine Compatibility

| Field | Value |
|---|---|
| Engine | Godot 4.7.2, Mobile renderer, GDScript |
| Post-cutoff APIs used | None that changed in 4.5–4.7. Typed returns of overrides are explicit (4.7 rule) |
| Physics | None in this layer yet; ball physics comes with step 4 |
| Verified | `tests/unit/run_unit_tests.gd` on 4.7.2, Windows, headless |

## ADR Dependencies

None (first ADR).

## Context

### Problem Statement

The refonte asks for named characters, special techniques, cinematics and manga
effects without losing the game's purpose: teaching a child where to stand.

### Current State

`src/godot/scripts/` holds working screens and rules (`SessionData`,
`ScenarioData`, `TacticalRules`). Players are primitives built inside
`TacticalRules.create_player()`, animated by tweens in each screen.

### Constraints

- Gameplay values must be data, not code (`.claude/docs/coding-standards.md`).
- iPhone performance: no post-processing pass, CPU particles, unshaded effects.
- Existing saves and screens must keep working while the new layer grows.

### Requirements

- Add players, techniques and teams by editing data only.
- Every technique has its own animation state, camera shots, effects and sound.
- Good positioning, not button mashing, unlocks the spectacle.

## Decision

### Architecture Diagram

```
data/*.json ──► GameCatalog ──► TeamData ─► PlayerData
                    │            TechniqueData
                    ▼
SessionData ─► AvatarStats ─► PlayerData (avatar)
decisions ──► SpiritGauge ──(full)──► TechniqueSelector ──► TechniquePlayer
                                                            │   │    │
                                       PlayerCharacter ◄────┘   │    └─► sound Callable
                                        └─ CharacterRig         ▼
                                                     MatchDirector   VfxLibrary
```

### Key Interfaces

| Class | File | Role |
|---|---|---|
| `GameCatalog` | `scripts/data/game_catalog.gd` | Loads and cross-validates `tuning.json`, `techniques.json`, `teams.json` |
| `TeamData`, `PlayerData`, `TechniqueData` | `scripts/data/` | Typed records; line-ups for 5/8/11 through `lineup_map` |
| `AvatarStats` | `scripts/match/avatar_stats.gd` | The avatar card from real progress (formulas in the file header) |
| `SpiritGauge` | `scripts/match/spirit_gauge.gd` | Gauge formula; `filled` signal; `consume()` |
| `TechniqueSelector` | `scripts/match/technique_selector.gd` | Signature first, then most powerful unlocked technique |
| `PlayerCharacter` | `scripts/characters/player_character.gd` | State machine (13 states, priorities, tuned durations) |
| `CharacterRig` | `scripts/characters/character_rig.gd` | Visual interface; the manga rig of step 3 extends it |
| `MatchDirector` | `scripts/presentation/match_director.gd` | Follow / overview / cinematic camera; slow motion; shake |
| `VfxLibrary` | `scripts/presentation/vfx_library.gd` | 7 manga effects by id |
| `TechniquePlayer` | `scripts/presentation/technique_player.gd` | Stages one technique on a timeline |

### Implementation Guidelines

- New content goes into the JSON files; `GameCatalog.validate()` must stay clean
  (a unit test enforces it).
- Screens own their nodes and inject collaborators (`setup(...)`); new classes
  never name the `MatchAudio` autoload, so they run in tests.
- Timelines advance through `advance(delta)` so tests drive them frame by frame.

## Alternatives Considered

### Alternative 1: Godot `.tres` resources for every player and technique

Idiomatic, editable in the inspector. Rejected for now: 22 players and 16
techniques are easier to review and diff as two JSON files, and the user has no
Godot editor workflow. The typed classes are `Resource`s, so saving them as
`.tres` later remains possible.

### Alternative 2: Rewrite the screens around the new layer at once

Rejected: it would break 216 working screen initialisations before the visual
direction is validated. Screens move onto `PlayerCharacter` in steps 3–4.

## Consequences

### Positive

- Content is data; validation catches broken references before play.
- Visuals (rig) and behaviour (state machine) change independently.

### Negative

- Until step 4, the existing screens still use the old primitive players.

### Neutral

- `Engine.time_scale` is global; `MatchDirector` restores it after each
  cinematic and tests check that it does.

## Risks

- Rig animation lengths must match `animation.durations`; step 3 measures them.
- Global slow motion also slows UI tweens; screens may need
  `Tween.set_ignore_time_scale()` for HUD animations.

## GDD Requirements Addressed

No GDD exists (workflow without GDDs). Source: the user's refonte mission and
`docs/migration/audit-refonte-manga.md` §5–6.

## Performance Implications

Effects use CPU particles (≤ 40 per effect), unshaded additive materials and
free themselves. Measurement on iPhone is part of step 5.

## Migration Plan

Step 3 adds the manga `CharacterRig` and a test pitch; step 4 moves each match
screen to `PlayerCharacter` + `SpiritGauge` + `TechniquePlayer`.

## Validation Criteria

`tests/unit/run_unit_tests.gd` exits 0 and `tools/godot_smoke_screens.tscn`
prints its 216 loads.

## Related

`docs/migration/audit-refonte-manga.md`, `docs/migration/refonte-portrait.md`.
