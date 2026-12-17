# Story 047: Players in the world: own view per player, teammates as bodies

> **Epic**: Multiplayer
> **Status**: Complete
> **Layer**: N/A (minimal)
> **Type**: Integration
> **Estimate**: L
> **Manifest Version**: N/A (minimal — no control manifest)
> **Last Updated**: 2026-12-13

## Context

**GDD**: `design/game-brief.md`
**Requirement**: Brief MVP feature 43 "Online co-op"; multiplayer epic item 4.

**Why**: Every player needs their own first-person view, and needs to see the others. Today `src/run/game.tscn` has one `Player`, and the HUD (`StatusBar`), `Crosshair`, `UpgradeOffer` and others are wired to it by node path. `LevelBase.player_start` is one marker.

**ADR Governing Implementation**: N/A (minimal — no ADRs)
**ADR Decision Summary**: N/A (minimal — no ADRs)
**ADR Version**: N/A (minimal — no ADRs)

**Engine**: Godot 4.7 | **Risk**: HIGH (4.7 timeline row in `docs/engine-reference/godot/VERSION.md`)
**Engine Notes**: `MultiplayerSpawner`, `MultiplayerSynchronizer` and `set_multiplayer_authority()` are in `docs/engine-reference/godot/modules/networking.md`. Its "Common Mistakes" list setting authority on spawned nodes. The human rig and its animations come from story 020.

**Control Manifest Rules (this layer)**: N/A (minimal — no control manifest)

---

## Acceptance Criteria

- [x] **Each player is in the run.** Every player in the session spawns at their own start point. Each level gets 4 start markers, so nobody overlaps.
- [x] **What stays local.** Each player's camera, viewmodel, HUD, crosshair, screen looks (heart vignette, ability look), heart sound and own footsteps exist only on their own machine. A teammate has none of them there.
- [x] **Each player moves themselves** (D1). Movement, the dive and aim respond on the player's own machine at once, as in solo.
  - The others receive that player's position, facing, look pitch and state (walking, diving and its phase, consuming, reloading, the gun in hand) at a rate set in data.
  - They show it smoothed (interpolated), with no jitter at 100 ms of added lag.
- [x] **Teammates have bodies** (D13).
  - The human rig of story 020 with a player skin, tinted per player's colour.
  - Walk and run animations from speed, the body and arms following the look pitch, and the gun in hand as a prop per gun.
  - Poses for the dive and for drinking or smoking, a muzzle flash on their shots, and their footsteps in 3D.
  - Their Steam name (or "Player N" over ENet) above the head, readable across the level and faded behind walls.
- [x] **Collisions.**
  - Players pass through each other, so nobody blocks a doorway or a stair for a teammate.
  - Every player collides with the world, props and the enemy-door barriers (story 040) as in solo.
- [x] **A player who leaves** disappears cleanly: no body, no name, no errors.
- [x] **Solo is unchanged:** one player, wired as today. The latest regression probes pass.

---

## Implementation Notes

- Split the player scene. The local player keeps everything. A `RemotePlayer` scene gets the body, the name and a synchronizer. Systems wired by node path in `game.tscn` (`StatusBar`, `Crosshair`, `UpgradeOffer`, …) are wired to the local player when it spawns, not in the scene file.
- Find every lookup of "the player" (`get_first_node_in_group("player")` in `enemy_base.gd`, `drop_pickup.gd`, `buy_door.gd`, `explosion.gd`, `slot_cues.gd`, …). Each becomes either "the local player" (screens, sound) or "the nearest player" (enemies, story 048).

---

## Out of Scope

- Enemies, shooting, pickups and the economy online (stories 048-052).
- Custom player models or cosmetics.

---

## Files

- New: `src/player/remote_player.tscn`, `remote_player.gd` (+ `.uid`): a teammate, as `Players/<peer id>` on every machine. It has no collider and no camera, HUD, screen look or sound beyond its own 3D footsteps, and is not in the "player" group. It is drawn 100 ms behind its snapshots, on real time, with starvation backoff.
- New: `src/player/player_snapshot.gd` (+ `.uid`): the 32-byte versioned state a player sends: position, facing, look pitch, walking, dive and its phase, consuming, reloading, gun in hand, shot counter, physics-clock stamp.
- New: `src/player/player_sync_data.gd` (+ `.uid`), `assets/data/net/player_sync.tres`: send rate (30 Hz), interpolation delay (100 ms), teleport snap, starvation backoff, and the slot colours for the tint and the name.
- New: `src/run/player_roster.gd` (+ `.uid`): the `Players` node in `game.tscn`. It spawns and frees teammates from the Session's player list. It sends this machine's snapshot as raw packets, the host forwards them with the real sender's id, and it hands each received snapshot to its teammate. In solo it sends nothing.
- New: `src/player/player_body.gd`, `player_body_data.gd` (+ `.uid`), `assets/data/net/player_body.tres`: the teammate's body.
  - It is story 020's `EnemyVisual`, built from its own data (skin enemy_b, tinted by slot colour).
  - Walk and run come from speed, with a look-pitch lean and a gun prop per gun.
  - It has a muzzle flash with the pistol attack clip, dive and drink/smoke poses, reload, 3D footsteps and a landing sound.
  - It runs on real time, so a local hitstop does not freeze it.
- New: `src/player/player_pose_modifier.gd` (+ `.uid`): a `SkeletonModifier3D` after the rig's own. It adds the pitch lean and a two-bone reach (dive arms, hand to mouth), with bones resolved once.
- New: `src/player/player_name_tag.gd` (+ `.uid`): the name over the head ("Player N" over ENet, the Session's name on Steam), in the slot colour. It keeps its on-screen size past 6 m and fades to 30 % behind walls (one ray every 0.1 s).
- `src/run/game.tscn`: the `Players` node (`PlayerRoster`). The local player stays the scene's `Player` on every machine, so the HUD, crosshair and upgrade wiring are unchanged.
- `src/run/level_rotation.gd`: `_local_slot()`; the local player is placed at `get_player_start_transform(_local_slot())` on every level load. Solo, and a missing Session, use slot 1.
- `src/levels/level_base.gd`: `START_NAME_FORMAT "PlayerStart%d"`, `get_player_start_transform(slot)`. Slot 1 is `player_start`; a missing marker falls back to a spacing beside it, with a warning.
- `src/levels/canteen.tscn`, `src/levels/plaza.tscn`: markers `PlayerStart2`-`PlayerStart4`, 1.5 m apart in a row from `player_start`.
- `src/net/session.gd` (story 045's, uncommitted): `is_leaving()`, so a leaving player stops sending.
- `.godot/global_script_class_cache.cfg`: rewritten by the import (the repo tracks it).

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

---

## Test Evidence

**Story Type**: Integration
**Required evidence**: tests waived at `qa.level` minimal (advisory). Required, in `production/qa/evidence/story-047-players-in-the-world/`:
- retained screenshots from one player's view of a teammate walking, diving and drinking, with the name over their head;
- a probe log over ENet: spawn points, smoothing error at 100 ms of added lag, a leave;
- the solo regression probes.

**Status**: [x] Created: `production/qa/evidence/story-047-players-in-the-world/` (screenshots 01 walking, 02 diving, 03 drinking, 04 name behind a wall, from the host's view, plus 05 and 06 from test scenes as support; capture logs and frame map; probes over ENet: t 55/55, r 85/85, solo 20/20 on the final code; story 045's probe 149/0; solo regressions 037, 039, 040, 043; `stamp.txt`) and `production/qa/evidence/story-047-players-in-the-world-evidence.md`

---

## Dependencies

- Levels (story 062): clients must now load the carpark as the single endless map (`assets/data/levels/levels.tres`, `endless`), not the canteen and plaza; there is no exit and no travel.
- Depends on: `story-045-menu-and-network-session.md` (same folder); `../last-dose/story-020-enemy-models-and-animations.md` (the rig)

## Decisions this story needs (confirmed by Abdul 2026-12-13: "keep all")

- D1 (each player moves themselves; the host decides the rest), D13 (how players look)

---

## Completion Notes
**Completed**: 2026-12-13 (closed by `/build-all-stories 44-55`)
**Criteria**: 7/7 passing.
**What it is**:
- Each machine keeps its own `Player` (camera, viewmodel, HUD, screen looks, heart sound) at its slot's start. Each level has 4 markers, 1.5 m apart.
- Each player sends a 32-byte snapshot at 30 Hz: position, facing, pitch, walking, dive phase, consuming, reloading, gun, shot counter. The host forwards it with the sender's id.
- Teammates are `Players/<peer id>`, drawn 100 ms behind with no collider. Each has story 020's rig in the slot colour, a gun prop, poses, a muzzle flash, 3D footsteps, and a name that fades behind walls.
**Deviations**: advisory only.
- The Implementation Notes' scene split was not needed. The local player stays the scene's `Player` on every machine, so `player.tscn`, `player_controller.gd` and the `game.tscn` wiring are unchanged.
- The rig is reused by composition (`PlayerBody` builds `EnemyVisual`), so `enemy_visual.gd` is unchanged.
- The "player" lookups are unchanged and still find each machine's own `Player`. Which ones become "the nearest player" is story 048's call (`enemy_base.gd`) and story 051's (`drop_pickup.gd`). The decision log's earlier line that they were "tagged" overstated it: they carry no tag in the code.
- The Steam name over the head is the Session's name, which story 046 fills from Steam. It has only been seen as "Player N" over ENet, because stories 044 and 046 wait on Abdul's Steam check.
**Test Evidence**: Integration; tests waived at qa.level minimal. Run: OBSERVED, `production/qa/evidence/story-047-players-in-the-world/` and `production/qa/evidence/story-047-players-in-the-world-evidence.md`.
- Screenshots 01-04, from the host's view, each SEEN.
- Probes over ENet on the final code:
  - t 55/55: smoothing at 100 ms added lag, mean 0.0005 m, max 0.045 m, jitter p95 0.024 m/s;
  - r 85/85;
  - solo 20/20.
- Story 045's probe 149/0. Regressions 037 32/32, 039 65 + 2 not run (as before), 040 24/24, 043 68/68.
**Fix rounds**: 2.
1. Screenshots 02 and 03 hid the body, so they were retaken in a lit spot. The stale `name_height` setting was removed.
2. From the engine check: the body and the name run on real time, so a local hitstop no longer slides the body. The pose no longer allocates each frame. Nits fixed.
**Reviewed by**: self, no independent review (solo mode). Engine check by godot-gdscript-specialist: nothing blocking. NOT SOURCEABLE, and run on 4.7.2 by the probes and renders:
- `SkeletonModifier3D._process_modification`, and the global-pose calls;
- the Label3D properties;
- the four-argument ray query;
- `send_bytes` / `peer_packet`.
**Known limits**:
- A killed player's body lingers until the Session drops the peer: 5.6-7.3 s with the 5 s drop timeout (data). A normal leave is gone at once.
- Not covered:
  - a run under a real hitstop;
  - the footsteps by ear;
  - the cigarette pose (it is the coffee pose);
  - a teammate inside a slow-motion zone (story 050).
- The teammate leans back while shooting. That is the rig's own pistol clip; enemies do the same (`06-shoot-pose-enemy-vs-teammate.png`).
**Sign-off**: none needed (Integration).

## Calls beyond the design
- Each call is kept and logged on 2026-12-13 in `production/session-logs/decision-log.md`.
- **The stream:** raw packets rather than a MultiplayerSynchronizer, a 32-byte snapshot, 30 Hz, 100 ms delay, a 4 m teleport snap, and starvation backoff of the overrun + 0.035 s. In `src/run/player_roster.gd`, `assets/data/net/player_sync.tres`.
- **Start markers:** 1.5 m apart in a row, with a fallback beside `player_start` for a missing one. In `src/levels/level_base.gd`, `canteen.tscn`, `plaza.tscn`.
- **The body** (`src/player/player_body.gd`, `assets/data/net/player_body.tres`):
  - one skin (enemy_b) tinted 75 % by the slot colour;
  - the closest enemy gun prop for each player gun;
  - the pistol attack clip for every shot;
  - dive tilts [0, 40, 80, 88, 35]°;
  - the hand to the mouth for coffee and cigarettes;
  - the local footstep loop on a 3D player, pitched by speed;
  - real time for its clips.
- **The name:** 48 px with outline 14, a fixed size past 6 m, fading to 30 % behind walls with one ray every 0.1 s. In `src/player/player_name_tag.gd`.
