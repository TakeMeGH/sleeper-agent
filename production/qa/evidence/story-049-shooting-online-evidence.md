# Story 049: Shooting online, run by the host — evidence

> **Story**: `production/epics/multiplayer/story-049-shooting-online.md`
> **Type**: Integration
> **Captured**: 2026-12-13 with Godot 4.7.2 (official Linux build).
> - Probes ran headless with real ENet on localhost, with one Godot process per player.
> - The screenshots are Movie Maker 1280x720 at 30 fps under xvfb with the Compatibility renderer: a client with a window and a headless host. In the cloud that is software GL, so the light is darker than the Forward+ look of a Windows build.
> **Built by**: `/build-all-stories 44-55` (dev-story, then story-done), typed by Abdul on 2026-12-13.
> - Part A (shot requests, the host's bullets and hits, the shooter's feedback, enemy bullets on players, no friendly fire, the fire-rate check, the lag measure): network-programmer.
> - Part B1 (grenades and blasts run by the host, D12 for blasts, shake by each player's own distance, the boss-plate check, a larger lag sample): network-programmer.
> - Part B2 (the D7 local hitstop, teammates' shots heard in 3D, the three screenshots): gameplay-programmer.
> - Engine check: godot-gdscript-specialist. Its fixes (fix round 1): part A's network-programmer.
> - What the final suite found: qa-tester (story 047's probe updated for the shot stream), and network-programmer (the measurement and the ENet throttle fix in story 045's transport settings).
> **Depends on**: stories 042, 047 and 048 (all Complete).
> **Decisions**: D7 (local hitstop) and D12 (no friendly fire), confirmed by Abdul on 2026-12-13 ("keep all").

## What a player sees

All three are the client's own screen. The host is "Player 1".

| Shot | What it shows |
|---|---|
| [01-own-shot-hits-enemy.png](story-049-shooting-online/01-own-shot-hits-enemy.png) | The client's own pistol shot on a still enemy about 10 m ahead. The enemy is in its white hit flash with blood at its chest, the hit marker is on the crosshair and "+10" points pop above it. The flash, the marker and the points came from the host's RESULT for that shot. (Process frame 44, the frame after the RESULT arrived.) |
| [02-teammate-bullet-in-flight.png](story-049-shooting-online/02-teammate-bullet-in-flight.png) | The host firing its pistol, seen from the client: the muzzle flash at "Player 1"'s hands, and a thin streak left of the crosshair on its way to the enemy. Two of the host's bullets are live on the client here, drawn from the host's SHOT events. The enemy shows blood from the host's earlier hit. (Process frame 74.) |
| [03-grenade-blast.png](story-049-shooting-online/03-grenade-blast.png) | The host's grenade going off, seen from the client. The host aimed at the enemy's feet, but the grenade struck the pillar beside the host and went off there. The fireball and debris are beside "Player 1", and the blast's light turns the room orange. The client's camera shakes by its own distance. (Process frame 101, one frame after the host's BLAST arrived.) |

- Each shot has its frame map (`<shot>_frame_map.txt`) and both logs (`<shot>_client.log.txt`, `<shot>_host.log.txt`) beside it.
- Driver: [p049_shot.gd.txt](story-049-shooting-online/p049_shot.gd.txt) with [p049_shot.sh.txt](story-049-shooting-online/p049_shot.sh.txt). It took five takes to get these. In takes 1-4 a pushable prop (props are not online yet, story 050), then a closed spawn door and a decor door, stood between the client and the enemy.

## How it works

- **One stream for shots.** `src/net/shot_sync.gd` sends raw packets, as stories 047 and 048 do, all reliable on channel 0. Every number is in `assets/data/net/shot_sync.tres`. It exists only online; solo has none and takes today's path.
- **The client's own shot:**
  - **At once.** The shooter's muzzle flash, recoil, sound and bullet play at once. The bullet is a drawn copy: it flies and is seen but hits nothing.
  - **The request.** The client sends a REQUEST with the gun, the start and the directions (each pellet).
  - **The host fires it.** The host checks the request, then fires the client's own start and directions in its `Bullets`. Its SHOT goes to everyone.
  - **The handover.** When the SHOT comes back, the drawn copy is bound to the host's bullet and ends where the host's ends. They fly the same line, so there is no snap.
  - **The hit.** The host applies damage, armour, pierce and pushback, then sends the shooter a RESULT. On the shooter's machine that result becomes `Gun.shot_hit`. `gun_feel`, `points_earner`, `sfx_player` and `overdose_feel` hear it unchanged, a round trip after the shot.
  - **The same spot.** Everyone else gets an IMPACT, so the blood, sparks and bullet holes appear at the host's hit point on every screen.
- **The host's own shots** take the solo path. Each one also goes out as a SHOT, then IMPACT.
- **Enemy bullets.** They fly on the host only. On the host, each one is tested against every teammate's body, a capsule of 0.35 × 1.8 m.
  - **The player who is hit.** That player's machine gets a STRUCK. It applies the hit there: the heart-rate drop, the hit arc and the hit sound, on that screen only.
  - **Everyone else.** Teammates see the flinch: the player snapshot carries a hit counter (snapshot version 1 → 2).
- **Grenades and blasts:**
  - **At once.** A client's launch draws its own grenade at once. It flies the arc and trails smoke.
  - **The host's copy.** The host launches the real one from the same start and velocity, and the drawn copy is bound to it at the echo.
  - **The blast.** The host's BLAST ends every copy at the host's centre. Each machine plays the explosion, the fire and the scorch there.
  - **The shake.** Each machine shakes by its own player's distance from the blast.
  - **The shooter's hits.** The shooter gets a BLAST_RESULT, one `shot_hit` per target with one shot id, then `blast_landed` once.
  - **No hurt to others (D12).** A blast lowers only its own shooter's heart rate. That damage is worked out on the shooter's own machine.
- **No friendly fire (D12).** A player's bullets and blasts pass through teammates.
- **Teammates' shots are heard.** Each accepted SHOT and GRENADE plays the gun's own shot sound on the teammate's body: a 4-voice `AudioStreamPlayer3D` pool at head height on the SFX bus. The numbers are in `assets/data/net/player_body.tres`.
- **The local hitstop (D7).** Online, a kill never touches `Engine.time_scale`. The hitstop goes through `PlayerTime`'s live multiplier, so it pauses only what reads it, and only on the killer's machine: the camera kick, shake and FOV, the viewmodel, the gun's cooldown and reload, movement and dive, substance timers and footsteps. Enemies, bullets, teammates, the heart rate and the streams keep running. Solo still freezes through `Engine.time_scale`, as before.
- **The host's checks** (a light check for co-op with friends, as the story says):
  - **Fire rate.** Each gun has a token bucket: its rate × 1.25 with a burst of 3.
  - **The gun.** The gun must be one the player holds, and in hand.
  - **The start.** The start must be within 4 m of the player's eye.
  - **Clamps.** Client-sent damage and pierce multipliers are clamped (× 6, 4 targets).
  - **Bad numbers.** Non-finite numbers are refused.
  - **Recovery.** A refused shot is closed on the client with nothing drawn. A client whose loadout was lost sends it again.

## Two copies over ENet: the probe

- Script: [p049.gd.txt](story-049-shooting-online/p049.gd.txt). Driver: [p049_run.sh.txt](story-049-shooting-online/p049_run.sh.txt).
- Thresholds were fixed in the script's header before each part's first run.

| Scenario | Checks | What it shows | Log |
|---|---|---|---|
| `solo` | 6 / 0 fail | No peer: no ShotSync is made; three shots kill a still enemy and each lands once, through the holder, as today. | [p049_solo_probe_final2.txt](story-049-shooting-online/p049_solo_probe_final2.txt) |
| `shots` | 38 / 0 | The client shoots an enemy on a 10 m line. **Once, for the shooter:** 6 host hits gave 6 RESULTs, 6 `shot_hit` on the client and 0 on the host's player; each of the 5 damageable hits was applied once on the host; the kill arrived once. **Same spot:** the client's impact point and the host's hit point match within 0.000001 m, and the host drew the client's impacts at its hit points (0.000000 m). **No snap:** 5 handovers, lateral max 0.000001 m, echo after 16-33 ms. **Pierce:** one shot went through the first enemy into the second (25.0, then 17.5). **Armour:** on the boss, the client's bullets hit the plate first (7.5 of 25, no pierce, 3 hits), the plate broke once on both machines (5 plates → 0 on the client), and after the break the bullets pierced. The shot stream to the client: 1256 B/s while it fired. | [p049_shots_probe_final2.txt](story-049-shooting-online/p049_shots_probe_final2.txt) |
| `enemyfire` | 21 / 0 | A ranged enemy on the host fires 5 bullets at the client. All 5 hit the client's body on the host. The host's player was hit 0 times. On the client, each one lowered the heart rate by its damage (6.0, 5 times) and drew a hit arc, and the enemy's bullets were drawn as streaks there. On the host, the client's body flinched 5 times. | [p049_enemyfire_probe_final2.txt](story-049-shooting-online/p049_enemyfire_probe_final2.txt) |
| `ff` | 19 / 0 | Each player shoots through the other at an enemy behind. The client's 3 shots passed through the host's player (0 hits taken) and went on to the enemy (3 hits). The host's 3 shots passed through the client (0 hits taken). | [p049_ff_probe_final2.txt](story-049-shooting-online/p049_ff_probe_final2.txt) |
| `cheat` | 23 / 0 | A client that cheats. **Rate:** 34 requests in 0.5 s; 7 accepted (9.0 allowed), 23 refused. **Gun:** 2 of 2 shots from a gun it does not hold were refused. **NaN:** 2 of 2 requests with a NaN damage or pierce multiplier were refused, and the enemy's health stays finite. **Lost loadout:** the client's shots were accepted again after one refusal, because the client sent the loadout again. **Nothing slips through:** 9 broadcast = 9 accepted, so no refused shot was fired or drawn. All 30 of the client's pulls were answered. | [p049_cheat_probe_final2.txt](story-049-shooting-online/p049_cheat_probe_final2.txt) |
| `lag` | 27 / 0 | 100 ms is added to each machine's incoming shot and player packets, a 200 ms round trip (echo after 217-233 ms). The client fires 14 shots at a still enemy, which the host keeps alive and unpushed. All 14 hit where the client's own bullet stopped: mean 0.0000 m, max 0.0000 m (limit 0.05 / 0.15). 15 handovers, lateral max 0.000000 m. 422 B/s. | [p049_lag_probe_final2.txt](story-049-shooting-online/p049_lag_probe_final2.txt) |
| `blast` | 46 / 0 | Three launches. **(1) The client at an enemy.** Drawn at once. It went off where the client drew it (0.0000 m). Handover 0.000001 m after 32 ms. One blast and one explosion on each machine. Each enemy was hit once and the first died once, thrown. Both targets came back to the client as `shot_hit` with one shot id, then `blast_landed` once. The kill and its 120 points went to the client; the host's player got 0 `shot_hit`, 0 `blast_landed` and 0 payouts. The host's player stood in the blast and took no hit (D12). **(2) The client at its own feet.** Its heart rate dropped once by the damage (22.14), with the hit arc at the blast; the host took nothing. **(3) The host near the client.** The client stood in it and took no hit (D12). **Every blast:** the client played it at the host's centre (max 0.000001 m), with fire and scorch on both machines. Each machine shook by its own distance (9.57 m: 0.602; 2.73 m: 1.000; and so on), matching the formula. The grenades that crossed the floor trailed smoke. | [p049_blast_probe_final2.txt](story-049-shooting-online/p049_blast_probe_final2.txt) |
| `feel` (+ `feel-solo`) | 50 / 0 | **The client's kill.** The client's own view, gun and movement slow to the hitstop scale (PlayerTime multiplier 0.050000) for the data's 0.05 s of real time. Its strafe step drops from 0.0417 m to 0.00208 m a frame, exactly 0.05 ×. `Engine.time_scale` stays 1.0 on both machines (deviation 0.000000). The host gets no hitstop, and its enemies keep walking at full speed through the client's kill. **The host's kill:** the same on the host (0.1 s), and nothing on the client, whose puppets keep walking. **Shots heard:** each machine heard each of its teammate's shots once, a grenade launch included, with that gun's own sound in 3D, and none of its own. **Solo:** the kill still sets `Engine.time_scale` to 0.05 and puts it back to 1.0; the PlayerTime multiplier stays 1.0. | [p049_feel_probe_final2.txt](story-049-shooting-online/p049_feel_probe_final2.txt) |

Total: 230 checks, 0 failed, 0 script errors.

## Solo is unchanged

The baseline was taken on story 048's final code, before any 049 change. It is in [baseline/](story-049-shooting-online/baseline/), with a [README](story-049-shooting-online/baseline/README.txt).

| Solo check | On the final code | Log |
|---|---|---|
| Story 042's probe `p042` (projectile bullets) | 45 / 0. The same PASS/FAIL lines as the baseline but one: its frame-time measurement, `avg 2.305 ms, worst 7.300 ms` before and `avg 2.059 ms, worst 4.089 ms` now. That line passes both times. | [regression-042-final2.txt](story-049-shooting-online/regression-042-final2.txt), [diff](story-049-shooting-online/regression-042-diff-final2.txt) |
| Story 035's stand-in `p035r` (grenade launcher, blasts, self-damage) | 84 / 0, 18 INFO; 0 PASS/FAIL lines differ from the baseline | [regression-035-final2.txt](story-049-shooting-online/regression-035-final2.txt), [diff](story-049-shooting-online/regression-035-diff-final2.txt) |
| Story 039's probe `p039` (blasted props tumble) | 65 / 0 with 2 not run (frame time needs a window), the same check list as the baseline | [regression-039-final2.txt](story-049-shooting-online/regression-039-final2.txt) |
| p049 `solo` and `feel-solo` | 6 / 0; the solo hitstop still sets and restores `Engine.time_scale` (in `feel`'s 50) | the probe table above |
| p048 `solo`, p047 `solo` | 8 / 0; 21 / 0 (20 + the new "no ShotSync in solo" check) | [p048](story-049-shooting-online/p048_solo_probe_final2.txt), [p047](story-049-shooting-online/p047_solo_probe_final2.txt) |
| Stories 037, 040, 043 | 32 / 0; 24 / 0; 68 / 0 | `regression-0NN-final2.txt` |

- **p036 and p036b are not in the baseline.** They have failed at once since story 039, which removed the field they read (`PushablePropData.blast_shove_speed`). p039 replaced them. Their failed runs are kept in the baseline folder, and the README says why.
- **p035r** is qa-tester's stand-in for story 035's lost grenade-launcher probe ([p035r.gd.txt](story-049-shooting-online/baseline/p035r.gd.txt)). It was run twice on the baseline code with identical results.

## Engine check (godot-gdscript-specialist, report only)

**No BLOCKING findings.** It found 4 SHOULD FIX and 7 nits, all fixed in fix round 1 by part A's agent:
- **NaN in a request.** A REQUEST whose floats are not finite is refused as malformed. Before, a NaN damage multiplier could reach an enemy's health. `cheat` checks it.
- **A lost first loadout.** If the client's LOADOUT was lost, every shot was refused for the gun. The client now sends it again on a "gun" refusal and on the first packet from the host. `cheat` checks it.
- **A Dictionary per bullet step.** `bullets.gd` built one for every bullet on every step, solo too. Now only an enemy bullet with a teammate test builds one.
- **A hitstop check that could not fail.** The probe's movement check had no lower bound, and the strafe was into a wall. It now has an open floor and a lower bound, and it measures the real step (0.00208 m = 0.05 × the normal step).
- **Nits:**
  - named constants for the kind sets and "no hit";
  - an early bounding-sphere reject in the teammate test;
  - finite checks on IMPACT and RESULT;
  - nothing built per frame in `_process` or `_expire_grenades`;
  - a late own grenade leaves both tables;
  - the integer-division warning silenced where it is meant.

**NOT SOURCEABLE.** These run on 4.7.2 in the probes, but the reference does not document them:
- the packet calls `SceneMultiplayer.send_bytes` / `peer_packet` and the `PackedByteArray` encode/decode methods;
- `Geometry3D.get_closest_point_to_segment`;
- `Object.CONNECT_ONE_SHOT`;
- `Vector3.is_finite` and `@GlobalScope.is_finite`.

## Checks on the final code

One suite, run on the code as it stands at close: [suite_summary_final2.txt](story-049-shooting-online/suite_summary_final2.txt).

| Check | Result | Log |
|---|---|---|
| Parse check: 16 changed or new scripts, plus the p047 and p048 probes and the 2 session files of the throttle fix | 20 of 20 ok | [parse_check_final2.txt](story-049-shooting-online/parse_check_final2.txt) |
| Import | exit 0, 0 ERROR lines | [import_final2.log](story-049-shooting-online/import_final2.log) |
| p049, 8 scenarios | 230 / 0 | the probe table above |
| Story 048's probe, 8 scenarios | solo 8, hc 33, travel 20, boss 19, leave 15, target 32, late 21, ranged 24: 172 / 0. hc: the client got 3563 of 3564 enemy records; puppet error mean 0.0009 m, max 0.154 m | `p048_<scenario>_probe_final2.txt` |
| Story 047's probe (updated for ShotSync, below) | t 57 / 0, solo 21 / 0, r 88 / 0 (the drop took 7.45 s) | `p047_<scenario>_probe_final2.txt` |
| Story 045's session probe | 149 / 0 | [p045_final2.txt](story-049-shooting-online/p045_final2.txt) |
| Solo regressions | the solo table above | |
| The main scene and `game.tscn`, headless | both exit 0, 0 script errors | [main](story-049-shooting-online/headless_main_scene_final2.log), [game](story-049-shooting-online/headless_game_direct_final2.log) |

`p042` prints `PASS` without the `PROBE ` prefix, so the suite counts its lines with its own pattern.

**Earlier runs, kept as history:**
- [suite_summary_prefix1.txt](story-049-shooting-online/suite_summary_prefix1.txt): the code before fix round 1, stopped after p049 (8 of 8 passed) and 7 of 8 p048 scenarios (all passed).
- [suite_summary_final.txt](story-049-shooting-online/suite_summary_final.txt): the code before the two fixes below. p049 passed 8 of 8 there, as did every solo regression; p047 and p048 `hc` failed, as the next section explains.

## What the final suite found, and the fixes

**1. Story 047's probe counted the shot stream as a teammate.** On the first final run, p047 scored `t` 49 / 6 and `r` 71 / 14. Every failure came from two of p047's assumptions, both broken on purpose by this story:
- the roster (`Players`) holds only teammates; it now also holds `ShotSync`;
- a teammate's body has no sound but footsteps; it now has 4 `Shot3D` voices for teammates' shots.

The game's own list, `get_remote_players()`, already skips `ShotSync`. qa-tester changed the probe to count that list and to allow the shot voices, up to the number in the body's data. It also added a check that the roster holds exactly one `ShotSync` online and none in solo. No limit or timing changed. The updated probe is [p047.gd.txt](story-049-shooting-online/p047.gd.txt); story 047's evidence has an "After story 049" note.

**2. ENet's throttle dropped a quarter of the enemy stream.** Story 048's `hc` failed in 2 of 4 runs, with puppet errors up to 9 m. In those runs the client received only 63-81% of the enemy state records the host sent; in the passing runs, 99-100%. network-programmer measured it:

| Measured | In the failing run (m2) |
|---|---|
| Round trip at wave 2 | 17 ms (variance 3) → 24 ms (variance 7) |
| The host's ENet throttle (of 32) | 32 → 18 → 16 → 6 → 2, back to 32 after 11 s |
| Records sent / received in those 11 s | 1612 / about 672 |
| Share of the run's lost records | about 940 of 1019 |
| Reliable shot-stream packets in that window | 0 |

- **What happened.** ENet reads a rising round trip as congestion and drops unreliable packets before sending them. Its own loss figure stayed at 0.0016 or below.
- **The fix,** in story 045's transport settings: `configure_remote_peer` now calls `ENetPacketPeer.throttle_configure`. The interval (5000 ms) and rise (2) stay at ENet's defaults; the fall is 0, so ENet never drops one of our unreliable packets on purpose. The three numbers are in `assets/data/net/session.tres`.
- **After it,** `hc` passed 5 of 5 with at least 99.94% of records arriving, and the throttle stayed 32/32.
- **The cost.** On a really congested link ENet no longer cuts our unreliable traffic. At about 2.6 KB/s a player that costs nothing; story 055 measures real machines.
- **Docs.** `throttle_configure` is not in the engine reference (NOT SOURCEABLE); it parses and runs on 4.7.2.

Every log is in [enet-throttle/](story-049-shooting-online/enet-throttle/): the failing runs, the measurement runs m1 and m2, and the runs after the fix (f1-f5, p047, p045). The rest of the suite was then run again in full as `final2`.

**3. Drop detection takes 5-10 s, not 5 s (not fixed).** In story 047's `r`, a crashed player is now removed after 7.45-8.9 s, against 5.6-7.3 s in story 047. So the probe's 8.0 s limit passed in 1 of 4 runs: 86 / 2 three times, 88 / 0 in `final2`.
- **Why.** ENet checks its 5 s timeout only when a resend is due, and the gaps between resends double. qa-tester logged the round trips; a model of the resend times predicts the measured drops (8.9 s predicted where 8.0 s+ was measured, 7.1 s where 7.45 s was).
- **What fixes it.** A drop timer of the game's own in `Session` would give a firm 5 s. That changes story 045's design, so it was skipped (always-ask) and is listed for Abdul.
- **The limit stays.** It was not loosened.

## Notes and open items

- **Bodies thrown by a blast fly on the host only.** On a client, a blast kill falls where it died. Throwing it there too needs a new event and a flight path for puppets in `enemy_base.gd`, which is more than the story asks. It was skipped as a scope change (always-ask) and is listed for Abdul.
- **Props are not online yet.** A blast or bullet moves pushable props on the shooter's machine only. Story 050 (props, zones and time) covers them.
- **A decor door with no collider.** In the canteen, `Decor/canteen_door_enemy_b_7/door_b` is drawn as a closed door, but it has no collider. Bullets, and the probe's line search, pass through it. This is a level issue, not 049's.
- **The shooter's own streak of a piercing shot ends at the first enemy.** The host's bullet does pierce. The shooter gets the second hit's feedback from the host's RESULT, and the others see it drawn from its IMPACT.
- **The kill push shows on the shooter's screen only.** A bullet kill's corpse push is drawn on the shooter's machine. Others see the corpse fall where the host's DEATH puts it.
- **STRUCK and HIT land at different times.** An enemy bullet's STRUCK is applied when it arrives, while story 048's melee HIT is applied when the swing is drawn, about 150 ms later. Both happen once.
- **The lag check delays the shot and player streams only.** The enemy stream is not delayed, but the target is still, so its puppet stands where the host's enemy does. Lag compensation for moving enemies is out of scope (story 055 measures first).
- **The drop timing** (above): 5-10 s, set by the round trip. A firm 5 s needs a drop timer in `Session`, listed for Abdul.
- **How the code was written.** The agents' edits to `src/` triggered the write-guard hook's warning, as in story 048, and went through on the brief. Part A's agent used one `sed -i` on the probe `p049.gd`.

## Acceptance criteria

| Criterion | Evidence |
|---|---|
| The host runs every bullet, grenade and blast; the shooter sees their own at once; the host wins without a snap | shots, lag: every hit came from the host, the drawn bullet handed over with lateral 0.000000 m. blast: the drawn grenade handed over 0.000001 m, and went off where it was drawn (0.0000 m). Screenshot 01. |
| Hits count once, for the shooter; blood, sparks and holes at the same spot | shots: one RESULT and one `shot_hit` per host hit, none on the host's player, each hit applied once, armour and pierce on the host. Impacts drawn at the host's point (≤ 0.000001 m). blast: the kill and its points to the client only. feel: the local hitstop on the killer's machine. Screenshot 01 ("+10"). |
| Enemy bullets hit the player in their path; the hit player's own screen; teammates see the flinch | enemyfire: 5 of 5 hit the client on the host; heart-rate drop and hit arc on the client only; 5 flinches on the host. |
| Grenades and blasts: everyone sees them; shake by own distance; D12 | blast: arc, trail, fire and scorch on both machines, one explosion per blast at the host's centre, shake by each machine's own distance, the shooter's own blast lowers only its own heart rate, and the other player inside it takes nothing. Screenshot 03. |
| No friendly fire (D12) | ff: 0 hits taken either way, and the bullets went on to the enemy behind. |
| Teammates' shots are heard in 3D | feel: each teammate shot heard once, with its gun's own sound, in 3D on the SFX bus at the teammate; none of its own. Screenshot 02 shows the teammate's flash and streak. |
| A light fire-rate check | cheat: rate, gun not held and NaN refused; nothing refused was fired; a lost loadout recovers. |
| Shooting feels immediate at 100 ms of added lag | lag: 14 of 14 hits at the crosshair (mean and max 0.0000 m), at a 200 ms round trip. |
| Solo is unchanged; story 042's and 035's probes pass | The solo table above: p042 and p035r match the baseline line by line. Also p049 `solo` and `feel-solo`, p048 `solo`, p047 `solo`, and p037, p039, p040, p043. |

**Stamp:** [stamp.txt](story-049-shooting-online/stamp.txt): 22 files, the story's code and data, the three session files of the throttle fix, and the three screenshots, all UNCHANGED at stamping.

## After story 050

Story 050 changed three of this story's files by one mask line each: `gun.gd` (`bullet_mask()`), `blast.gd` and `grenade.gd` now leave out physics layer 11, the host-only teammate bodies that only props collide with. `player_roster.gd` also creates PropSync and ZoneSync next to ShotSync. Story 050's final suite ran this story's probe on that code: 230 / 0 over the 8 scenarios, the same as the close ([production/qa/evidence/story-050-props-zones-and-time-online/suite_summary_final.txt](../../../production/qa/evidence/story-050-props-zones-and-time-online/suite_summary_final.txt)).

## After story 051

Story 051 left this story's files alone. Its hits check confirms that each enemy hit lowers only the struck player's heart, on that player's machine (story 051's hits scenario). This story's probe on story 051's code: 230 / 0 over the 8 scenarios ([story-051-own-heart-kit-and-pickups/suite_summary_final.txt](story-051-own-heart-kit-and-pickups/suite_summary_final.txt)).

## After story 052

Story 052 (the economy online: EconomySync 0x42, CardSync 0x43, SlotSync 0x4D) ran this story's probe again on its final code, on 2026-12-14 (suite: `story-052-economy-online/suite_summary_final.txt`):
- p049: solo 6, shots 38, enemyfire 21, ff 19, cheat 23, lag 27, blast 46, feel 50: all pass.
See [story 052's evidence](story-052-economy-online-evidence.md).
