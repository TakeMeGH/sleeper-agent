# Story 051: Each player's own heart, substances, abilities and pickups — evidence

> **Story**: `production/epics/multiplayer/story-051-own-heart-kit-and-pickups.md`
> **Type**: Integration
> **Captured**: 2026-12-13 with Godot 4.7.2 (official Linux build).
> - The probes ran headless with real ENet on localhost, one Godot process per player.
> - The screenshots are Movie Maker 1280x720 at 30 fps under xvfb with the Compatibility renderer. Both players were drawn in one session, each in its own window. In the cloud this is software GL, so the light is darker than the Forward+ look of a Windows build.
> **Built by**: `/build-all-stories 44-55` (dev-story, then story-done), typed by Abdul on 2026-12-13.
> - Part A (each heart and kit on its own machine: PlayerStateSync, a failure reported to the host): network-programmer.
> - Part B (pickups decided on the host: PickupSync, Max Ammo for every player): network-programmer, working in parallel on separate files.
> - Engine check: godot-gdscript-specialist (report only). Its fixes: the same two network-programmers.
> - The probes `p051` and `p051r` and the two screenshots: qa-tester.
> **Depends on**: stories 047 and 049 (both Complete).
> **Decisions**: D4 (a failing heart puts a player down) and D5 (pickups and Max Ammo), confirmed by Abdul on 2026-12-13 ("keep all").

## What a player sees

Two screens from one online session, captured at the same moment (wave 1, time 00:05 on both). Each heart is held at a fixed rate by the probe. The numbers for each frame are in [screenshots.txt](story-051-own-heart-kit-and-pickups/screenshots.txt).

| Shot | What it shows |
|---|---|
| [host-slow-heart.png](story-051-own-heart-kit-and-pickups/host-slow-heart.png) | The host's own screen. The heart panel reads **35 BPM** in cyan, with a cyan trace and **SLOW** under it. The client's body stands 5 m ahead, tagged "Player 2". The host's PlayerStateSync shows that teammate at 145.0 bpm, FAST, on this frame. |
| [client-fast-heart.png](story-051-own-heart-kit-and-pickups/client-fast-heart.png) | The client's own screen. The heart panel reads **145 BPM** in amber, with an amber trace and **FAST** under it. The host's body stands 5 m ahead, tagged "Player 1". The client's PlayerStateSync shows the host at 35.0 bpm, SLOW. |

The difference between the two shots is in the heart panel: the number, the trace colour and the zone label. The two cameras face opposite ways in the canteen, so the difference in scene tint is not claimed as the heart's.

## How it works

**Each heart and kit on its own machine (part A).** `PlayerStateSync` (`src/net/player_state_sync.gd`) is made by `PlayerRoster` only when the Session is online. Solo has none.
- Each machine runs its own player's heart, substances, Shift, dive, gun slots and Overdose with the solo code. Its inputs are local, and nothing is shared.
- **State to teammates.** Ten times a second each machine sends a 29-byte STATE to the host, which forwards it to the others:
  - the heart rate, zone, danger countdown and failure;
  - the Shift state and its time left;
  - the gun in hand, magazine, spare and the Overdose flag;
  - the substance counts.

  A zone or danger change also goes reliable at once. That is 290 B/s per player, set in `assets/data/net/player_state_sync.tres`. Packet magic 0x48.
- **Hits.** Story 049 already sent each hit only to the machine of the player it struck. Part A verified this and changed nothing.
- **A failing heart.** Online, `HeartRate` emits `failed` and does not end the run (`ends_run_on_failure` is false online). The failed player's heart stops, their input locks and the mouse is released. The client sends FAILED reliably, and the host records it and emits `player_heart_failed(peer, reason)` for story 053. If FAILED never goes out, the host takes the failure from the STATE instead (engine check item 2). A failure is counted once per peer. Solo emits `failed` and then `run_ended` as before.
- `zone_sync.gd` (story 050) now refuses a teammate's Shift only when the run has ended. Before, it refused when the host's own heart had ended, which online would have blocked everyone's Shift once the host failed.

**Pickups decided on the host (part B).** `PickupSync` (`src/net/pickup_sync.gd`), made beside it. Packet magic 0x55, all reliable.
- **On the host,** drops spawn from killed enemies as in solo. Ammo drops are allowed when any player carries a non-pistol gun. Each physics frame the host runs solo's pickup cylinder against its own player and every teammate's body. The nearest player inside takes the drop.
  - The host's own player collects as in solo.
  - For a teammate, the host holds the pickup and sends them a GIVE. Their own machine adds it within their own limits and answers TAKEN, FULL, STALE or ENDED.
  - The host then sends REMOVE to everyone, and the others hear the take in 3D at the pickup.
  - A failed player gets no offer.
- **Every client** draws a copy at the host's rest point, at the enemies' interpolation delay. The copy is removed on REMOVE (taken, expired or gone).
- **Max Ammo (D5)** fills each machine's own non-pistol guns, with the banner and sting on every screen. A player whose heart has failed gets no fill (engine check item 9).
- **No double grant (engine check item 1).** A repeated GIVE is answered TAKEN and adds nothing. A TAKEN that arrives after the 2 s offer timeout counts as the take.
- A late client gets the pickups on the ground, once per visit.

## Two copies over ENet: the probe

The probe is `.scratch/probes/p051.gd`, with the driver `p051_run.sh`. Copies: [p051.gd.txt](story-051-own-heart-kit-and-pickups/p051.gd.txt), [p051_run.sh.txt](story-051-own-heart-kit-and-pickups/p051_run.sh.txt). Its thresholds were written in its header before the first run, and none was loosened.

Final suite results (`suite-final/p051_<scenario>_probe.txt`):

| Scenario | Result | What it measured |
|---|---|---|
| state | 28 / 0 | Both hearts start at the resting rate in NORMAL, and the counts start at 7/9 and 3/5. The client goes FAST and the host goes SLOW, each independent of the other. Each one's zone, rate, gun in hand, ammo and coffee count reach the other within one send interval: lag 0.039-0.106 s, limit 0.150 s. The zone change goes reliable. Bandwidth is 290.0 B/s each way against a figure of 290. |
| hits | 25 / 0 | On the host, 3 enemy bullets and a melee swing struck the client's body. The client's heart dropped 6, 6, 6 and 15 bpm (damage × 1.0), beating at each hit. The host's heart did not move: its largest step down was 0.05 bpm, which is drift. In the other direction, the same four hits on the host lowered only the host's heart. |
| fail | 21 / 0 | The client passed out after 5.03 s in LOW (data 5.0 s). Its input locked and its heart stopped, with no run end, no pause and time scale 1.0. The host recorded it once and `player_heart_failed` fired once, including when the failure arrived only in STATE and the FAILED came later. The host's run went on: waves spawned, its own heart beat. A heart attack on the host was recorded for the host's peer, and the client saw it. |
| pickups | 37 / 0 | The copies sat 0.00000 m from the host's rest point. The client's take raised only its count, by one dose; the host's take raised only the host's. Each pickup was taken once and disappeared everywhere. A late TAKEN after the offer timeout was accepted as the take. A re-offer answered twice was taken once, with the count up by one dose. A full player was refused 5 times and the coffee stayed. A failed player standing 0.30 m from a coffee got no offer. Expiry removed the coffee on both machines. |
| maxammo | 20 / 0 | The client took a Max Ammo. Both machines filled their non-pistol spares to the max (5 → 180, 1 → 48), left the pistol alone, and showed the banner once each. Both hearts were beating, and 0 fills were skipped. |
| upgrade | 14 / 0 | Deep Pockets picked on the client raised the client's caps from 9/5 to 11/6. The host's caps (9/5) and card level (0) did not move. The host saw the client's coffee at 11. |
| late | 18 / 0 | The client loaded the plaza late. Two pickups dropped while it loaded reached it by catch-up, both at the host's spot (0.00000 m). The host's heart state was there. |
| solo | 7 / 0 | No PlayerStateSync and no PickupSync. The heart ends the run on failure. A coffee walked over is collected, and passing out ends the run (RunState reason `passed_out`), as before. |

In every run, every rejected or unknown packet counter was 0 on both machines: PlayerRoster, EnemySync, ShotSync, ZoneSync, PropSync, PlayerStateSync and PickupSync.

**Earlier runs, kept as history:**
- [p051-run1/](story-051-own-heart-kit-and-pickups/p051-run1/) has 145 pass and 3 fail, all 3 the probe's own faults:
  - Two state lags counted the host's own scheduling, because it started watching after the value had already arrived.
  - The host's heart had drifted into a failure before the hits phase, and a failed heart ignores hits by design.

  Run 1's probe is kept as `p051-run1/p051-run1-probe.gd.txt`.
- [p051-run2/](story-051-own-heart-kit-and-pickups/p051-run2/) has 170 pass and 0 fail, after the probe fixes and the engine-check fixes.

## Solo is unchanged

The solo probes that story 051 names (p002 heart, p003 substances, p006 Shift, p007 dive, p008 drops, p034 Max Ammo) were lost with earlier sessions. Only their logs remained. qa-tester wrote `p051r` from those logs ([p051r.gd.txt](story-051-own-heart-kit-and-pickups/p051r.gd.txt)): 69 checks covering the same ground, plus an upgrade card. The baseline was taken on a full copy of the project made before any 051 change: [baseline/](story-051-own-heart-kit-and-pickups/baseline/), with a [README](story-051-own-heart-kit-and-pickups/baseline/README.txt).

| Solo check | On the final code | Log |
|---|---|---|
| `p051r` (heart, zones, drift, danger countdown, passing out and heart attack, substances, Shift, dive, drops, Max Ammo, an upgrade card) | 69 / 0. The PROBE lines are identical to the baseline (0 differ). The baseline itself was run twice with identical lines. | `suite-final/regression-051r.txt`, [diff](story-051-own-heart-kit-and-pickups/suite-final/regression-051r-diff.txt) |
| Story 037's probe `p037` (slow-motion zones) | 32 / 0. One passing line differs: the voice played inside the zone at physics frame 794 instead of 793, with the same pitch, 0.580. The same check moved 800 → 803 in story 050's suite. | [diff](story-051-own-heart-kit-and-pickups/suite-final/regression-037-diff.txt) |
| Story 039's probe `p039` (blasted props tumble) | 65 / 0 with 2 not run (frame time needs a window). 0 lines differ from the baseline. | `suite-final/regression-039.txt` |
| p050 `solo` | 7 / 0. The check lines match the baseline. | `suite-final/p050_solo_probe.txt` |
| `p035r` (grenade launcher, blasts), `p042` (projectile bullets) | 84 / 0 with 0 lines differing from story 050's final suite. 45 / 0 where only the frame-time line differs (avg 2.279 → 2.375 ms, a pass both times). | `suite-final/regression-035*.txt`, `regression-042*.txt` |
| Stories 040 and 043 | 24 / 0; 68 / 0 | `suite-final/regression-04N.txt` |
| The drops test scene (`test_drops_canteen.tscn`, engine check item 3) | Places the same 4 pickups at the same spots as before 051. Checked in 3 runs each, plus the blink and close variants. | [drops-scene/](story-051-own-heart-kit-and-pickups/drops-scene/), `suite-final/headless_test_drops_canteen.log` |

## Engine check (godot-gdscript-specialist, report only)

[engine-check.md](story-051-own-heart-kit-and-pickups/engine-check.md). It found no compile-level problems, and 2 bugs, both now fixed:
- **A double grant after the 2 s pickup offer timeout:** fixed in part B, and probed in pickups steps 2b and 2c.
- **A heart failure lost to the host when its FAILED packet is not sent:** fixed in part A, and probed in the fail scenario.

The open solo check is settled above. Also fixed:
- a client's starting visit;
- pruning on a level change;
- no Max Ammo fill for a failed player;
- typed tables, a data default and doc comments.

Left:
- **A failed player's screen and audio effects are not cleared online:** story 053.
- **The clock wraps after about 59.6 h:** accepted.
- **Pickups are judged at the teammate's drawn position:** harmless, since the taker's machine decides.

## Checks on the final code

One suite, run on the code as it stands at close: [suite_summary_final.txt](story-051-own-heart-kit-and-pickups/suite_summary_final.txt), with logs in [suite-final/](story-051-own-heart-kit-and-pickups/suite-final/). The script is `/tmp/claude-0/s/030045536102/scratchpad/suite051.sh` (one ENet session at a time).

| Check | Result |
|---|---|
| Parse check: the 15 changed or new scripts and data scripts, plus the p047-p051 and p051r probes | 20 of 20 ok |
| Import | exit 0, 0 ERROR lines |
| p051, 8 scenarios | 170 / 0 |
| Story 050's probe, 5 scenarios | props 35, zones 42, time 32, late 17, solo 7: 133 / 0 |
| Story 049's probe, 8 scenarios | solo 6, shots 38, enemyfire 21, ff 19, cheat 23, lag 27, blast 46, feel 50: 230 / 0 |
| Story 048's probe, 8 scenarios | solo 8, hc 33, travel 20, boss 19, leave 15, target 32, late 21, ranged 24: 172 / 0 |
| Story 047's probe | t 57 / 0, solo 21 / 0, r 86 / 2. Both FAILs are the drop timing, below. |
| Story 045's session probe | 149 / 0 |
| Solo regressions | see the solo table above |
| The main scene, `game.tscn` and the drops test scene, headless | all exit 0, with 0 script errors |

**Story 047's `r` drop timing (pre-existing, not changed by 051).** The two FAILs say that a dropped player's body went after 8.00 s on the host and 8.02 s on the other client, against an 8.0 s limit. Two reruns on the same code gave 7.42 s (pass) and 8.00 s (fail). Every `r` run on record:

| Code | Drop time on the host |
|---|---|
| Story 047 | 5.60-6.23 s, once 8.02 s |
| Story 048 | 5.80 s |
| Story 049 | 7.45, 7.46, 8.00, 8.00, 8.00, 8.02 s |
| Story 050 | 7.72 s |
| Story 051 | 8.00, 7.42, 8.00 s |

The rise came with story 049, the run whose ENet throttle fix touched story 045's transport. 049 left drop detection at 5-10 s open (skipped: scope_changes). Story 051 does not touch the Session or the transport, so this item stays where 049 put it.

## Notes and open items

- **Until story 053, a failed player stays frozen.**
  - If every player fails online, all stay frozen and the run never ends.
  - Enemies still target a failed player (`is_targetable` is true until 053), and the hit arcs still show.
  - Effects that listen to `run_ended` keep their last state on a failed player's machine.

  Story 053 hooks `player_heart_failed` and `failed`.
- **Max Ammo and a full taker (part B's call, kept for Abdul).** A taker whose guns are all full answers FULL, so the case stays on the ground even if a teammate is empty. That is solo's rule, applied per taker. "Taken whenever it helps anyone" would need every teammate's full ammo on the host.
- **Late answers.** A TAKEN that arrives after the timeout counts as the take, and a repeated GIVE adds nothing. One window is left: a second player is offered the pickup and takes it before the first player's late TAKEN arrives. That needs more than 2 s of lag. Both players then get it, and it is logged as a late answer.
- **After a revive (story 053),** the host ignores a failure still carried in that player's STATEs until a clean STATE arrives (part A's own addition). One case is missed: a revived player who fails again before any clean STATE reaches the host, and whose FAILED is also lost.
- **Copies use `drops.tres`** for their look and dose amount, the same file the host uses.
- **Reloads and Overdose online** run on the player's own machine with the solo code. No state is shared except the gun in hand, the ammo and the Overdose flag, which the state scenario checks. They were not driven separately over ENet.
- **The story's implementation note asked for an `Area3D` on the host.** Part B used solo's pickup cylinder as a distance test instead, because a teammate has no physics body on the host that an Area3D could see. It is logged as a call.
- **How the code was written.** The agents' edits to `src/` went through on the briefs. Part A also changed `zone_sync.gd`, which is story 050's file and outside its brief (see How it works). That was kept and logged.

## Acceptance criteria

| Criterion | Evidence |
|---|---|
| Per player: heart, zone, countdown, failures, substances, Shift, dive, guns and Overdose run on each player's own machine and start as solo | state: both hearts start at resting in NORMAL with no countdown, and counts and caps start as the data's. The two hearts move independently (SLOW and FAST). fail: each player's own failure. Shift and dive per player: story 050's zones scenario (the placer's own effect, cooldown and dive hang; superspeed only its player's). Guns: the state scenario's gun and ammo. Screenshots 1 and 2. |
| Hits come from the host and lower only the hit player's heart | hits: 6, 6, 6 and 15 bpm on the struck player's heart only; the other heart's largest step was 0.05 bpm. Both directions. |
| Teammates see each other's state at a rate in data | state: rate, zone, counts, gun and ammo reach the other within 0.039-0.106 s, at 10 Hz from `player_state_sync.tres`, 290 B/s. Screenshots: each machine's PlayerStateSync shows the other's rate and zone. |
| A failing heart reports to the host (D4); solo ends the run as today | fail: recorded once and `player_heart_failed` fires, also when the failure arrives only through STATE. The host's own heart attack is recorded. solo and p051r: passing out ends the run. |
| Pickups (D5): first player to touch takes it, gone for everyone; Max Ammo fills every player's guns with the banner and sting everywhere | pickups: taken once, gone on both machines, the taker's count only. The late-answer and repeated-GIVE cases were also taken once. maxammo: both machines filled, with one banner each. The sting is Max Ammo's own pickup sound (`DropData.get_pickup_sound`), played next to the banner on each machine. |
| Upgrades are personal | upgrade: the client's Deep Pockets raised only the client's caps. |
| Solo is unchanged: the heart, substances, Shift, dive and drop probes pass | p051r 69 / 0, identical to the baseline. The drops test scene places the same pickups. p037, p039 and p050 solo match the baseline. |

**Stamp:** [stamp.txt](story-051-own-heart-kit-and-pickups/stamp.txt): the story's code and data and the two screenshots.

## After story 052

Story 052 (the economy online: EconomySync 0x42, CardSync 0x43, SlotSync 0x4D) ran this story's probe again on its final code, on 2026-12-14 (suite: `story-052-economy-online/suite_summary_final.txt`):
- p051: state 28, hits 25, fail 21, pickups 37, maxammo 20, upgrade 14, late 18, solo 7: all pass. p051r 69/0, identical to before 052.
See [story 052's evidence](story-052-economy-online-evidence.md).

## After story 053 (2026-12-15)

Under story 053 a failed heart online is a down (LifeSync), and the run ends when every player is down or out. p051's `fail` scenario was updated to that rule. Once both players are down it expects one shared RESULTS; measured 0.504-0.509 s after the host's heart attack. The waves check now reads the spawner's own running state. Re-runs: 23/0 twice. `late_host` calls the travel directly. PlayerStateSync now counts a client's failure only once that client has loaded the host's current level (`failures_not_loaded`), which fixes a slow client starting a restarted run DOWN. See [story-053-down-revive-run-end-and-travel-evidence.md](story-053-down-revive-run-end-and-travel-evidence.md).
