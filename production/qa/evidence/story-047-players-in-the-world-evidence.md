# Story 047: Players in the world (own view per player, teammates as bodies): evidence

> **Story**: `production/epics/multiplayer/story-047-players-in-the-world.md`
> **Type**: Integration
> **Captured**: 2026-12-13 with Godot 4.7.2 (official Linux build).
> - Probes ran headless with real ENet on localhost, one Godot process per player.
> - Screenshots are Movie Maker 1280x720 at 30 fps under xvfb with the Compatibility renderer: a host with a window and a headless client. In the cloud that is software GL, so the light is darker than the Forward+ look of a Windows build.
> **Built by**: `/build-all-stories 44-55` (dev-story, then story-done), typed by Abdul on 2026-12-13.
> - Part A (spawn, start markers, the state stream, smoothing): network-programmer.
> - Part B (the teammate's body, poses, name tag): gameplay-programmer.
> **Depends on**: story 045 (Complete) and story 020 (the rig, Done). Story 044 (Steam) and story 046 (Steam lobbies) are still open, so names here are "Player N" over ENet. A Steam name comes from the Session's player list (story 046) and has not been seen on Steam.

## What a player sees

Every shot is from the host's own first-person view, with the client as the teammate.

| Shot | What it shows |
|---|---|
| [01-teammate-walking.png](story-047-players-in-the-world/01-teammate-walking.png) | The teammate running about 4.6 m away, with "Player 2" over the head. This is the canteen's dark start area. |
| [02-teammate-diving.png](story-047-players-in-the-world/02-teammate-diving.png) | The teammate in a dive across the view, 3.76 m away under the canteen's lamp. It is airborne (phase 2), the body is tilted 54° on its way to flat, the arms are forward and the name drops with the head. |
| [03-teammate-drinking.png](story-047-players-in-the-world/03-teammate-drinking.png) | The teammate standing 3.55 m away, facing the camera, with the left hand at the mouth (coffee) and the pistol in the right hand. The name is at full opacity. |
| [04-name-behind-wall.png](story-047-players-in-the-world/04-name-behind-wall.png) | The teammate behind a real canteen wall. Only the name shows through, faded to 30 %. |
| [05-pose-test-fake-stream.png](story-047-players-in-the-world/05-pose-test-fake-stream.png) | Supporting evidence only. It is a test scene fed a made-up snapshot stream, not a player's view. It shows the run, the airborne dive with arms forward, the slide lying flat, the coffee pose, the pitch-down bend, a shot with the muzzle flash, and the name faded behind a box. Log: [pose_test_log.txt](story-047-players-in-the-world/pose_test_log.txt). |
| [06-shoot-pose-enemy-vs-teammate.png](story-047-players-in-the-world/06-shoot-pose-enemy-vs-teammate.png) | Supporting evidence only. A pistol enemy and a teammate fire at the same point and take the same pose: the upper body leans back and the aim turn is capped at 60°. That pose is the rig's own pistol clip, not this story's code. Log: [shoot_compare_log.txt](story-047-players-in-the-world/shoot_compare_log.txt). |

- **How the shots were made:** [capture_frame_map.txt](story-047-players-in-the-world/capture_frame_map.txt) maps each PNG to its frame and lists the teammate's state at that frame (walking, dive phase, tilt, reach, item, name alpha, occluded).
- **Logs:** run 1 ([host](story-047-players-in-the-world/capture_run1_host.log.txt), [client](story-047-players-in-the-world/capture_run1_client.log.txt)), run 2 ([host](story-047-players-in-the-world/capture_run2_host.log.txt), [client](story-047-players-in-the-world/capture_run2_client.log.txt)) and run 3 ([host](story-047-players-in-the-world/capture_run3_host.log.txt), [client](story-047-players-in-the-world/capture_run3_client.log.txt)).
- **Drivers:** [p047b_shot.gd.txt](story-047-players-in-the-world/p047b_shot.gd.txt) with [p047b_shot.sh.txt](story-047-players-in-the-world/p047b_shot.sh.txt) for runs 1 and 2; [p047b_shot3.gd.txt](story-047-players-in-the-world/p047b_shot3.gd.txt) with [p047b_shot3.sh.txt](story-047-players-in-the-world/p047b_shot3.sh.txt) for run 3; [p047b_pose.gd.txt](story-047-players-in-the-world/p047b_pose.gd.txt) and [p047b_shoot.gd.txt](story-047-players-in-the-world/p047b_shoot.gd.txt) for the test-scene shots.
- **Retakes:** run 1's diving and drinking shots hid the body in shadow or behind a table, so only the name showed. Run 3 retook both in the canteen's lit area. Only the two players were moved; the level and its lighting are unchanged.

### Review notes (build-all-stories)
- The four player-view shots show what the story asks for: a body, its name, walking, diving, drinking, and the name faded behind a wall.
- The canteen is dark under software GL, so 01 and 04 are dim. A Windows build will look brighter.
- In the dive, the hands end near the head rather than fully stretched. It still reads as a dive. It can be tuned with `dive_reach_offset` in `assets/data/net/player_body.tres`.
- Not seen and not heard: the cigarette pose (it is the same pose as coffee) and the footsteps. The logs only show the footstep level: 1.0 while walking, 0 otherwise.

## Two copies over ENet: the probe

- **Script:** [p047.gd.txt](story-047-players-in-the-world/p047.gd.txt) (part A); [p047.gd.partb.txt](story-047-players-in-the-world/p047.gd.partb.txt) is the version used after part B.
- **Driver:** [p047_run.sh.txt](story-047-players-in-the-world/p047_run.sh.txt). Each player is a separate headless Godot running the real `Session` and `game.tscn`.
- **The one check part B changed:** "a teammate has no camera, HUD, screen look or sound" now allows the body's own 3D footstep and landing players, which the story requires. Any other sound still fails it.

| Scenario | Result | What it covers |
|---|---|---|
| t (two players, final code) | 55 / 55 | **Spawn.** The host at slot 1's start and the client at slot 2's, both distinct.<br>**The stream.** The client walks, turns, pitches its look and dives. The host receives every state: walking, each dive phase, the turn, the look pitch, the gun in hand, consuming and reloading. Each snapshot matches the client's true sample with the same physics-clock stamp.<br>**Smoothing,** with 100 ms of added lag plus the 100 ms interpolation delay: mean error 0.0005 m, p95 0.0014 m, max 0.0448 m (during the dive); drawn speed jitter p95 0.024 m/s, max 0.034 m/s over 158 steady pairs; 0 starved frames after the 0.5 s warm-up on either machine.<br>**The rest.** The host walks through the teammate's body. Both levels and travel to the plaza work: the same teammate node follows to slot 2's start with no frame drawn in between. The client leaves: its body and name are gone after 0.02 s and the run goes on. |
| r (three players, one killed, final code) | 85 / 85 | Three distinct starts. Each machine shows the other two, one through the host's forward. The third player's process is killed (SIGKILL): its body goes when the Session reports the drop (5.62 s on the final code). The host leaves and the clients end cleanly. |
| r repeats | 255 / 0 over 3 runs | [probe_r_repeats.txt](story-047-players-in-the-world/probe_r_repeats.txt): the killed player's body went after 6.1, 7.3 and 6.1 s. |
| solo (final code) | 20 / 20 | No Players children, nothing sent or received. The local player is the scene's `Player`, wired as today, at `player_start` in the canteen and at slot 1 after travel to the plaza. Each level's 4 starts have their own marker on the floor, clear of walls and props, and at least 1.0 m apart. |

Logs:
- part A: [probe_t.txt](story-047-players-in-the-world/probe_t.txt) (3 runs of 55 / 55), [probe_r.txt](story-047-players-in-the-world/probe_r.txt), [probe_solo.txt](story-047-players-in-the-world/probe_solo.txt);
- after part B: [probe_t_partb.txt](story-047-players-in-the-world/probe_t_partb.txt), [probe_solo_partb.txt](story-047-players-in-the-world/probe_solo_partb.txt);
- after fix round 1: [probe_t_partb2.txt](story-047-players-in-the-world/probe_t_partb2.txt), [probe_solo_partb2.txt](story-047-players-in-the-world/probe_solo_partb2.txt);
- after fix round 2 (the final code): [probe_t_partb3.txt](story-047-players-in-the-world/probe_t_partb3.txt), [probe_solo_partb3.txt](story-047-players-in-the-world/probe_solo_partb3.txt), [probe_r_final.txt](story-047-players-in-the-world/probe_r_final.txt), and the pose test again, [pose_test_log_partb3.txt](story-047-players-in-the-world/pose_test_log_partb3.txt). Every pose value matches the first run to 0.0014°.

**Known limit (not a criterion):** a killed player's body lingers until the Session drops the peer. With the 5 s drop timeout in `session.tres` that took 5.6–7.3 s, and once over 8 s in 6 runs. A player who leaves normally is gone at once (0.02 s above). The timeout is data and can be lowered.

## Solo is unchanged

| Probe | Result | Log |
|---|---|---|
| 037, slow-motion zones | 32 / 32 | [regression-037.txt](story-047-players-in-the-world/regression-037.txt) |
| 039, props | 65 pass, 0 fail, 2 not run (frame time needs a window, as before) | [regression-039.txt](story-047-players-in-the-world/regression-039.txt) |
| 040, enemy doors and the player barrier | 24 / 24 | [regression-040.txt](story-047-players-in-the-world/regression-040.txt) |
| 043, plaza floor | 68 / 68 | [regression-043.txt](story-047-players-in-the-world/regression-043.txt) |
| 045, menu and session (all scenarios, one round) | 149 / 149 (solo 13, e 8, b 15, a 33, d 65, c 15) | [probe_p045_final.txt](story-047-players-in-the-world/probe_p045_final.txt) |

- **Headless main scene**, 600 frames: [headless_main_scene.log](story-047-players-in-the-world/headless_main_scene.log). Exit 0, no script errors.
- **`game.tscn` run directly**, 900 frames: [headless_game_direct.log](story-047-players-in-the-world/headless_game_direct.log). Exit 0, `LEVEL loaded canteen visit=0 first_wave=1`, no script errors. The exit-time "resources still in use" line also appears in earlier stories' logs.
- All of these ran on the final code, after fix round 2. The engine ERROR lines in the 045 probe are the same deliberate ones as in story 045: a taken port, an unresolvable address, a dead server, and the occasional "Unable to send packet on channel 0". The earlier run, after part A, is kept as [probe_p045_regression.txt](story-047-players-in-the-world/probe_p045_regression.txt).

## Engine check (godot-gdscript-specialist, report only)

**No BLOCKING findings.** Fix round 2 fixed these:
- **Hitstop:** during the local player's hitstop, the teammate's body slid while its blends, tilt and footsteps froze. The body now runs on real time, as `RemotePlayer` does.
- **Per-frame allocation:** the pose was rebuilt each frame from new Dictionaries and Arrays, with bone lookups by name. Bones are now resolved once, into typed fields.
- **Nits:**
  - the name tag writes its colours only when they change and reuses one ray query;
  - two numbers moved to `PlayerBodyData`, and the wrap range to `PlayerSnapshot`;
  - typed connection blocks in the roster, a typed name-tag export, and the enum used in place of a magic 0.

Left as is:
- The stream stays on channel 0. A separate transfer channel was suggested from memory, not from the docs.
- **NOT SOURCEABLE** (used as the project's own `EnemyPoseModifier` already does on 4.7.2, and seen working in the renders):
  - `SkeletonModifier3D._process_modification`, `Skeleton3D.get_bone_global_pose` / `set_bone_global_pose`;
  - the Label3D properties;
  - the four-argument `PhysicsRayQueryParameters3D.create`;
  - `send_bytes` / `peer_packet` on the multiplayer peer;
  - `AudioStreamPlayer3D.pitch_scale` and `bus`.

## Checks on the final code

- **Parse check:** ok for every script touched in fix round 2:
  - player_pose_modifier.gd, player_body.gd, player_body_data.gd, player_name_tag.gd;
  - remote_player.gd, player_snapshot.gd, player_roster.gd.
  Every other part A and part B script passed in its own round.
- **`--import`:** exit 0, 0 ERROR lines.
- **Probes:** t 55 / 55, solo 20 / 20, r 85 / 85.
- **Pose test:** the same values as before the fix.
- **Regressions:** 037, 039, 040, 043 and 045 as above.
- **Headless runs:** both exit 0.
- **Not run:** no probe runs under a real hitstop (`Engine.time_scale` below 1). The real-time path is only exercised at time scale 1. Also not covered: the footsteps by ear, the cigarette pose, and a Steam name on a real Steam account (stories 044 and 046 are still open).

## Acceptance criteria

| Criterion | Evidence |
|---|---|
| Each player is in the run, at their own start; 4 markers per level | Scenarios t and r (distinct starts for 2 and 3 players); solo checks every marker in both levels |
| What stays local | t and r: a teammate has no camera, HUD, screen look or sound but its own 3D footsteps, and the "player" group finds only the machine's own `Player` |
| Each player moves themselves; others see it smoothed at 100 ms added lag | t: every state arrives, and the error and jitter figures above. Rate (30 Hz) and delay (100 ms) are in `assets/data/net/player_sync.tres` |
| Teammates have bodies: rig, tint, walk and run, pitch, gun prop, dive and drink poses, flash, 3D footsteps, name faded behind walls | Shots 01–04, with 05 and 06 as support; `assets/data/net/player_body.tres` |
| Collisions: players pass through each other; each collides with the world as in solo | t: no collider on a teammate, and the host walks through it. The local player is unchanged, and 040 (barrier) and 043 (floor) pass |
| A player who leaves disappears cleanly | t: gone after 0.02 s with no errors; r: a killed player goes when the drop is reported |
| Solo is unchanged | The solo scenario and the regression table above |

## After story 048

Story 048 changed two files this stamp covers: `src/player/remote_player.gd` (a teammate's newest position and `is_targetable()`, for enemy targeting) and `src/run/level_rotation.gd` (travel in one place, the first-wave hold). The stamp shows them CHANGED for that reason. This story's probes were rerun on 048's final code and pass: `t` 55 / 0 (and 5 of 5 repeats), `solo` 20 / 0, `r` 85 / 0. The logs are in story 048's evidence folder (`probe_p047_*_final.txt`).

## After story 049

**Files changed.** Story 049 (shooting online) changed six files this stamp covers, so the stamp shows them CHANGED:
- `src/run/player_roster.gd`: it adds a `ShotSync` child online and counts the hits this player takes.
- `src/player/player_snapshot.gd`: version 2. Byte 31 is that hit counter, which teammates flinch on.
- `src/player/remote_player.gd`: `hits_taken`, `shot_heard` and `hear_shot`.
- `src/player/player_body.gd`, `player_body_data.gd` and `assets/data/net/player_body.tres`: the flinch, and 4 `Shot3D` voices that play a teammate's shots in 3D.

**The probe changed with it.** On 049's final code, `t` scored 49 / 6 and `r` 71 / 14, all from two of p047's assumptions:
- p047 counted every child of `Players` as a teammate. It now counts `get_remote_players()`, the roster's own list.
- p047 allowed only footsteps and landing sounds on a teammate's body. It now also allows its `Shot3D` voices, up to the number in its data.

A new check says the roster holds exactly one `ShotSync` online and none in solo. Only check counts and allowed sounds changed: no limit or timing. The updated probe is `story-049-shooting-online/p047.gd.txt`.

**Results.**
- **Pass:** `t` 57 / 0 and `solo` 21 / 0, each the old total plus the new `ShotSync` checks.
- **`r` depends on the drop timing.** It was 86 / 2 in 3 runs, and 88 / 0 in story 049's final suite (after the ENet throttle fix, which does not change the drop), where the drop took 7.45 s. The 2 fails are the drop timing.

**Drop timing.** A killed player is now gone only after about 8.0 s, at the probe's limit of the 5 s drop timeout + 3 s. This story measured 5.6-7.3 s.
- **Why.** ENet checks its timeout only when a resend is due, and each resend waits twice as long as the one before. With the host's measured round trip to the killed player (30 ms, variance 28 ms), the checks fall at 4.4 s and then 8.9 s, so the drop is seen at about 8.9 s.
- **What it means.** The real drop time is anywhere from 5 to 10 s, set by the round trip. That is a property of story 045's transport.
- **Not fixed here.** A drop timer of the game's own in `Session` would fix it, but that changes story 045's design, so it is listed for Abdul. The limit was not loosened.

The logs are `story-049-shooting-online/p047_<scenario>_probe_s049p<n>.txt` and `p047_<scenario>_probe_final2.txt`. The `r` logs from `s049p3` on carry the round-trip INFO lines. In `final2` the model predicted 7.1 s for the victim, and the drop took 7.45 s.

## After story 050

Story 050 changed `player_roster.gd` to create PropSync and ZoneSync online, and gave each RemotePlayer on the host a capsule on layer 11 that only props collide with (in `prop_sync.gd`; RemotePlayer itself is unchanged). This story's probe on that code: t 57 / 0, solo 21 / 0, r 88 / 0 (the drop took 7.73 s) ([production/qa/evidence/story-050-props-zones-and-time-online/suite_summary_final.txt](../../../production/qa/evidence/story-050-props-zones-and-time-online/suite_summary_final.txt)).

## After story 051

Story 051 added PlayerStateSync and PickupSync to `src/run/player_roster.gd`, both online only. This story's probe on story 051's code: t 57 / 0, solo 21 / 0, r 86 / 2. The 2 FAILs are the drop timing, 8.00 and 8.02 s against 8.0 s. Since story 049 every run sits at 7.4-8.0 s, and story 049 left drop detection open. Two reruns gave 7.42 s (pass) and 8.00 s (fail). See story 051's evidence, "Checks on the final code" ([story-051-own-heart-kit-and-pickups/suite_summary_final.txt](story-051-own-heart-kit-and-pickups/suite_summary_final.txt)).

## After story 052

Story 052 (the economy online: EconomySync 0x42, CardSync 0x43, SlotSync 0x4D) ran this story's probe again on its final code, on 2026-12-14 (suite: `story-052-economy-online/suite_summary_final.txt`):
- p047: t 57/0, solo 21/0, r 86/2. The two FAILs are the drop timing (8.02 s and 8.00 s against 8.0 s), as at story 051's close; no 052 code is on that path.
See [story 052's evidence](story-052-economy-online-evidence.md).

## After story 053 (2026-12-15)

Story 053 adds a down pose to the teammate's body (`PlayerBody.set_down`, lying on its back) and a second line to the name tag ("DOWN m:ss", "OUT"). `RemotePlayer` gains `set_life`/`get_life`, and the tag's name now goes through `set_display_name`. See [story-053-down-revive-run-end-and-travel-evidence.md](story-053-down-revive-run-end-and-travel-evidence.md).

## After story 054 (2026-12-15)

- **Name tags** take their font from `hud_theme.tres` through `player_body.tres` `name_theme`, the same font as the teammate panel. The colour is still the slot colour, which the panel uses too.
  - Story 054's `tag` scenario checks this (12/0 in 5 runs), and `name-tag-font.png` shows it.
  - p047 (t 57, solo 21, r 88) passes unchanged.
- **Two tags overlap** when bodies stand in a line, as at the spawn. This predates 054.
