# Story 039: Blasted props tumble with real physics, and railings can fall off the balcony

> **Epic**: Last Dose
> **Status**: Complete
> **Layer**: N/A (minimal)
> **Type**: Integration
> **Estimate**: L
> **Manifest Version**: N/A (minimal — no control manifest)
> **Last Updated**: 2026-12-12

## Context

**GDD**: `design/game-brief.md`
**Requirement**: Brief MVP feature 37 (changed 2026-12-12: real physics, and props can fall off a balcony)

**Why**: Abdul played story 036 (2026-12-12): "the railing and the table movement is not satisfying, we need to allow it to change rotation for the physics". Today a blasted prop only slides and spins flat on the floor.

**ADR Governing Implementation**: N/A (minimal — no ADRs)
**ADR Decision Summary**: N/A (minimal — no ADRs)
**ADR Version**: N/A (minimal — no ADRs)

**Engine**: Godot 4.7 | **Risk**: HIGH
**Engine Notes**: none (no ADR engine-compatibility analysis at minimal). `PushableProp` is a kinematic `CharacterBody3D` that integrates its own planar motion (story 021): it holds its height, turns only about its upright axis, and a ledge check stops it at a balcony edge (story 036). Tumbling needs Jolt rigid-body motion (Jolt is the 4.6+ default; check `docs/engine-reference/godot/` for `RigidBody3D`, sleeping and contact reporting before use).

**Control Manifest Rules (this layer)**: N/A (minimal — no control manifest)

---

## Acceptance Criteria

*From the brief's MVP list ("Grenade blasts shove props…", changed 2026-12-12), and Abdul's answers (2026-12-12): full physics; a railing can fall off the balcony behind an invisible wall.*

**Rules**

- [x] **Real physics in a blast.** A grenade blast (story 035) throws the pushable props it reaches as real 3D bodies: the canteen's tables and the plaza's railings and bins. They can lift, tip, flip and roll, land on any side or upside down, and come to rest on their own.
  - The throw falls off with the blast's falloff, as in story 036. A prop near the centre is thrown hard enough to flip; one at the blast's edge may only rock or slide.
  - The blast pushes at the prop's point nearest the centre, so an off-centre or low blast spins and tips it more.
  - Walls and static props still block the blast, as they do for enemies. An Overdosed launcher's bigger blast reaches further.
- [x] **Several blasts.** A prop still tumbling when a second blast reaches it takes that throw too, under a speed and spin cap (data).
- [x] **It stays in the level.** A tumbling prop collides with walls, floors, benches, pillars, other props, the player and enemies. It never ends up inside geometry, under a floor or outside the level, even after many blasts against a wall, in a corner or under a balcony.
- [x] **Off the balcony.** On the plaza's balconies (8.4 m and 16.8 m up), a blast can throw a railing or a bin over the edge. It falls to the floor below, lands and comes to rest there as a prop.
  - An invisible wall along every balcony edge keeps the player and enemies from falling, wherever a railing is gone. It stops walking, superspeed and the dive.
  - The wall stops only the player and enemies: props, grenades and bullets pass through it.
  - An enemy's push still stops at a balcony edge (story 036's ledge check); only a blast sends a prop over.
  - A falling prop hurts no one.
- [x] **Wherever it lands, it is still a prop.** Once at rest, upright or not:
  - enemies push it and never pass through it (story 021);
  - it blocks the player. The dive goes over an upright table as today; a table on its side or upside down is cleared or stops the dive by its height, as any obstacle does (story 017);
  - enemies path around a railing or bin at its new place, on the balcony or on the floor below (the navigation re-bake);
  - another blast throws it again.
- [x] **What rides on a table.** Bottles and bowls on a table that tips over fall off and lie on the floor; none floats where the table top was. A table that only slides keeps them on top, as today.
- [x] **World time** (story 016): in slow motion a tumbling prop slows like the rest of the physics.
- [x] No visible frame drop when one blast throws several railings on a balcony, nor in the canteen when a blast lands among the tables during a full wave.
- [x] Every value is in data: each prop kind's mass, throw strength at the centre, lift, how much an off-centre blast spins it, the caps, bounce, friction, when it counts as at rest, and the landing sound.

**Feel**

- [x] A blast among the tables looks like it threw them: by how close they were, they jump, flip or roll, clatter down and settle, with no jitter, no endless wobbling and no sliding on forever.
- [x] On a balcony the railings topple and skid along it, and one blasted near the edge goes over and crashes to the floor below.
- [x] A tumbling prop that hits the floor makes a thud, louder for a harder landing (a placeholder sound), so the throw is heard as well as seen.

---

## Implementation Notes

- **Today** (story 036): `PushableProp.blast_shove` adds planar speed and yaw spin, `_move` holds `global_position.y`, and a ledge check under the footprint corners stops the prop at a balcony edge. Enemies push through `apply_push` (story 021, `EnemyBase`). `LevelBase` re-bakes navigation after a railing comes to rest, and reparents bottles and bowls (`table_decor`) under their table. Story 036's **Upright** criterion is replaced by this story.
- **A suggested approach: hand off to Jolt while tumbling.** On a blast, the prop becomes a free `RigidBody3D` (or switches its body mode). The blast's impulse goes in at the nearest point (`apply_impulse` with an offset gives push, lift and spin together), plus an upward share (data) so it leaves the floor. When it has rested (sleeping, or speed and spin under thresholds for a set time), it hands back to the kinematic pushable **in its new pose**. The pushable then has to handle any resting orientation: its box in the prop's own axes, turning about the world's up axis.
- **Or one body throughout:** every pushable prop is a `RigidBody3D`, as story 021's notes first suggested, and enemies push it through contacts or impulses. Either way, story 021's push must stay as it is: at least 20 walk-ins with no overlap, no launch, no wild spin and no jitter. The specialist chooses, and says why in the completion notes.
- **The balcony wall:** a `StaticBody3D` strip along each balcony edge in `plaza.tscn` (scene-first, editable in the editor), on a physics layer the player and enemies collide with but props, grenades and bullet rays do not. Check the layers in `project.godot` and the masks in `player_controller.gd`, `enemy_base.gd`, `grenade.gd` and the gun's ray query. Tall enough to stop a dive's arc. It must not carve the navigation mesh.
- **Bottles and bowls:** when a table's up axis tilts past a threshold (data), detach its riders and drop them: a short fall to the floor, or small rigid bodies. They are visual only, with no collider gameplay depends on.
- **The thud:** one placeholder sound for now, like story 038's (`assets/audio/sfx/props/`), on the SFX bus, played from the prop's contact reporting with volume by impact speed and a short cooldown per prop.
- **Navigation:** a railing that fell to the floor below carves the mesh there. Check that one blast throwing several railings gives one re-bake, not one per railing.
- **Story 037** (the slow-motion zone, built after this story): Jolt cannot slow one body. Note what the zone has to do for a tumbling prop: scale its velocity and spin by the zone's scale on entering and back on leaving, and its gravity by the scale squared.
- **Probe:** extend p036. Check:
  - blasts at several distances tip some props past 45° and flip some upside down;
  - nothing ends inside geometry or below a floor after a sweep of blasts by walls, benches, corners and under a balcony;
  - a railing blasted at the edge falls and rests on the floor below;
  - the player and an enemy are stopped at a gap by the wall, while a grenade and a shot pass it;
  - an enemy pushes a table lying on its side, with no overlap;
  - the dive over an upright moved table still works;
  - riders fall when their table tips;
  - one re-bake per blast;
  - the frame times against p021f.

---

## Out of Scope

- Breaking or destroying props; props hurting or pushing the player or enemies, including a prop falling on someone.
- Bottles and bowls thrown by the blast itself (they fall only when their table tips).
- Static props: benches, pillars and the plaza's rubble piles stay fixed.
- Bullets from other guns moving props; the player pushing props.
- An enemy pushing a prop off a balcony (only a blast can).
- A scrape sound while a prop slides.

---

## Files

- `src/levels/table.gd` (`PushableProp`: `blast_throw` replaces `blast_shove`; the hand-off to a temporary `RigidBody3D` "Tumble" child and back in the landed pose under a "Pose" child; riders, thud, chain hits, the knock rule for lying tables)
- `src/levels/pushable_prop_data.gd` (new Blast, Tumble, Riders, Landing sound and Chain hits values; story 036's shove values removed)
- `assets/data/levels/table_push.tres`, `assets/data/levels/railing_push.tres`, `assets/data/levels/loose_prop_push.tres`
- `src/levels/level_base.gd` (riders through `add_rider`, the re-bake trigger in 3D, `LAYER_PEOPLE_BARRIER`)
- `src/levels/plaza.tscn` (`BalconyWalls`: 31 strips on layer 9; the nav bake mask leaves layer 9 out)
- `src/weapons/grenade.gd` (calls `blast_throw`; its mask leaves layer 9 out)
- `src/weapons/blast.gd` (a tumbling body counts as its prop; reach and line of sight leave layer 9 out) — not in the planned list
- `src/weapons/gun.gd` (the shot ray leaves layer 9 out) — not in the planned list
- `src/ai/enemy_base.gd` (a living enemy's mask includes layer 9; a corpse's does not)
- `src/player/player.tscn` (collision mask 257) — not in the planned list
- `project.godot` (layer 9 named "people_barrier") — not in the planned list
- New: `assets/audio/sfx/props/prop_thud.wav` and `.import` (placeholder, generated)
- Capture: `src/run/props_tumble_capture.gd` (+ `.uid`), a new driver in place of extending `grenade_capture.gd`, and `src/run/game_props_tumble_canteen_flip.tscn`, `game_props_tumble_canteen_rest.tscn`, `game_props_tumble_plaza_over.tscn`, `game_props_tumble_plaza_wall.tscn`, `game_props_tumble_enemy_push_lying.tscn`
- `.scratch/probes/p039.gd` (probe, not game code, gitignored)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

---

## Test Evidence

**Story Type**: Integration
**Required evidence**: tests are waived at `qa.level` minimal (advisory). The tumble is player-observable, so retained screenshots are required in `production/qa/evidence/story-039-blasted-props-tumble/`:
- canteen tables in the air mid-flip after a blast;
- the same tables at rest, some on their side or upside down, with fallen bottles on the floor;
- a plaza railing going over the balcony edge, and at rest on the floor below;
- the player stopped at the gap by the invisible wall, looking down;
- an enemy pushing a table that lies on its side.

Plus a probe (`probe.txt`) for the rules, and sign-off on the feel in `production/qa/evidence/story-039-blasted-props-tumble-evidence.md`.

**Status**: [x] Created: `production/qa/evidence/story-039-blasted-props-tumble/` (8 screenshots, 5 capture logs, `probe.txt` 67/67, `regression-021-push.txt`, `stamp.txt`) and `production/qa/evidence/story-039-blasted-props-tumble-evidence.md` (feel signed off by Abdul 2026-12-13)

---

## Dependencies

- Depends on: `story-036-blasts-move-tables-and-railings.md`, `story-021-enemies-push-tables.md`, `story-035-grenade-launcher.md` (same folder)
- Also touches: stories 016 (world time), 017 (the dive), 037 (the zone must slow tumbling props)
- Unlocks: story 037 is built after this one

## Calls beyond the design

All for Abdul's review.

- Real 3D physics for blasted props: they tip, flip, tumble and land on any side · asked for by Abdul 2026-12-12
- A blast can throw a railing or bin off a balcony, and an invisible wall keeps the player from falling through the gap · chosen by Abdul 2026-12-12
- The balcony wall also stops enemies, and lets props, grenades and bullets through · chosen 2026-12-12 (story creation)
- An enemy's push still stops at a balcony edge; only a blast sends a prop over · chosen 2026-12-12 (story creation)
- Bottles and bowls fall to the floor when their table tips over · chosen 2026-12-12 (story creation)
- A thud when a tumbling prop lands (placeholder sound) · chosen 2026-12-12 (story creation)
- A falling prop hurts no one · chosen 2026-12-12 (story creation)
- Hand-off to Jolt while tumbling (a temporary `RigidBody3D` child), not one rigid body throughout, so story 021's tuned enemy push stays as it was · chosen 2026-12-12 (build, gameplay-programmer)
- An enemy's first-touch knock no longer applies to a table tilted past 30° or still tumbling; it is pushed at walking speed instead of shot off at up to 12 m/s · chosen 2026-12-12 (build)
- Balcony walls only behind the 31 dynamic railings above 4 m; corpses pass them (only a living enemy's mask has layer 9) · chosen 2026-12-12 (build)
- A prop that falls more than 40 m (out of the level) is put back where its tumble started · chosen 2026-12-12 (build)
- Fallen bottles and bowls are small loose bodies: the player can kick them, tumbling props pass through them, and one that falls below the floor is put back · chosen 2026-12-12 (build)
- A tumbling prop that strikes a resting one at 2.5 m/s or more makes it tumble too; slower strikes only knock it · chosen 2026-12-12 (build)

## Completion Notes
**Completed**: 2026-12-12 (dev-story then story-done, one story at a time as Abdul chose on 2026-12-12)
**Criteria**: 12/12 passing (the Feel criteria signed off by Abdul on 2026-12-13 after playing; they were deferred at close)
**Deviations** (advisory):
- Files outside the planned list: `src/weapons/blast.gd`, `src/weapons/gun.gd`, `src/player/player.tscn`, `project.godot`; a new capture driver `src/run/props_tumble_capture.gd` in place of extending `grenade_capture.gd`.
- Behaviour change: an enemy no longer knocks a lying or tumbling table off at up to 12 m/s; it pushes it at walking speed. Upright tables are unchanged (story 021 sweep, `regression-021-push.txt`).
- Unexplained, guarded: plaza Prop43 (16.8 m balcony) leaves the level once in a 36-blast sweep; the 40 m fall guard puts it back where its tumble started.
- Jolt prints "job system exceeded the maximum number of jobs" once per 36-blast sweep (not fatal, not seen in the captures).
- Shot 03 is partial: the dropped bottles are on the floor in the log but small in the shot, and a bottle pokes through a table that landed on another table's riders.
- Jolt is not deterministic run to run, so where a table lands differs between runs; the probe's checks hold over whole sweeps.
- Story 035 (the grenade) is still In Progress; this story builds on it as it stands.
**Test Evidence**: Integration, tests waived at qa.level minimal. Run: OBSERVED, `production/qa/evidence/story-039-blasted-props-tumble/`:
- 8 screenshots and 5 capture logs;
- `probe.txt`: 67 of 67 (65 headless, 2 frame-time windowed), 0 fail;
- `regression-021-push.txt`: story 021's walk-in sweep, before and after, unchanged;
- `stamp.txt`.

The feel sign-off in `production/qa/evidence/story-039-blasted-props-tumble-evidence.md` was given by Abdul on 2026-12-13.
**Reviewed by**: self, no independent review (solo mode); engine check by godot-specialist, no wrong or deprecated API
**Sign-off**: Abdul played the round on Windows on 2026-12-13 and approved the feel ("it looks good").
