# Story 050: Props, slow-motion zones and time online — evidence

> **Story**: `production/epics/multiplayer/story-050-props-zones-and-time-online.md`
> **Type**: Integration
> **Captured**: 2026-12-13 with Godot 4.7.2 (official Linux build).
> - Probes ran headless with real ENet on localhost, with one Godot process per player.
> - The screenshots are Movie Maker 1280x720 at 30 fps under xvfb with the Compatibility renderer: a client with a window and a headless host. In the cloud that is software GL, so the light is darker than the Forward+ look of a Windows build.
> **Built by**: `/build-all-stories 44-55` (dev-story, then story-done), typed by Abdul on 2026-12-13.
> - Part A (props over the network: PropSync, client copies, a teammate collider on the host, the balcony check): network-programmer.
> - Part B (zones through the host: ZoneSync; D6 for every player; D7 for every write through WorldTimeScale; voices): network-programmer, in parallel with part A on separate files.
> - Engine check: godot-gdscript-specialist (report only). Its fixes: the two network-programmers.
> - The probe `p050` and the two screenshots: qa-tester.
> **Depends on**: stories 048 and 049 (both Complete).
> **Decisions**: D6 (zones never slow a player) and D7 (local hitstop), confirmed by Abdul on 2026-12-13 ("keep all").

## What a player sees

Both are the client's own screen. The host is "Player 1". The numbers for each frame are in [screenshots.txt](story-050-props-zones-and-time-online/screenshots.txt).

| Shot | What it shows |
|---|---|
| [client-table-mid-tumble.png](story-050-props-zones-and-time-online/client-table-mid-tumble.png) | A canteen table thrown by the host's blast, drawn on the client in mid-air, tipped 72.2°, its blue top toward the camera and its legs back, 1.7 m above where it rested and 4.5 m from the client's camera. The host's own table at the same host clock was tipped 72.1° at the same height. |
| [client-teammate-zone-enemy-slowed.png](story-050-props-zones-and-time-online/client-teammate-zone-enemy-slowed.png) | The host's slow-motion zone seen from the client, 1.5 m outside its edge: the glowing blue edge arcs down both sides and the room inside is tinted. A melee enemy walks mid-stride in the open 7 m ahead, 2.7 m inside the zone, at time scale 0.300 on the client and on the host. "Player 1", who placed the zone, stands to its left. |

## How it works

**Props (part A).** `PropSync` (`src/net/prop_sync.gd`) is made by `PlayerRoster` only when the Session is online, next to ShotSync. Solo has none.
- **The host** runs every table, railing and bin as in solo. It sends a 37-byte record (position, rotation, the Pose child's tilt, flags) for each prop that moved, 30 times a second, unreliable-ordered. When a prop comes to rest it sends the final pose reliably once. At rest it sends nothing.
- **A client** turns every prop into a copy when its level loads. A copy never simulates: no physics process, no Jolt body, no ledge check, no time-zone body. It is drawn 0.15 s behind the host's clock, like the enemies, and its collider follows the drawn pose (upright, tumbling, or lying on any side), so the client's own player and grenades collide with what they see.
- **Riders** (bottles and bowls): the host sends an event and each client drops its own copy's riders.
- **A teammate's body on the host** gets a capsule on its own physics layer, 11 "teammate_body", that only props collide with. A prop pushed by an enemy now stops at a teammate as it stops at the host's player. Enemies, bullets, blasts and grenades do not see it.
- **The balcony's invisible walls** (layer 9) stop every player: each machine's own Player has the same collision mask as in solo. Props do not collide with them, so a railing still falls off the balcony on the host, and the copies follow.
- **A late client** gets every prop that is off its start pose, and any dropped riders, reliably and drawn at once.
- Packet magic 0x4F. Prop ids come from the sorted prop paths under the level root, and the host checks the count and a hash of the paths.

**Zones (part B).** `ZoneSync` (`src/net/zone_sync.gd`), made beside it.
- **The host's own Shift** places its zone as in solo and sends ADD to every client.
- **A client's Shift** sends a REQUEST with its own centre and duration (the cooldown and duration are the placer's). The host checks it: the placer exists, the centre is within 4 m of the placer, requests are at least 1 s apart, the run has not ended, one zone per player, at most 30 s. It then places the zone with that player's body as owner and sends ADD. Anything else gets REFUSED.
- **Every client mirrors** the host's zones in its own `TimeZones`, which online is a mirror and places nothing itself. So the edge, the tint and the place sound show on every screen, and every world system there (drawn bullets, grenades, enemy puppets) is slowed by the same zones. The placer's own ShiftAbility binds to its mirrored zone: the effect timer, the cooldown, the dive hang and the slow-motion look work as in solo.
- **D6:** online, a zone never slows or re-pitches any player: `time_scale_at` gives 1.0 and voices under any player are left alone. Enemies, bullets, grenades and props are slowed.
- **D7:** every write of `Engine.time_scale` goes through `WorldTimeScale` (`src/time/world_time_scale.gd`), which online refuses anything but 1.0. The kill hitstop online is story 049's local one (the killer's view and gun only). Solo writes as before.
- **Superspeed** changes only its player's move and dive speed. Teammates see it through the player snapshots.
- **Voices:** each machine pitches the voices inside a zone from the zones it holds.
- A late client gets the zones that are up, once per visit.

## Two copies over ENet: the probe

The probe is `.scratch/probes/p050.gd` with the driver `p050_run.sh` (copies: [p050.gd.txt](story-050-props-zones-and-time-online/p050.gd.txt), [p050_run.sh.txt](story-050-props-zones-and-time-online/p050_run.sh.txt)). Its thresholds were written in its header before the first run, and none was loosened.

Final suite results (`suite-final/p050_<scenario>_probe.txt`):

| Scenario | Result | What it measured |
|---|---|---|
| props | 35 / 0 | Moving props (888 rows: tumbling, pushed, the railing's fall): drawn position mean 0.0008 m, max 0.084 m; rotation mean 0.04°, max 7.9°; the copy's collider at its drawn pose, mean 0.0007 m, max 0.046 m (limits 0.05 / 0.25 m, 3 / 20°). At rest (6102 rows): max 0.0002 m, 0.000°. Nothing sent over a 3.5 s rest window. The railing fell 8.4 m on both machines. The client's player is stopped by a resting copy and by the balcony wall. A host table pushed at the client's teammate body stops 0.35 m from it. Riders dropped once on each machine. |
| zones | 42 / 0 | The client's Shift: a request, the host's answer in under 0.02 s, the mirror's centre within 0.0000004 m, owners right on both machines, the 7 s effect then the 8 s cooldown, the zone ending on both. The host's zone shows on the client. A slowed enemy's puppet follows the host's (mean 0.0001 m, max 0.011 m). Bullets and grenades are slowed to 0.300 on both machines. A teammate walking in someone else's zone moves at full speed (x0.99 to x1.003 of the same walk with no zone, both ways, on both machines), and `time_scale_at` for them is 1.0. No player voice is re-pitched; an enemy's is, on both machines. Cheating requests are refused (ORIGIN, RATE). |
| time | 32 / 0 | `Engine.time_scale` exactly 1.0 on every physics frame on both machines (713 and 714 frames) through a kill on each machine; `WorldTimeScale` writes 0, online_writes 0. The killer's own view holds at 0.05 for the hitstop while an enemy keeps walking on that machine, and the other machine gets no hitstop. Superspeed: the client runs x1.80 on its own screen and on the host; the enemy's step and the bullet's speed do not change. |
| late | 17 / 0 | A client loading 8 s late: the table knocked over before it arrived is drawn lying at the host's pose on its first row (0.00001 m, 0.000°); the host's zone arrives by catch-up. |
| solo | 7 / 0 | No PropSync or ZoneSync; TimeZones in its solo mode; a thrown table tumbles and rests; the Shift's zone is the player's; the hitstop writes `Engine.time_scale` (0.05, then back to 1.0) as before. |

In every run, every rejected or unknown packet counter (PlayerRoster, EnemySync, ShotSync, ZoneSync, PropSync) was 0 on both machines, and so were PropSync's path-hash mismatches.

**Earlier runs, kept as history:** [run1/](story-050-props-zones-and-time-online/run1/) (the first code; props, solo and the zone flow passed, the other FAILs were the probe's) and [run2/](story-050-props-zones-and-time-online/run2/) (after the engine-check fixes, while the probe's own faults were fixed: every FAIL there was the probe's, listed in [run2/report.md](story-050-props-zones-and-time-online/run2/report.md)).

## Solo is unchanged

The baseline was taken on story 049's final code, before any 050 change: [baseline/](story-050-props-zones-and-time-online/baseline/), with a [README](story-050-props-zones-and-time-online/baseline/README.txt).

| Solo check | On the final code | Log |
|---|---|---|
| Story 037's probe `p037` (slow-motion zones) | 32 / 0. One line differs from the baseline, a passing check: the voice it plays inside the zone played at physics frame 803 instead of 800, with the same pitch (0.580 = the zone pitch). | `suite-final/regression-037.txt`, [diff](story-050-props-zones-and-time-online/suite-final/regression-037-diff.txt) |
| Story 039's probe `p039` (blasted props tumble) | 65 / 0 with 2 not run (frame time needs a window); 0 lines differ from the baseline | `suite-final/regression-039.txt` |
| Story 036's probe | Does not run since story 039 removed the field it reads; p039 replaced it (baseline README) | `baseline/regression-036-before.txt` |
| `p035r` (grenade launcher, blasts), `p042` (projectile bullets) | 84 / 0, 0 lines differ from story 049's final suite; 45 / 0, only the frame-time line differs (avg 2.06 → 2.28 ms, a pass both times) | `suite-final/regression-035*.txt`, `regression-042*.txt` |
| Stories 040 and 043 | 24 / 0; 68 / 0 | `suite-final/regression-04N.txt` |
| p050 `solo`, p049 `solo`, p048 `solo`, p047 `solo` | 7 / 0; 6 / 0; 8 / 0; 21 / 0 | the tables here and below |

## Engine check (godot-gdscript-specialist, report only)

[engine-check.md](story-050-props-zones-and-time-online/engine-check.md). It found no certain blocker. The APIs used are the stable 4.x forms, and none is in the 4.5-4.7 breaking or deprecated lists. Fixed after it:
- **Part A:** a freed prop checked before it is read; the level and roster signals disconnected when the session ends, and nothing done on a level load after it; a teammate body moved before its layer turns on, and built from the standing capsule, never a dive shape; the integer-division warning silenced; a late client's riders dropped at once; the visit masked to 16 bits; the rest gap moved to data; a warning for a scaled prop (none is); typed casts.
- **Part B:** the zone catch-up once per visit per player, not on every LEVEL_READY resend; a zone whose kind is not in the data is an error on the host instead of a packet every client rejects; doc comments.

Not changed: the canteen and plaza navigation bake masks include the new layer 11. That is safe today, because the teammate bodies are not under the navigation region, and it is an editor change, not a hand edit of the scene files. Also, a player cannot push a prop by walking into it. Solo is the same.

Before the engine check, PropSync used the same packet magic as the player snapshot (0x50). Nothing was misread, but each side counted the other's packets as rejected. It moved to 0x4F.

## Checks on the final code

One suite, run on the code as it stands at close: [suite_summary_final.txt](story-050-props-zones-and-time-online/suite_summary_final.txt), logs in [suite-final/](story-050-props-zones-and-time-online/suite-final/).

| Check | Result |
|---|---|
| Parse check: the 18 changed or new scripts, plus the p047-p050 probes | 22 of 22 ok |
| Import | exit 0, 0 ERROR lines |
| p050, 5 scenarios | 133 / 0 |
| Story 049's probe, 8 scenarios | solo 6, shots 38, enemyfire 21, ff 19, cheat 23, lag 27, blast 46, feel 50: 230 / 0 |
| Story 048's probe, 8 scenarios | solo 8, hc 33, travel 20, boss 19, leave 15, target 32, late 21, ranged 24: 172 / 0 (hc puppet error mean 0.0011 m, max 0.157 m) |
| Story 047's probe | t 57 / 0, solo 21 / 0, r 88 / 0 (the drop took 7.73 s) |
| Story 045's session probe | 149 / 0 |
| Solo regressions | the solo table above |
| The main scene and `game.tscn`, headless | both exit 0, 0 script errors |

## Notes and open items

- **The zone cooldown is trusted to the client.** The story gives the cooldown and duration to the placer, so the host takes the client's duration. It bounds a cheating client: centre within 4 m of the placer, at most 30 s, at least 1 s between requests, one zone per player. Listed for Abdul.
- **The placer sees their zone one round trip after pressing Shift** (under 0.02 s on localhost). The effect timer starts at the press. The client does not place a zone of its own first, because only the host decides.
- **A refused or unanswered request (2 s)** ends the slow motion at once with no cooldown. The HUD still shows its start and end.
- **The zone catch-up for a late client** rides on EnemySync's LEVEL_READY packet. If that packet changes, ZoneSync must follow.
- **Prop copies run on PropSync's own clock estimate,** with the same 0.15 s delay as the enemies, not locked to EnemySync's. An enemy pushing a table can be drawn a few milliseconds apart from it.
- **Fallen riders on the host** pass through a teammate's body (in solo the player can kick them). Cosmetic.
- **Navigation bake masks** in the canteen and plaza include layer 11: safe now, an editor change for later.
- **How the code was written.** The agents' edits to `src/` went through on the briefs. Part A also changed three mask lines outside its brief (`gun.gd`, `blast.gd`, `grenade.gd`), so the host's shots never hit the new teammate capsules. Part B made a new `WorldTimeScale` for every time-scale write.

## Acceptance criteria

| Criterion | Evidence |
|---|---|
| Props match on every screen: the host simulates them; clients smoothed, tumbling, any side, a railing off the balcony; at rest nothing sent; the same collisions everywhere; the balcony wall stops every player | props: drawn and collider errors above; the railing's 8.4 m fall on both machines; nothing sent at rest; the client stopped by a copy and by the balcony wall; the host's table stopped by the client's teammate body. Screenshot 1. |
| Zones go through the host; every player sees the edge and tint and hears the place sound; cooldown and duration are the placer's | zones: request, host placement, mirror within 0.0000004 m, owners, the placer's 7 s effect and 8 s cooldown; cheating requests refused. The mirror spawns the same zone look (edge, tint, place pulse and sound) on every screen. Screenshot 2. |
| What a zone slows (D6): enemies, every bullet, grenades and props, never a player | zones: enemy puppet error max 0.011 m at scale 0.300; bullets and grenades 0.300 on both; props run on the host's zone time and the copies follow; a teammate inside someone's zone at x0.99-x1.003 of their speed with no zone, `time_scale_at` 1.0. |
| Superspeed is the player's own | time: x1.80 on its own screen and on the host; the enemy's step and the bullet's speed unchanged. |
| No shared freeze (D7) | time: `Engine.time_scale` exactly 1.0 on every frame on both machines, WorldTimeScale online_writes 0; the killer's view held at 0.05 while the world went on. Solo: p050 `solo` and p049 `feel-solo` still freeze the world. |
| Sounds in zones from the zones each machine was sent | zones: an enemy's voice re-pitched on both machines from their own zones; no player voice re-pitched. |
| Solo is unchanged; the probes of stories 036, 037 and 039 pass | p037 32 / 0 and p039 65 / 0 match the baseline (one passing line in p037 shifted by 3 physics frames); p036 is stale since story 039 and p039 replaces it. |

**Stamp:** [stamp.txt](story-050-props-zones-and-time-online/stamp.txt): 21 files, the story's code and data and the two screenshots.

## After story 051

Story 051 changed `src/net/zone_sync.gd`: the host now refuses a teammate's Shift only when the run has ended. Before, it refused when the host's own heart had ended. Online, a failed heart no longer ends the run (story 051, D4), so the old check would have blocked everyone's Shift once the host failed. This story's probe on story 051's code: props 35, zones 42, time 32, late 17, solo 7, 133 / 0 ([story-051-own-heart-kit-and-pickups/suite_summary_final.txt](story-051-own-heart-kit-and-pickups/suite_summary_final.txt)).

## After story 052

Story 052 (the economy online: EconomySync 0x42, CardSync 0x43, SlotSync 0x4D) ran this story's probe again on its final code, on 2026-12-14 (suite: `story-052-economy-online/suite_summary_final.txt`):
- p050: props 35, zones 42, time 32, late 17, solo 7: all pass; solo identical to 051's final.
See [story 052's evidence](story-052-economy-online-evidence.md).

## After story 053 (2026-12-15)

Story 053 gates the online exit on every living player. p050's `props` and `late` and p050_shot's `shot` host steps now call the travel directly ("Story 053: exit step"). All p050 scenarios pass on the 053 code. See [story-053-down-revive-run-end-and-travel-evidence.md](story-053-down-revive-run-end-and-travel-evidence.md).
