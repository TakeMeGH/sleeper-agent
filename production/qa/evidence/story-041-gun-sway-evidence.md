# Story 041: Gun sway: the gun lags behind a turn, tilts into a strafe and bobs while walking — evidence

> **Story**: `production/epics/last-dose/story-041-gun-sway.md`
> **Type**: Visual/Feel
> **Captured**: 2026-12-13 with Godot 4.7.2 (official Linux build), Movie Maker at 1280x720 and 30 fps under xvfb, Compatibility renderer. This is software GL in the cloud container, so the light differs from a Windows Forward+ build. All shots are in the canteen at (0.2, 0.05, 9.5), facing north, with the tutorial off.
> **Built by**: /dev-story on 2026-12-13, at Abdul's request ("keep all, then build the gun sway story").
> **Status**: built and checked; **the feel waits on Abdul's sign-off after playing** (below).

## What changed for the player

- **Turning** makes the gun and both hands trail the turn, then spring back.
  - A left turn swings the gun right, and looking up dips the muzzle.
  - The lag grows with turn speed, up to 5° (× the gun's weight), and settles in about 0.6 s with a barely visible overshoot.
- **Strafing** rolls the gun about 3° into the strafe, and a turn adds up to 2° of roll. Walking forward or back does not roll it.
- **Walking** on the ground bobs the gun in a small figure of eight, about ±8 mm up and ±12 mm to the side at 5 m/s.
  - The rate follows ground speed, so superspeed bobs faster.
  - It eases in over 0.3 s and out over 0.2 s.
  - There is no bob in the air or at any stage of the dive.
- **Heavier guns sway more and settle slower.** The LMG has weight 1.6 and the grenade launcher 1.5; every other gun is 1.0.
- **The view does not move.** The camera, the crosshair, where shots go and the aim tremor are untouched.
  - Firing and diving do not sway the gun, because sway reads only the look (body heading and head pitch), never the camera's kick or the dive's film tilt.
  - The coffee or cigarette hand sways with the gun.
  - Sway fades out on death and holds still while the cards pause the game.

## Screenshots

| Shot | File | Scene |
|---|---|---|
| At rest: no sway (frame 45) | [01-rest.png](story-041-gun-sway/01-rest.png) | `src/run/game_sway_rest.tscn` |
| Pistol, end of a 240°/s left turn: yaw lag -3.65°, roll +1.46°. The gun sits to the right of rest and tilts (frame 56) | [02-turn-left-lag.png](story-041-gun-sway/02-turn-left-lag.png) | `src/run/game_sway_turn.tscn` |
| Looking up at 120°/s: pitch lag -1.75°, the muzzle dips (frame 95) | [03-look-up-lag.png](story-041-gun-sway/03-look-up-lag.png) | same scene |
| 0.5 s into a right strafe: roll -3.03° into the strafe, with the bob running (frame 60) | [04-strafe-right-roll.png](story-041-gun-sway/04-strafe-right-roll.png) | `src/run/game_sway_strafe.tscn` |
| Walking at 5 m/s, top of the bob: +8 mm (frame 66) | [05-walk-bob-high.png](story-041-gun-sway/05-walk-bob-high.png) | `src/run/game_sway_walk.tscn` |
| Same walk, bottom of the bob: -8 mm (frame 74) | [06-walk-bob-low.png](story-041-gun-sway/06-walk-bob-low.png) | same scene |
| LMG, the same left turn: yaw lag -5.68°, against the pistol's -3.65° (frame 56) | [07-lmg-turn-left-lag.png](story-041-gun-sway/07-lmg-turn-left-lag.png) | `src/run/game_sway_lmg_turn.tscn` |
| The lower right of each shot, enlarged side by side | [08-gun-close-ups.png](story-041-gun-sway/08-gun-close-ups.png) | — |

In every shot the crosshair is clear of the gun.

**Capture logs.** `capture-<scene>.txt` holds one line per frame of the motion, with the sway angles (pitch, yaw, roll) and the bob offset, plus the `CAPTURE SHOT` lines that name the frames above.

## Probe

`.scratch/probes/p041.gd`, run at `--fixed-fps` 60, 30 and 144 in that order (each run compares with the traces of the earlier ones): **26 of 26 pass at each rate**, with 0 SCRIPT ERROR ([probe-60.txt](story-041-gun-sway/probe-60.txt), [probe-30.txt](story-041-gun-sway/probe-30.txt), [probe-144.txt](story-041-gun-sway/probe-144.txt)).

| Check | Result |
|---|---|
| T1 turn, 180°/s for 0.3 s | Peak -2.63°, settles under 0.05° by 0.6 s, overshoot 0.04° |
| Same turn at 30, 60 and 144 fps | Largest difference 0.000004° (30 vs 60), 0.003° (144 vs 60) |
| T4 a 6° flick in one frame vs over 3 frames | Peak 0.93° vs 0.92° |
| P1 one-frame jumps of 180° yaw / 60° pitch (a teleport) | At most 1.4°, against the 5° cap |
| S1/S2 strafe right and left at 5 m/s | Roll -3.02° / +3.02°; walking forward or back 0° |
| B1-B5 bob | 0 standing; ±8 mm walking; exactly 0 after the ease-out; 0 in the air and through the whole dive |
| D1/D2 death | The death drop and the sway compose exactly; the sway fades to 0 while the view still turns |
| U1 pause | After a pause with a 30° view turn during it, the sway differs from an unpaused run by 0.00002° |
| W1 weight | LMG peak -3.89°, settles at 0.92 s; pistol -2.63° at 0.60 s |
| C1/C2 the camera | Identical with sway on and off, and the same shot point; unchanged by the viewmodel on every frame |
| K1 shooting with no turn | Camera kick up to 2.56°, sway 0.000000° |
| K2 a dive with no turn | The camera's film tilt up to 12.86°, sway 0.000000° |

## Regressions

- [regression-038-probe.txt](story-041-gun-sway/regression-038-probe.txt) (upgrade cards and the pause, run in real time as story 038 recorded it): 84 pass, 2 not run (the mouse mode needs a window), 0 fail. This matches the retained result.
- [regression-037-probe.txt](story-041-gun-sway/regression-037-probe.txt) (slow-motion zones and the player's time): 32 of 32.

**Stamp.** [stamp.txt](story-041-gun-sway/stamp.txt).

## How it was built

- **Where:** the `Viewmodel` root's own transform, the parent of the gun pivot and the hand pivot. The gun, both hands and the held coffee or cigarette therefore move together, and no `.tscn` change was needed. The root is composed as base pose, then the death drop (story 018), then the sway: a rotation about a pivot in data (the eye for now), then the bob.
- **Turn:**
  - The turn is the change in the look since the last frame (the body's heading and the head's pitch, which mouse look writes), per real second, so the kill hitstop does not inflate it.
  - It is clamped at 1080°/s, so a teleport cannot throw the gun.
  - After a gap (the first frame, a pause) the look is re-read without counting a turn.
- **Spring:** a damped spring per axis, stepped with its exact solution, so the motion is the same at any frame rate.
- **Data:** `assets/data/viewmodel/viewmodel_sway.tres` (`ViewmodelSwayData`, with range limits on every field) and `sway_weight` on each gun in `viewmodel.tres`.
- **Engine check** (godot-gdscript-specialist, report only):
  - Nothing breaks a criterion and no 4.5-4.7 API change applies.
  - It found that reading the camera would make shooting and diving sway the gun. That was fixed (K1, K2).
  - It found a NaN if stiffness were set to 0. That was fixed with range limits and a clamp.
  - It found that the turn rate counted hitstop time. That was fixed by measuring per real second.

## Open for Abdul

- **Starting values, all in `viewmodel_sway.tres`:**
  - lag 0.015° per °/s with a 5° cap, stiffness 150 and damping 0.8;
  - strafe roll 3° at 5 m/s, turn roll 2°;
  - bob 12 mm side and 8 mm up, 0.36 cycles per second per m/s;
  - weights: LMG 1.6, grenade launcher 1.5.

  If it feels floaty, raise the stiffness. If it feels stiff, raise the lag.
- **A very fast flick** (over about 18° in one frame at 60 fps) is capped by the 1080°/s clamp, so it lags a little less than the same turn spread over a few frames. This keeps a level start or teleport from throwing the gun.
- **Not seen on a Windows Forward+ build:** the shots come from the cloud's Compatibility renderer.

## Sign-off

- [x] Approved: the gun feels held, with weight on a turn and life on a walk, never floaty or seasick
- [x] Approved: the strafe roll and the walk bob read in play and are not too much
- [x] Approved: the LMG and the grenade launcher feel heavier than the pistol
- [x] Approved: the gun never hides the crosshair or the muzzle flash, and shooting and diving feel as before
- [x] Decided: the starting values above, kept as built

**Approved by**: Abdul **Date**: 2026-12-13

Abdul pulled and played the build on Windows and asked for no change to the sway. Then, in chat, they wrote "okey mark these as done". These rows were ticked from that message; the rows were not answered one by one.
