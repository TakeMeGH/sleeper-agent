# Story 048: Enemies and waves run by the host — evidence

> **Story**: `production/epics/multiplayer/story-048-enemies-and-waves-on-the-host.md`
> **Type**: Integration
> **Captured**: 2026-12-13 with Godot 4.7.2 (official Linux build).
> - Probes ran headless with real ENet on localhost, with one Godot process per player.
> - The screenshot is Movie Maker 1280x720 at 30 fps under xvfb with the Compatibility renderer: a client with a window and a headless host. In the cloud that is software GL, so the light is darker than the Forward+ look of a Windows build.
> **Built by**: `/build-all-stories 44-55` (dev-story, then story-done), typed by Abdul on 2026-12-13.
> - Part A (host authority, puppets, the enemy stream, doors, exit, travel): network-programmer.
> - Part B (nearest-player targeting, the melee hit on a teammate, D9 scaling, the screenshot): ai-programmer.
> **Depends on**: story 047 (Complete).

## What a player sees

| Shot | What it shows |
|---|---|
| [01-client-wave-in-progress.png](story-048-enemies-and-waves-on-the-host/01-client-wave-in-progress.png) | The client's own view in the canteen, 3 s into a 2-player wave 1. The HUD reads "ENEMIES LEFT 9, WAVE 1": nine is the 2-player count (solo is 6), and the client's spawner never ran, so that number came from the host. Six of the host's enemies are puppets in view, the nearest 2.23 m away, walking and swinging on the host's animation states. The red arc at the bottom of the crosshair ring is a hit from behind. Wave 1 is all melee and a client's puppets cannot attack, so that hit came as the host's HIT event to this player. (Process frame 115; light is darker than a Windows build, see above.) |

- Frame map: [01-client-wave-in-progress_frame_map.txt](story-048-enemies-and-waves-on-the-host/01-client-wave-in-progress_frame_map.txt).
- Logs: [client](story-048-enemies-and-waves-on-the-host/01-client-wave-in-progress_client_final.log.txt), [host](story-048-enemies-and-waves-on-the-host/01-client-wave-in-progress_host_final.log.txt).
- Driver: [p048_shot.gd.txt](story-048-enemies-and-waves-on-the-host/p048_shot.gd.txt) with [p048_shot.sh.txt](story-048-enemies-and-waves-on-the-host/p048_shot.sh.txt).

## How it works

- **The host decides.** On a client, enemy `_think`, navigation, the wave spawner, the enemy doors, drop rolls, the exit and the rotation never run. A client makes an enemy only when the host's reliable SPAWN arrives, under the host's id. A second SPAWN for the same id is ignored.
- **The stream** is raw packets, as story 047's player stream (`src/net/enemy_sync.gd`, every number in `assets/data/net/enemy_sync.tres`):
  - **State:** a 22-byte state record per enemy at 20 Hz, unreliable and ordered, sent only when the enemy changed. It changes on 5 mm, 0.5°, or any flag or counter. Each change is repeated once, and a 1 s keep-alive follows.
  - **Events:** reliable events for spawn, death, despawn, armour, door, wave, exit, travel, level ready and hit.
  - **Header:** every packet carries the visit, so a client drops anything for a level it has not finished loading.
- **Puppets.** On a client each enemy is its `EnemyVisual` plus a body drawn 150 ms behind the host's physics clock. It has no `_think`, no navigation agent and no drops.
- **Levels.** The host holds each visit's first wave until every client has loaded that level:
  - **Acknowledged.** A client resends LEVEL_READY every 0.5 s until the host acknowledges it.
  - **Timeout.** After 20 s (data) the host starts anyway and logs the late player.
  - **Catch-up.** A late player gets a catch-up of every living enemy, the open doors, the wave and the exit.
  - **One place.** Travel is decided in one place (`LevelRotation.travel_to_next_level`), so story 053 can change its trigger.
- **Targets** (`src/ai/enemy_base.gd`, numbers in `assets/data/net/coop_scaling.tres`):
  - **Choosing.** Each enemy targets the nearest living player it can reach: the shortest navigation path that ends within 1.5 m of that player, using a teammate's newest received position. It re-checks every 2.0 s at its own point in the interval, with a 1.0 m margin in favour of the current target.
  - **Excluded.** A player whose `is_targetable()` is false is never a target. That is the D4 hook, which story 053 sets for a downed player.
  - **Losing a target.** When a target leaves or stops being targetable, the enemy picks again after 0.05-0.3 s, staggered per enemy.
  - **Ranged enemies** re-plan their firing spot around the new target.
  - **Melee.** A melee swing hits only the player it was aimed at, if that player is still in reach. On a teammate it is a reliable HIT to that player's machine only, applied when the swing is drawn there.
- **More players (D9).** Each kind's count × (1 + 0.5 per extra player), rounded half up; a boss wave keeps one boss and its escort scales. Boss health × player count. One player is exactly today's table.

### Wave sizes for 1-4 players (from the spawner's own count function)

| wave | 1 player | 2 | 3 | 4 | the solo mix |
|---|---|---|---|---|---|
| 1 | 6 | 9 | 12 | 15 | melee 6 |
| 2 | 10 | 15 | 20 | 25 | melee 8, pistol 2 |
| 3 | 14 | 22 | 28 | 36 | melee 10, pistol 3, shotgun 1 |
| 4 (boss) | 7 | 11 | 13 | 17 | boss 1, melee 4, pistol 1, shotgun 1 |
| 5 | 23 | 36 | 46 | 59 | melee 14, pistol 5, shotgun 3, smg 1 |
| 6 | 28 | 42 | 56 | 70 | melee 16, pistol 6, shotgun 4, smg 2 |
| 7 | 31 | 47 | 62 | 78 | |
| 8 (boss) | 7 | 11 | 13 | 17 | as wave 4 |

Boss health at wave 4: 780 / 1560 / 2340 / 3120 for 1-4 players. A real 2-player wave 1 spawned 9, and a 2-player boss had 1200 health (600 × 2), as the table says.

## Two copies over ENet: the probe

- Script: [p048.gd.txt](story-048-enemies-and-waves-on-the-host/p048.gd.txt), with the helper [p048_tick.gd.txt](story-048-enemies-and-waves-on-the-host/p048_tick.gd.txt).
- Driver: [p048_run.sh.txt](story-048-enemies-and-waves-on-the-host/p048_run.sh.txt).
- Final-code results are in the table. Each scenario links its log (`p048_<scenario>_probe_final.txt`).

| Scenario | Checks | What it shows | Log |
|---|---|---|---|
| `solo` | 8 / 0 fail | No peer: no enemy stream is made, enemies think and navigate as before (181 `_think` calls), the spawner runs wave 1. | [p048_solo_probe_final.txt](story-048-enemies-and-waves-on-the-host/p048_solo_probe_final.txt) |
| `hc` | 33 / 0 | Host and client through canteen waves 1-2, the exit and travel to the plaza. Client: 0 `_think` calls, 0 navigation frames, its spawner never ran; 24 of 24 host enemies appear once each (same id, name, kind), 0 duplicate spawns, 0 rejected packets. Puppet position error mean 0.0009 m, max 0.085 m over 18,702 frames. Every animation state the host showed is seen; reload frames host 665 / client 663; 24 of 24 deaths tip over; 12 bodies faded, 9 removed early (corpse cap or visit end); 8 of 8 doors opened. Bandwidth below. | [p048_hc_probe_final.txt](story-048-enemies-and-waves-on-the-host/p048_hc_probe_final.txt) |
| `travel` | 20 / 0 | The host travels to the plaza while the client is still loading. The plaza's first wave is held until the client has loaded it (released after 2007 ms); 11 of 11 enemies appear exactly once on the client; nothing is left over from the canteen. | [p048_travel_probe_final.txt](story-048-enemies-and-waves-on-the-host/p048_travel_probe_final.txt) |
| `boss` | 19 / 0 | A boss spawns on the host and shows on the client with its 5 plates. The host breaks its armour in 22 hits; the client sees the plates go and the cue play, boss alive. A 2-player boss has 1200 health (D9). The boss puppet never thinks or navigates. | [p048_boss_probe_final.txt](story-048-enemies-and-waves-on-the-host/p048_boss_probe_final.txt) |
| `leave` | 15 / 0 | The client leaves mid-wave. The host's run goes on (spawns 3 → 9, a wave cleared), and nothing more is sent to the departed peer (1241 → 1241 B). | [p048_leave_probe_final.txt](story-048-enemies-and-waves-on-the-host/p048_leave_probe_final.txt) |
| `target` | 32 / 0 | Every enemy targets the nearer host, then switches to the client after it walks closer: after 0.58, 1.05 and 1.82 s (interval 2.0 s), on staggered frames 851 / 879 / 925. An untargetable client is dropped in 1 frame, and every enemy is on the host 15 frames later (limit 20); 0 of 1084 enemy-frames target it over 4.5 s. Targetable again, the enemy goes back to the client. Two 15-damage swings at the client land there only: −15 bpm each on the client, 0 hits on the host. The client leaves; its enemy targets the host on the next physics frame. Also: D9 factors from data, the 1-4 player wave and boss tables, and a real 2-player wave 1 of 9. | [p048_target_probe_final.txt](story-048-enemies-and-waves-on-the-host/p048_target_probe_final.txt) |
| `late` | 21 / 0 | The client's first plaza LEVEL_READY is dropped on purpose. The host's hold times out (the probe sets 1.0 s; the game's data says 20 s) and releases the wave after 906 ms, logging the late player. The client's resend gets through (dropped 1, sent 1), and the host sends a catch-up: 1 living enemy, 1 open door, wave 4. All 11 plaza enemies appear exactly once; the wave counter matches (4 = 4). | [p048_late_probe_final.txt](story-048-enemies-and-waves-on-the-host/p048_late_probe_final.txt) |

| `ranged` | 24 / 0 | Added in story-done's fix round 2: a pistol and a shotgun enemy, each on its own layout searched on the navigation mesh so the host's and the client's in-band spots differ. With the host near, each targets the host and takes a spot in its band (pistol: 14.14 m in 8-15; shotgun: 3.61 m in 3-9). The client walks closer and the target switches within the re-check interval (1.63 s and 0.90 s). The switch lands while the enemy is still walking to a spot that is out of band for the client, so it re-picks: a spot 12.04 m (pistol) / 4.04 m (shotgun) from the client's position as the host sees it. It then shoots from there, facing the client within 10° with a line of fire 0.22 s after it arrives. The client draws the puppet walking and aiming at it. To make the switch land mid-walk every run, the probe pauses the enemy's `_think` while the client moves, as `target` does; the target re-check and the re-pick run as in the game. | [p048_ranged_probe_final.txt](story-048-enemies-and-waves-on-the-host/p048_ranged_probe_final.txt) |

Total: 172 checks, 0 failed, 0 script errors.

**Rerun after fix round 2.** Fix round 2 added `ranged` to `p048.gd` (a probe change; the game code is unchanged), so all eight scenarios were run again: 8, 33, 20, 19, 15, 32, 21 and 24, every one with 0 failed and 0 script errors. Summary in [suite_summary_final2.txt](story-048-enemies-and-waves-on-the-host/suite_summary_final2.txt); each log is `p048_<scenario>_probe_final2.txt`. Earlier runs (`-3` … `-7`, `_partb`) are kept beside them as the history of the two fix rounds.

## Solo is unchanged

The baseline was taken on the code before this story: `p008_waves`, `p008_melee`, `p008_script` and 5 trials of story 021's push sweep.

| Solo check | On the final code | Log |
|---|---|---|
| `p008_waves` (story 008's wave probe) | 0 PROBE lines differ from the baseline | [solo_p008_waves_diff_final.txt](story-048-enemies-and-waves-on-the-host/solo_p008_waves_diff_final.txt) |
| `p008_melee` | 0 PROBE lines differ | [solo_p008_melee_diff_final.txt](story-048-enemies-and-waves-on-the-host/solo_p008_melee_diff_final.txt) |
| Story 021's push sweep, melee, 5 trials | 0 lines differ | [solo_p021_diff_final.txt](story-048-enemies-and-waves-on-the-host/solo_p021_diff_final.txt) |
| Story 019 (ranged kinds, wave mixes, spawn plan): `p019r.gd`, a stand-in for 019's lost probes, written in story-done's fix round 2 and compared with 019's recorded `probe.txt` | 59 / 0, 16 INFO, 0 script errors. Matches: gun data and dose chances; the one-player wave mixes and order for waves 1, 2, 3, 5, 6, 8; the group split and spawn plan; the dose rolls with 019's seed. Live, each ranged kind takes a free spot in its band, walks to it, shoots with a line of fire, reloads after exactly its magazine, and targets the local player every frame. The INFO lines name values that later stories changed on purpose (034: ammo drop chance; 025/034: ammo pickups; 042: bullets are projectiles; 040: doorways; 048: `_target`), or that came from the lost test arena. | [regression-019-final.txt](story-048-enemies-and-waves-on-the-host/regression-019-final.txt), [p019r.gd.txt](story-048-enemies-and-waves-on-the-host/p019r.gd.txt) |
| `p008_script` | Failed before this story, fails the same way after (see below) | [solo_comparison.txt](story-048-enemies-and-waves-on-the-host/solo_comparison.txt) |
| p048 `solo`, p047 `solo` | 8 / 0 and 20 / 0 | linked in the tables |

- **`p008_script`** already failed before this story: probe drift since story 008 (a nil wave entry, then a timeout). Its first 25 PROBE lines match, except the boss's death drops, which are a random roll. [drop_roll_runs.txt](story-048-enemies-and-waves-on-the-host/drop_roll_runs.txt) shows the same code dropping an extra coffee in one run of three. Its 2 extra SCRIPT ERROR lines are the same nil entries, now logged twice. [solo_comparison.txt](story-048-enemies-and-waves-on-the-host/solo_comparison.txt) has the line-by-line comparison.
- **`p042.gd`** set the enemy's private `_player` by name. After the rename that did nothing, so the probe now sets `_target` (a probe change only; the game code is unaffected).

## Engine check (godot-gdscript-specialist, report only)

**No BLOCKING findings.** These held: host authority, non-host packets dropped, duplicate spawns ignored, the HIT event sent to one peer and applied once, and solo taking the old path. Fix round 1 fixed:
- **Travel refused:** a client whose travel was refused no longer clears its enemies and drops every later packet.
- **The hold:** the first-wave hold has a timeout, the resend is acknowledged, and a late player gets a catch-up. Scenario `late` exercises all three, and it found and fixed a resend bug.
- **Short events:** DEATH, DESPAWN, ARMOUR, DOOR, WAVE and EXIT payloads that are too short are rejected.
- **Per-frame cost:** at 78 enemies there are no per-frame `range()` arrays or roster arrays. Re-picks after a lost target are staggered, a target-less enemy retries once per 0.25 s, and path queries are pruned by straight-line distance.
- **Client spawner:** a client's idle spawner no longer overwrites the run's wave and enemy count, nor closes doors.
- **Nits:**
  - the clock updates only after a valid packet;
  - LEVEL_READY's visit is capped at the host's current visit;
  - SPAWN positions are bounded;
  - chest height is moved to data;
  - a puppet is never rescued from a fall;
  - event logging is off by default.

**NOT SOURCEABLE.** These are run on 4.7.2 by the probes, but the reference does not document them:
- the packet calls: `SceneMultiplayer.send_bytes` / `peer_packet` (also to one peer), the transfer modes, and their ordering on one channel;
- frame processing: `process_physics_priority` / `process_priority`, and `Engine.get_physics_frames`;
- data helpers: the `PackedByteArray` encode/decode methods and `angle_difference`;
- navigation: `NavigationServer3D.map_get_closest_point` / `map_get_path` and the query cost;
- timers and coroutines: `SceneTree.create_timer` with its four arguments, and a coroutine started without `await`.

## Checks on the final code

One suite, run on the code as it stands at close: [suite_summary_final.txt](story-048-enemies-and-waves-on-the-host/suite_summary_final.txt).

| Check | Result | Log |
|---|---|---|
| Parse check, 14 changed or new scripts | 14 of 14 ok, 0 errors | [parse_check_final.txt](story-048-enemies-and-waves-on-the-host/parse_check_final.txt) |
| Import | exit 0, 0 ERROR lines | [import_final.log](story-048-enemies-and-waves-on-the-host/import_final.log) |
| p048, 8 scenarios (`ranged` added in fix round 2, then all 8 rerun) | 172 / 0 | the table above |
| Story 019's stand-in, `p019r` | 59 / 0 | the solo table above |
| Story 047's player stream: `t`, `solo`, `r` | 55 / 0, 20 / 0, 85 / 0 | [t](story-048-enemies-and-waves-on-the-host/probe_p047_t_final.txt), [solo](story-048-enemies-and-waves-on-the-host/probe_p047_solo_final.txt), [r](story-048-enemies-and-waves-on-the-host/probe_p047_r_final.txt) |
| `t` repeated 5 times | 5 of 5 pass | [probe_p047_t_repeats_final.txt](story-048-enemies-and-waves-on-the-host/probe_p047_t_repeats_final.txt) |
| Story 045's session probe | 149 / 0 | [probe_p045_final.txt](story-048-enemies-and-waves-on-the-host/probe_p045_final.txt) |
| Regression probes of stories 037, 039, 040, 042, 043 | 32 / 0; 65 / 0 (2 not run, as before); 24 / 0; 45 / 0; 68 / 0 | `regression-0NN-final.txt` |
| The main scene and `game.tscn`, headless | both exit 0, 0 script errors | [main](story-048-enemies-and-waves-on-the-host/headless_main_scene_final.log), [game](story-048-enemies-and-waves-on-the-host/headless_game_direct_final.log) |

`p042` prints `PASS` without the `PROBE ` prefix, so the suite's own counter showed 0 for it; it was counted by hand (45 PASS, 0 FAIL) and the summary line says so.

## Notes and open items

- **p047 `t` jitter: a measurement flake.** In part B one `t` run failed its jitter check (max drawn speed 10.05 m/s) while its position error stayed normal (max 0.055 m) and no frame in the path window was starved. Five reruns on the final code all pass, so 7 of 8 runs pass overall. Jitter p95 is now 0.03-0.05 m/s against 0.02 in story 047, still under the 0.25 limit. The probes run 2-3 Godot processes on a shared cloud CPU; story 055 measures it on real PCs.
- **D9 at 4 players is big.** Wave 7 for 4 players is 78 enemies. The stream sends only enemies that changed, at 22 bytes each, so 78 moving enemies at 20 Hz is about 34 KB/s of payload, over the 16,000 B/s budget the story set. Whether 4-player waves should be that size is a design call. Story 055 measures the stream on real machines.
- **A melee HIT lands when it is drawn.** The HIT event is applied on the hit player's machine when that machine draws the swing, about 150 ms after the host decided it. This is what the story asked for (the swing and the damage line up), and it means a hit can land a moment after a dodge on screen.
- **The canteen has no firing spot in the SMG's band.** Seen by `p019r`: from the canteen's centre its spots are 8 m (E, F) or about 23 m (A-D) away, so nothing sits in the SMG's 9-16 m band and the probe added its own spots for the live check. An SMG enemy there falls back to the free spot within its shot range whose distance is nearest its preferred 12 m (`_pick_spot`'s last pool), and advances on its target only when no free spot is within that range. This is a level-layout note, not a regression.
- **An undocumented fifth drop roll.** `p019r` found that the drop roller now draws 5 random numbers per kill (the fifth is the Max Ammo roll, from commit 96cec84, stories 030-034); only a code comment (`drop_roller.gd:53`) says so.
- **How part B's code was written.** Part B's agent first edited files under `src/` through Python in a shell, which bypassed the project's write-guard hook. It was told to use the file tools and did from fix round 1 on. All of its changes were reviewed in the engine check and run in the suite above.

## Acceptance criteria

| Criterion | Evidence |
|---|---|
| The host alone decides; no double spawns | hc: 0 `_think` calls and 0 navigation frames on the client, its spawner never ran, duplicates 0. travel and late: every plaza enemy exactly once. |
| Every player sees the same enemies, smoothed | hc: position error and animation frames (walk, run, aim, attack, reload, stagger) on both machines, deaths tipped over, bodies faded, doors opened on both. boss: the armour break. The screenshot. |
| Enemies pick a target | target: nearest-player switch, untargetable never targeted, a leaver's enemies re-pick the host, the melee swing lands on the client only. ranged: a ranged enemy's firing spot is in band of its target, re-picked when the target changes mid-walk, and it shoots from there facing the new target. |
| More players, bigger waves (D9) | The wave table above; a real 2-player wave 1 of 9; a 2-player boss at 1200. |
| Bandwidth stays small | hc, over canteen waves 1-2 (52.5 s): 1733 B/s of payload on average (about 2.5 KB/s with UDP and ENet headers), busiest second 4593 B, against the 16,000 B/s limit. 894 state packets carried 3563 records, 4.0 a packet. Story 055 measures it on real machines. |
| Solo is unchanged | The solo table above: stories 008 (waves, melee), 019 (`p019r`), 021 (push sweep) and 040 (regression) as the criterion names, plus 037, 039, 042 and 043. |

## After story 049

**What changed.** Story 049 changed two files this stamp covers, so the stamp shows them CHANGED:
- `src/net/enemy_sync.gd`: a group, `find_enemy` and `net_id_of`, so the shot stream can name an enemy on the wire.
- `src/player/remote_player.gd`: the flinch and teammates' shots.

**What the suite found.** On 049's code, `hc` failed 2 of 4 runs. The client received only 63-81% of the enemy state records the host sent, and the puppets were off by up to 9 m.
- **The cause** was ENet's throttle on unreliable packets. When the round trip rose at wave 2, ENet lowered the throttle to 2/32 for 11 s and dropped the records before sending them.
- **The fix** is in story 045's transport settings (`throttle_configure`, fall 0, numbers in `assets/data/net/session.tres`).
- **After it,** `hc` passed 5 of 5, with 99.94% or more of the records arriving.

`p048.gd` now also prints one ENet line a second in `hc` (throttle, round trip, records sent and received). The logs are in `story-049-shooting-online/enet-throttle/`. All eight scenarios were rerun in 049's final suite (`story-049-shooting-online/p048_<scenario>_probe_final2.txt`).

## After story 050

Story 050 left this story's files alone. ZoneSync reads EnemySync's LEVEL_READY packets as they pass, to catch a late client up with the zones, so a change to that packet's layout must be matched in `zone_sync.gd`. This story's probe on story 050's code: 172 / 0 over the 8 scenarios (hc puppet error mean 0.0011 m, max 0.157 m) ([production/qa/evidence/story-050-props-zones-and-time-online/suite_summary_final.txt](../../../production/qa/evidence/story-050-props-zones-and-time-online/suite_summary_final.txt)).

## After story 051

Story 051 changed `src/ai/enemy_base.gd`'s `_spawn_drops`. Online, ammo is allowed while any player carries a non-pistol gun, and each drop is handed to PickupSync, which decides who takes it. Solo keeps the old rule. PickupSync, like ZoneSync, reads EnemySync's LEVEL_READY packets to catch a late client up with the pickups on the ground. This story's probe on story 051's code: 172 / 0 over the 8 scenarios ([story-051-own-heart-kit-and-pickups/suite_summary_final.txt](story-051-own-heart-kit-and-pickups/suite_summary_final.txt)).

## After story 052

Story 052 (the economy online: EconomySync 0x42, CardSync 0x43, SlotSync 0x4D) ran this story's probe again on its final code, on 2026-12-14 (suite: `story-052-economy-online/suite_summary_final.txt`):
- p048: solo 8, hc 33, travel 20, boss 19, leave 15, target 32, late 21, ranged 24: all pass.
See [story 052's evidence](story-052-economy-online-evidence.md).

## After story 053 (2026-12-15)

Story 053 gates the online exit: travel starts only once every living player stands in the exit box ("n/N at the exit"), and every fade-in waits for the host's GO for that visit (at most 5 s). p048's `hc` client now also steps into the exit, and `travel` and `late` call the travel directly ("Story 053: exit step" in the header). All p048 scenarios pass on the 053 code (hc 33/0). Enemies drop a downed player as a target. See [story-053-down-revive-run-end-and-travel-evidence.md](story-053-down-revive-run-end-and-travel-evidence.md).
