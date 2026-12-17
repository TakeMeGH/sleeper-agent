# Story 064: Endless waves: a curve that holds past wave 20

> **Epic**: Last Dose
> **Status**: Complete
> **Layer**: N/A (minimal)
> **Type**: Logic
> **Estimate**: M
> **Manifest Version**: N/A (minimal — no control manifest)
> **Last Updated**: 2026-12-15

## Context

**GDD**: `design/game-brief.md`
**Requirement**: Brief MVP feature 3 (one map, endless waves; the boss every 4 waves) and 4 (escalating waves). Build order step 11: "Playtest the wave pace".

**Why**: Until now a run saw about three waves per level. With one map and no exit, a good run reaches wave 20, 30 or more, where today's linear curve breaks.

**What is known (2026-12-15):**
- `WaveSpawner.start(first_wave, wave_limit)` already runs forever with `wave_limit = 0`.
- `WaveData` (`assets/data/waves/default_waves.tres`) scales linearly:
  - each type's count is `min(base + extra × (wave − first_wave), max_count)`;
  - health, speed and damage are each `1 + per_wave × (wave − 1)`, with no cap.
- Melee starts at 3.5 m/s with `speed_scale_per_wave = 0.03`, so it reaches the player's 5.0 m/s (`player_controller.gd` `move_speed`) at about wave 15 and outruns the player after that.
- Nothing caps how many enemies are alive at once.

**ADR Governing Implementation**: N/A (minimal — no ADRs)
**ADR Decision Summary**: N/A (minimal — no ADRs)
**ADR Version**: N/A (minimal — no ADRs)

**Engine**: Godot 4.7 | **Risk**: HIGH (4.7 timeline row in `docs/engine-reference/godot/VERSION.md`)
**Engine Notes**: none (no ADR engine-compatibility analysis at minimal).

**Control Manifest Rules (this layer)**: N/A (minimal — no control manifest)

---

## Acceptance Criteria

*From the brief's features 3 and 4 and its fail state (the run ends only when the heart gives out):*

- [ ] **Waves never stop.** On the endless map the spawner runs with no wave limit, and wave 40 starts like wave 4: same delay, same upgrade cards after the clear.
- [ ] **Speed stops growing at a cap** that is data. No regular enemy ever moves faster than the player's normal run speed, at any wave.
- [ ] **Health and damage keep growing** on a curve that is data. A probe logs both at waves 1, 10, 20, 40 and 80, and no value overflows or turns negative.
- [ ] **Enemies alive at once stay under a cap** that is data. Once the cap is reached, a wave sends its remaining enemies in later groups instead of all at once. The wave counter still counts every enemy in the wave.
- [ ] **The boss comes every 4 waves, forever**, with its escort, and scales with the wave like the others. Its guaranteed Max Ammo still drops.
- [ ] **The chance Max Ammo** (at most one per wave) still works past wave 20.
- [ ] **The HUD and results screen show any wave** up to 999 without cutting a digit. The results screen and the session best show the wave reached.
- [ ] **Frame time holds at the cap.** With the alive cap reached in the carpark, desktop frame time is measured and compared with a normal wave 3.
- [ ] **Tuning is data.** Every number above is in `default_waves.tres` (or a resource it names), for the wave-pace playtest.

---

## Implementation Notes

- Keep `WaveData` a pure query class. The alive cap belongs in the spawner's group planning.
- A per-type speed cap, or one cap expressed as a fraction of the player's speed: pick the simpler of the two.
- The probe sets `first_wave` high instead of playing up to it.

---

## Out of Scope

- The run staying in the carpark (story 062).
- Areas, gates and spawn-point choice (stories 065 and 066).

---

## Files

- `src/waves/wave_data.gd`: `max_enemy_speed` (m/s) and `max_alive`; `get_scaling` caps the speed multiplier
- `src/waves/wave_spawner.gd`: the next spawn or door event waits while `max_alive` enemies are alive
- `assets/data/waves/default_waves.tres`: `max_enemy_speed = 4.8`, `max_alive = 22`
- `src/run/game_wave_hud_120.tscn`, `src/run/game_wave_results_120.tscn`, `src/run/game_wave_hud_999.tscn` (new): capture scenes
- Probe: `.scratch/probes/p064.gd`, `.scratch/p064_live.sh`, `.scratch/p064_frametime.sh`
- Evidence: `production/qa/evidence/story-064-endless-waves-curve/`

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

---

## Test Evidence

**Story Type**: Logic
**Required evidence**: Test: waived at qa.level minimal. Required: the probe log of waves 1-80, and a screenshot of the HUD and the results screen at a 3-digit wave, in `production/qa/evidence/story-064-endless-waves-curve/`.

**Status**: [x] Probe logs and screenshots retained (tests waived at qa.level minimal)

---

## Dependencies

- Depends on: `story-062-carpark-place-in-the-run.md` (same folder; the run stays on one map)
- Also touches: stories 019 (wave mix), 034 (Max Ammo), 038 (upgrade cards)

## Completion Notes
**Completed**: 2026-12-15
**Criteria**: 9/9 passing
**Deviations**: advisory:
- **Balance (Abdul's call):** damage grows 10% of base a wave with no cap, so from about wave 38 one melee hit takes a resting heart from 80 bpm below the 10 bpm pass-out line (73.5 bpm a hit at wave 40, 133.5 at 80). The story asked for growth only, so nothing was changed.
- Waves stop growing at wave 8, when every type reaches its `max_count` (34 enemies). After that only health and damage grow.
- An enemy that can never reach the player holds its place under the alive cap until the run ends. In the carpark that waits on stories 065 and 068.
- The engine check suggested two optional guards in `wave_data.gd` (a `move_speed` of 0 or below, a range hint on `max_enemy_speed`). Neither was added: no enemy has those values.
- The HUD row "WAVE 999  TIME 00:03" nearly fills its box; a time past 99:59 was not tested.
**Test Evidence**: waived at qa.level minimal. Retained in `production/qa/evidence/story-064-endless-waves-curve/`:
- `p064-data.log` (waves 1-999), `p064-cap.log`, `p064-boss.log`, `p064-maxammo.log`;
- `p064-frametime-3.log` (5.00 ms average, 14 alive) and `p064-frametime-121.log` (7.22 ms average, 22 alive at the cap);
- screenshots `01-hud-wave-120.png`, `02-results-wave-120.png`, `03-hud-wave-999.png`.
**Reviewed by**: self, no independent review

## Calls beyond the design
- Enemies never move faster than 4.8 m/s; the player runs at 5.0 (`max_enemy_speed`, `assets/data/waves/default_waves.tres`). Melee reaches it at wave 14, the SMG at wave 7 · kept 2026-12-15
- At most 22 enemies alive at once; the rest of the wave waits its turn (`max_alive`, `default_waves.tres`) · kept 2026-12-15
- The speed cap covers the boss and escort-only types too (`src/waves/wave_data.gd` `get_scaling`) · kept 2026-12-15
- While the cap is reached, the next spawn and the next group's door both wait, checked each frame (`src/waves/wave_spawner.gd` `_run_wave`) · kept 2026-12-15
