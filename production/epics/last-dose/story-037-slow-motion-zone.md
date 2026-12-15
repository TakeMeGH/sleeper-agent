# Story 037: Slow motion as a zone: a bubble of slow time instead of slowing the whole game

> **Epic**: Last Dose
> **Status**: Complete
> **Layer**: N/A (minimal)
> **Type**: Integration
> **Estimate**: L
> **Manifest Version**: N/A (minimal — no control manifest)
> **Last Updated**: 2026-12-12

## Context

**GDD**: `design/game-brief.md`
**Requirement**: Brief MVP feature 39 (added 2026-12-12; approved by Abdul 2026-12-12, after playing: "make the area slow motion have a visual cue that shows the area that gets slow motion"). It replaces the whole-game slow motion of features 8, 14 and 17. Multiplayer stays out of scope.
*(Reference: Faceless Void's Chronosphere in Dota 2, in spirit. The look, name and sounds are Last Dose's own.)*

**Why**: Abdul is thinking about making the game multiplayer. Slow motion today slows the whole game (`Engine.time_scale`), which cannot work when several players share one world. As a zone, only what is inside it slows, and a server can decide who is affected.

**ADR Governing Implementation**: N/A (minimal — no ADRs)
**ADR Decision Summary**: N/A (minimal — no ADRs)
**ADR Version**: N/A (minimal — no ADRs)

**Engine**: Godot 4.7 | **Risk**: HIGH
**Engine Notes**: none (no ADR engine-compatibility analysis at minimal). Jolt has no per-body time scale. The game's own movers are kinematic, so each can scale its own step, but the few `RigidBody3D`s (a tossed gun, the gun dropped on death) cannot.

**Control Manifest Rules (this layer)**: N/A (minimal — no control manifest)

---

## Acceptance Criteria

*From the brief's MVP list ("Slow motion as a zone…", added 2026-12-12) and Abdul's call (2026-12-12). The cue was chosen by Abdul: a clear edge and a tint inside.*

**Rules: the zone**

- [x] Pressing Shift in the slow zone (10–60 bpm) places a **slow-motion zone** instead of slowing the whole game.
  - The zone is a sphere of a set radius, centred where the player stands when they press Shift.
  - It stays where it was placed for its duration (it does not follow the player), then the cooldown runs as today.
  - Superspeed is unchanged.
- [x] **Inside the zone, time runs at the zone's time scale** (data; starts at today's 0.3, and 0 freezes everything inside, as Chronosphere does). That covers:
  - enemies: movement, turning, aim, fire rate, reload, melee swings and animations;
  - grenades in flight;
  - pushable props, including tables and railings shoved by a blast (story 036);
  - thrown bodies and corpses, drops and pickups;
  - effects: particles, blood, smoke, the explosion and scorch fade.
- [x] **Outside the zone everything runs at normal time.** Slow motion no longer touches `Engine.time_scale`.
- [x] **Crossing the edge.** Something is in the zone while its centre is inside the sphere. It slows the moment it enters and returns to normal the moment it leaves: a grenade fired into the zone slows as it crosses the edge, and an enemy walking out speeds up. Nothing jitters, snaps position or loses its velocity at the edge.
- [x] **The caster is never slowed**, inside the zone or out (Chronosphere's rule). The player moves, looks, fires, reloads and consumes at normal speed. Story 016's player time scale (0.7) is retired. Its other edge stays: while the player is inside their own zone, the dive hangs in the air longer (data).
- [x] **The caster's own grenades slow too.** Only the player is immune: a grenade they fire inside the zone hangs in the air until it leaves.
- [x] **Things with no place in the world run on normal time**: wave and spawn timers, the heart rate and its fall, ability cooldowns, and the slot machine and buy stations (a player using them is never slowed). The completion notes list what each did under the old global slow motion.
- [x] **One authority decides.** A single class owns the zones and answers "what time scale applies to this thing now?".
  - Every world-time system asks it and never decides for itself, so a server can later own the answer while clients only show it.
  - The answer depends only on the zones and positions, never on a camera, a screen effect or anything else local to one player.
  - Props inside a zone are moved by the same simulation, so a server can run them later.
  - Several zones can exist at once (one per player in a later multiplayer build). Something inside two zones takes the slowest scale.
- [x] **Hitstop and reset.**
  - A kill's hitstop (story 011) still freezes the game briefly, then returns everything to its zone's speed.
  - On run end, level change or restart the zone is removed and everything is back to normal time, with no stuck state.

**Feel**

- [x] **The zone can be seen from inside and out**: a clear, glowing edge on the sphere and a tint inside, so the player can see what is slowed and where it stops. From outside, the sphere reads as one bubble wherever it stands. From inside, its edge shows where the player and enemies cross it. (Abdul chose this cue on 2026-12-12; no ring on the floor.)
- [x] **Placing it has weight**: a pulse spreads from the player to the edge, with today's slow-motion start sound.
- [x] **Story 013's look**: the colour grade and muffled audio show while the player is inside their zone, and ease off as they step out. Sounds from things inside the zone (gunshots, booms, steps) are pitched down and muffled wherever the player stands; the world outside sounds normal.
- [x] Slowed enemies, grenades and props read clearly as slowed from outside the zone too: the same motion, only slower, with nothing popping or stuttering.
- [x] Every value is in data: the radius, duration, time scale inside, cooldown, dive hang inside the zone, and the look and sound.

---

## Implementation Notes

- **Today**: `ShiftAbility._apply_time_scale` is the only writer of `Engine.time_scale`. It sets `slow_time_scale` (0.3) for `slow_seconds` (7 s), times the hitstop. `PlayerTime` lets player systems run at `player_time_scale` (0.7). Everything else slows because the engine delta does. Other code that reads the global scale: `slot_cues.gd` (re-pitches voices), `weapon_box.gd` (jingle pitch), `real_clock.gd`, `run_end_screen.gd` (resets it).
- **The authority**: a node in the game scene, found by group lookup like `PlayerTime` (no autoload). It holds the zones (centre, radius, scale, end time, owner) and answers `time_scale_at(position)`. The zone's look is its own scene (sphere, edge shader, tint), editable in the editor, and only shows what the authority says.
- **Each world-time system scales its own delta** by the answer at its position, latched once per physics frame (as `PlayerTime` latches `_m`):
  - `EnemyBase`, `RangedEnemy`, `MeleeEnemy`, `BossEnemy` (movement, timers, attacks);
  - `EnemyVisual`: combine with the existing walk and run `AnimationTree` scale (`enemy_visual.gd` around line 107);
  - `Grenade`, `Explosion`: particles `speed_scale`;
  - `PushableProp` (`table.gd`), thrown bodies (`launch_corpse`), `DropPickup`;
  - positional audio pitch per voice.
- **`Engine.time_scale`** is then written only for the hitstop. A local hitstop is a later multiplayer problem.
- **`RigidBody3D`s** (`gun_toss.gd`, `death_collapse.gd`, and the props tumbling after a blast from story 039): Jolt cannot slow one body. For a tumbling prop, scale its velocity and spin by the zone's scale on entering and back on leaving, and its gravity by the scale squared, so its arc is the same arc, only slower. The tossed gun and the death collapse may do the same, or stay at normal time; say which.
- **No networking in this story.** The authority stands in for the server. The point is that its answer would be the same on a server, so a later multiplayer story can move it there without changing the systems that ask it.
- **Audit `time_scale` and `delta` users** (`grep -rn time_scale src`) before starting, and list each system as positional (asks the zone) or global (normal time).
- Check `docs/engine-reference/godot/` for `AnimationTree`, `GPUParticles3D.speed_scale` and audio pitch changes since 4.3 before using them.

---

## Out of Scope

- Multiplayer itself: networking, a server, replication and other players. The brief lists multiplayer as out of scope; that is Abdul's call to change.
- A local, per-player hitstop (it stays global until multiplayer).
- Superspeed (it already affects only the player).
- Aiming the zone at a distance (it is placed at the player's feet), or moving it once placed.
- Enemies placing zones.

---

## Files

- `src/player/shift_ability.gd`, `src/player/shift_ability_data.gd`, `assets/data/player/shift_ability.tres`
- `src/player/player_time.gd`, `src/player/dive_state.gd`, `src/player/dive_data.gd` (doc only), `src/player/death_collapse.gd` (doc only), `src/player/player.tscn` (sets the zone data on ShiftAbility)
- New: the authority and the zone, all in `src/time/`:
  - `time_zones.gd` (the authority), `time_zone_data.gd`, `time_zone_voices.gd` (per-voice pitch), `time_zone_body.gd` (Jolt bodies)
  - `time_zone_look.tscn`, `time_zone_look.gd`, `time_zone_look_data.gd`
  - `time_zone_look.gdshader` (near skin), `time_zone_look_far.gdshader` (far wall), `time_zone_look.gdshaderinc`
  - `.uid`s
- New: `assets/data/player/time_zone.tres`, `assets/data/player/time_zone_look.tres`
- New: `assets/audio/sfx/synth/sfx_time_zone_place.wav` and `.import` (placeholder, generated by `.scratch/gen_zone_place.py`)
- `src/ai/enemy_base.gd`, `src/ai/enemy_visual.gd`, `src/ai/drop_pickup.gd` (`ranged_enemy.gd`, `melee_enemy.gd`, `boss_enemy.gd` unchanged: they get the scaled delta through `_think`)
- `src/weapons/grenade.gd`, `src/weapons/explosion.gd`, `src/weapons/gun_toss.gd` (doc only), `src/weapons/real_clock.gd`
- `src/levels/table.gd`, `src/levels/spawn_door.gd` (comment only)
- `src/ui/screen_effects/ability_look.gd` (`ability_look.tres` unchanged)
- `src/economy/slot_cues.gd`, `src/economy/weapon_box.gd`, `src/economy/buy_station.gd`, `src/economy/vending_machine.gd` (exempt from zone pitch)
- `src/run/game.tscn` (adds the `TimeZones` node)
- `.godot/global_script_class_cache.cfg` (new class names)
- Capture driver: `src/run/slow_zone_capture.gd` and `.uid`, plus scenes `src/run/game_slow_zone_{inside,outside,edge,table}.tscn`
- `.scratch/probes/p037.gd` (probe, not game code)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

---

## Test Evidence

**Story Type**: Integration
**Required evidence**: tests are waived at `qa.level` minimal (advisory). The zone is player-observable, so retained screenshots are still required in `production/qa/evidence/story-037-slow-motion-zone/`:
- the zone from inside: enemies slowed, a grenade hanging in the air;
- the zone from outside: its edge and tint, enemies inside slow and enemies outside at full speed;
- a grenade slowing as it crosses the edge;
- a table shoved by a blast inside the zone, sliding slowly.

Plus a probe (`probe.txt`) for the rules (the scale at positions, crossing the edge, caster immune, global timers at normal time, reset on run end), and sign-off on the feel in `production/qa/evidence/story-037-slow-motion-zone-evidence.md`.

**Status**: [x] Created: `production/qa/evidence/story-037-slow-motion-zone/` (6 screenshots, 4 capture logs, `probe.txt` 32/32, `regression-039-probe.txt`, `regression-040-probe.txt`, `stamp.txt`) and `production/qa/evidence/story-037-slow-motion-zone-evidence.md` (feel signed off by Abdul 2026-12-13)

---

## Dependencies

- Depends on: `story-006-shift-ability.md`, `story-016-slow-motion-player-edge.md`, `story-013-ability-screen-feel.md`, `story-036-blasts-move-tables-and-railings.md`, `story-039-blasted-props-tumble.md` (same folder; built before this one)
- Also touches: stories 011 (hitstop), 021 (pushable props), 035 (grenades)
- Unlocks: a later multiplayer story, if the brief takes multiplayer in

## Calls beyond the design

All for Abdul's review. The zone itself was approved and added to the brief on 2026-12-12.

- Slow motion becomes a zone in the spirit of Chronosphere, and one authority (later the server) decides who is affected · asked for by Abdul 2026-12-12 (call, relayed); approved 2026-12-12
- The zone shows as a clear edge and a tint inside, with no floor ring · chosen by Abdul 2026-12-12
- Things inside slow down rather than freeze: the scale inside starts at today's 0.3, and 0 in data freezes them · chosen 2026-12-12 (story creation)
- The zone sits where the player stood when they pressed Shift and does not follow them · chosen 2026-12-12 (story creation)
- The caster is never slowed; story 016's player time scale (0.7) is retired, so against slowed enemies the player's edge grows from about 2.3× to about 3.3× · chosen 2026-12-12 (story creation)
- The caster's own grenades slow inside the zone · chosen 2026-12-12 (story creation)
- Global timers (waves, spawns, heart rate, cooldowns) run at normal time while a zone is up · chosen 2026-12-12 (story creation)
- Built single-player first, with one authority class standing in for the server; no networking in this story · chosen 2026-12-12 (story creation)
- Starting values, tune in playtest · chosen 2026-12-12 (story creation): radius 8 m, duration 7 s and cooldown 8 s (today's values), time scale inside 0.3.
- The tossed gun and the gun dropped on death stay on normal time (the brief let either way) · chosen 2026-12-12 (dev-story)
- Sounds from inside a zone are pitched per voice to 60 % of the zone's slowing, never below 0.35. There is no per-voice muffle: Godot's per-voice low-pass fades with distance and would not muffle near sounds. Story 013's bus muffle applies while the player is in their own zone · chosen 2026-12-12 (dev-story)
- No slow-motion start sound existed, so placing the zone plays a new placeholder, a synthesised falling "whoomp" at −3 dB · chosen 2026-12-12 (dev-story)
- The look: a cold cyan edge (0.3, 0.65, 0.8) with a fresnel rim, a faint blue tint, slow drifting bands on the inner wall, and a 0.35 s pulse growing from 5 % of the radius. It draws in two passes, and both sort under smoke and fire · chosen 2026-12-12 (dev-story)
- A zone slower than 0.01 freezes Jolt bodies (constant `TimeZoneBody.FREEZE_BELOW`), because Jolt otherwise sleeps them and loses their velocity. While slowed, bodies never sleep · chosen 2026-12-12 (engine check)
- The slot machine, buy stations and vending machines are exempt from zone pitch (a player using them is never slowed) · chosen 2026-12-12 (dev-story)

## Completion Notes
**Completed**: 2026-12-12 (dev-story then story-done, one story at a time as Abdul chose on 2026-12-12)
**Criteria**: 14/14 passing (the Feel criteria signed off by Abdul on 2026-12-13 after playing; they were deferred at close)
- the zone seen from inside and out;
- placing it has weight;
- story 013's look and the sound inside;
- slowed things read as slowed.

**What each system did under the old whole-game slow motion, and what it does now:**

| System | Now | Under the old global slow motion |
|---|---|---|
| `ShiftAbility` | Places a zone; writes `Engine.time_scale` for the hitstop only | The only writer of `Engine.time_scale` (0.3 × hitstop) |
| `PlayerTime` | Multiplier always 1.0 (retired) | Gave player systems 0.7 / 0.3 so the player ran at 0.7 |
| Player movement, gun, gun feel, consumables, viewmodel, footsteps | Normal time (the caster is never slowed) | 0.7 through `PlayerTime` |
| `dive_state` | The hang is latched while the player is inside their own zone | A 2.0 hang while slow motion was active |
| Enemies (`EnemyBase`, ranged, melee, boss) and corpses | Positional | 0.3 through the engine delta |
| `EnemyVisual` (tree, fall, tumble and fade tweens, timers) | Positional | Slowed through the engine delta |
| `Grenade`, its trail, `Explosion` | Positional | Physics and process delta at 0.3 |
| `PushableProp` push and tumble, and the items they drop | Positional; Jolt bodies through `TimeZoneBody` | Engine delta at 0.3; Jolt slowed by `Engine.time_scale` |
| `DropPickup` | Positional; collecting is never slowed | Slowed |
| `gun_toss`, `death_collapse` | Normal time | Slowed through Jolt and the delta |
| `heart_rate`, `interactor`, `real_clock`, HUD clocks | Normal time; only a hitstop is undone | Real seconds; undid slow motion and hitstop |
| Wave spawner (`create_timer`), `spawn_door` | Normal time | Slowed to 0.3 |
| `slot_cues`, `weapon_box`, buy stations, vending machines | Exempt; only a hitstop bends their pitch | Voices pitched by `Engine.time_scale` (0.3) |
| Positional voices (enemies, SFX, booms, thuds, drops) | Pitched per voice inside a zone | Not per voice; only `AbilityLook`'s bus effects |
| `AbilityLook` (story 013) | Follows the player being inside their own zone | Followed the ability's start and end |
| `run_end_screen` | Unchanged; still resets `Engine.time_scale` on restart | The same |

**Deviations** (advisory):
- Files outside the planned list: `src/player/player.tscn`, `src/economy/buy_station.gd`, `src/economy/vending_machine.gd`, plus comment-only lines in `spawn_door.gd`, `dive_data.gd`, `gun_toss.gd` and `death_collapse.gd`.
- Also new beyond the list's examples: the helpers `time_zone_voices.gd`, `time_zone_body.gd` and `time_zone_look_data.gd`, the shader trio, a capture driver with 4 scenes, and a placeholder sound.
- "Today's slow-motion start sound" did not exist, so the pulse plays a new placeholder.
- Positional voices are pitched but not muffled per voice (see Calls).
- The zone's shader was compiled and seen in Compatibility only. Forward+ (Abdul's Windows build) is unchecked here.
- **Known gaps**, rare and cosmetic:
  - an enemy pushing a prop across the edge is not converted between the two scales;
  - a grenade trail's life is not extended by a zone placed over it after its grenade blew;
  - items dropped off tables have no spin cap in data.
- Story 035 (the grenade) is still In Progress; this story builds on it as it stands.

**Test Evidence**: Integration, tests waived at qa.level minimal. Run: OBSERVED, in `production/qa/evidence/story-037-slow-motion-zone/`:
- 6 screenshots and 4 capture logs;
- `probe.txt`: 32 of 32, 0 fail;
- `regression-039-probe.txt` (65 pass, 2 NOTRUN frame-time, 0 fail) and `regression-040-probe.txt` (24 of 24);
- `stamp.txt`.

The feel sign-off in `production/qa/evidence/story-037-slow-motion-zone-evidence.md` was given by Abdul on 2026-12-13.

**Reviewed by**: self, no independent review (solo mode). Engine check by godot-specialist: 4 bugs and 8 risks found, all fixed and covered by probe lines F1, R1, R2, F4, V1 and V2.
**Sign-off**: Abdul played the round on Windows on 2026-12-13 and approved the feel ("it looks good"); kept as built: the player's edge of about 3.3× against slowed enemies, the tossed and dropped guns on normal time, and the placeholder place sound.
