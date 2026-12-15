# Story 041: Gun sway: the gun lags behind a turn, tilts into a strafe and bobs while walking

> **Epic**: Last Dose
> **Status**: Complete
> **Layer**: N/A (minimal)
> **Type**: Visual/Feel
> **Estimate**: M
> **Manifest Version**: N/A (minimal — no control manifest)
> **Last Updated**: 2026-12-13

## Context

**GDD**: `design/game-brief.md`
**Requirement**: Brief MVP feature 41 (added 2026-12-13)

**Why**: Abdul's request (2026-12-13): "i want to have sway control like moortus". No game by that name was found, so Abdul chose what sway means here: **the gun sways as you move**. The gun lags and tilts when the player turns and strafes, and bobs while walking. The view stays steady.

**ADR Governing Implementation**: N/A (minimal — no ADRs)
**ADR Decision Summary**: N/A (minimal — no ADRs)
**ADR Version**: N/A (minimal — no ADRs)

**Engine**: Godot 4.7 | **Risk**: HIGH (4.7 timeline row in `docs/engine-reference/godot/VERSION.md`)
**Engine Notes**: none (no ADR engine-compatibility analysis at minimal). The viewmodel draws in its own view camera, on render layer 20 (`ViewmodelData.render_layer`), and `sync_camera()` copies the world camera every frame. Today the gun moves only for the shot kick, raise, swap, reload, the dip and the death drop. Nothing sways it.

**Control Manifest Rules (this layer)**: N/A (minimal — no control manifest)

---

## Acceptance Criteria

*From the brief's MVP list ("Gun sway…", added 2026-12-13) and Abdul's choice (2026-12-13):*

**Rules**

- [x] **Turn lag.** When the view turns, the gun and both hands trail the turn, then catch up.
  - They rotate against the turn: yaw against a left or right turn, pitch against an up or down look.
  - The lag grows with turn speed, up to a cap, and settles back with a soft spring, with no snap and no endless wobble.
  - A flick of the mouse gives a short lag that settles. A slow pan gives a small, steady lag.
- [x] **Strafe tilt.** Moving sideways rolls the gun a few degrees into the strafe, and turning adds a little roll. Moving forward or back does not roll it.
- [x] **Walk bob.** Walking on the ground moves the gun in a small looping bob.
  - Its rate follows the player's ground speed, so superspeed bobs faster.
  - It eases in when the player starts moving and eases out to rest when they stop.
  - It stops in the air (the dive's leap and fall, a drop). The landing keeps its own dip, and the dive's slide does not bob.
- [x] **The view and the aim stay steady.** Sway moves only the viewmodel (gun and hands).
  - The world camera, the crosshair, where shots go and the aim tremor at a high heart rate (story 002's zones) are unchanged by sway.
  - With sway on and off, a shot at a still target lands on the same point.
- [x] **It layers with the gun's other motion.** Sway adds to the shot kick, raise, swap, reload lean, consume pose, dip and death drop, and fights none of them.
  - The free hand holding a coffee or a cigarette sways with the gun.
  - It fades out when the player dies (story 018) and is still while the game is paused (the upgrade cards, story 038).
- [x] **The same at any frame rate.** At 30, 60 and 144 fps, the same turn, strafe or walk gives the same motion (within a small tolerance). A turn of the same angle in one frame or over several gives the same peak lag, within the cap.
- [x] **Heavier guns sway more and settle slower.** Each gun has a sway weight in data.
- [x] **Every value is in data.** That covers:
  - turn lag per degree per second, the lag cap, and the spring's stiffness and damping;
  - strafe roll and turn roll in degrees;
  - bob size (side and up), bob rate per m/s, and the ease in and out times;
  - each gun's weight;
  - an on/off switch.

**Feel**

- [x] The gun feels held: it has weight on a turn and life on a walk, never floaty or seasick, and it never hides the crosshair or the muzzle flash.

---

## Implementation Notes

- **Where:** a sway offset on the viewmodel's arms rig (one transform above the gun pivot), so the gun, the grip hand and the free hand move together. Compute it in `viewmodel.gd`'s `_process`, after `sync_camera()`. The camera has moved by then, so the turn rate is this frame's yaw and pitch change of the world camera divided by delta. Read the camera, not mouse events, so any input that turns the view sways the gun.
- **Spring:** a critically damped (or slightly under-damped) spring per axis, stepped with delta so the motion does not depend on the frame rate. Clamp the input turn rate so a large one-frame turn (the death collapse, a level load) cannot throw the gun.
- **Bob:** a figure-of-eight (side at half the rate of up) on a phase that advances with ground speed × delta. Ground speed comes from the player body's horizontal velocity while `is_on_floor()`. A dive is in progress while `DiveState` is active.
- **Time:** the player is never slowed by their own zone (story 037), and `PlayerTime` gives the player's own delta. Use the same clock the viewmodel's other motion uses, so sway stays in step with the kick and reload.
- **Data:** a `ViewmodelSwayData` resource (new file) referenced from `ViewmodelData`, with `assets/data/viewmodel/viewmodel_sway.tres`, plus `sway_weight` on `ViewmodelGunData` (1.0 for the pistol and SMG, heavier for the LMG and the grenade launcher; tune in play).
- **Capture:** a capture driver that turns the camera at a set rate, strafes, and walks. A still frame of each shows the gun's offset from rest, and the log prints the offsets per frame at 30 and 60 fps.

---

## Out of Scope

- Moving the world camera (head bob, camera roll): Abdul chose a steady view.
- Aim-down-sights, weapon inspect, or sway that changes where shots go.
- Sway that grows with the heart rate (a possible later tie-in).
- A settings-menu slider (the brief has no full settings menu); the data switch is enough.

---

## Files

- `src/viewmodel/viewmodel.gd` (`_update_sway`: turn lag from the look (body heading and head pitch) per real second, a damped spring per axis, strafe and turn roll, walk bob, the death fade and pause hold; `_apply_root_transform` composes base pose, death drop and sway; `set_death_drop` stores the drop; exports `body` and `dive_state`; getters `get_sway_degrees`, `get_sway_offset`)
- `src/viewmodel/viewmodel_data.gd` (`sway` field), `src/viewmodel/viewmodel_gun_data.gd` (`sway_weight`)
- New: `src/viewmodel/viewmodel_sway_data.gd` (+ `.uid`), `assets/data/viewmodel/viewmodel_sway.tres`
- `assets/data/viewmodel/viewmodel.tres` (links the sway data; `sway_weight` 1.6 on the LMG, 1.5 on the grenade launcher)
- `src/player/player.tscn` (the Viewmodel's `body` and `dive_state` wired)
- New capture: `src/run/sway_capture.gd` (+ `.uid`), `src/run/game_sway_rest.tscn`, `game_sway_turn.tscn`, `game_sway_strafe.tscn`, `game_sway_walk.tscn`, `game_sway_lmg_turn.tscn`
- `.godot/global_script_class_cache.cfg` (the new class `ViewmodelSwayData`)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

---

## Test Evidence

**Story Type**: Visual/Feel
**Required evidence**: tests waived at `qa.level` minimal (advisory). The retained screenshots are required in `production/qa/evidence/story-041-gun-sway/`:
- at rest;
- mid-turn left and mid-turn up (the lag);
- mid-strafe (the roll);
- the high and the low point of a walk bob;
- the LMG mid-turn beside the pistol mid-turn (the weight).

Also needed:
- a probe log: the offsets per frame for the same turn at 30 and 60 fps, the shot point with sway on and off, and no bob in the air;
- sign-off in `production/qa/evidence/story-041-gun-sway-evidence.md`.

**Status**: [x] Created: `production/qa/evidence/story-041-gun-sway/` (screenshots 01-08, 5 capture logs, `probe-60.txt`, `probe-30.txt`, `probe-144.txt` at 26/26 each, regression probes 037 and 038, `stamp.txt`) and `production/qa/evidence/story-041-gun-sway-evidence.md` (feel signed off by Abdul on 2026-12-13)

---

## Dependencies

- Depends on: `story-004-viewmodel-and-consuming.md`, `story-011-shooting-feel.md` (same folder)
- Also touches: stories 007 (the dive), 018 (the death drop), 037 (the player's own time), 038 (the pause)

## Calls beyond the design

Kept as built: Abdul closed the story on 2026-12-13 ("okey mark these as done") with this list in the story; they were not asked one by one.

- "Sway" means the gun sways as the player moves, and the view stays steady · chosen by Abdul 2026-12-13
- Turn lag, strafe roll and walk bob, with no bob in the air or during the slide · chosen 2026-12-13 (story creation)
- Heavier guns sway more and settle slower (a weight per gun) · chosen 2026-12-13 (story creation)
- The free hand sways with the gun, since the whole arms rig moves together · chosen 2026-12-13 (story creation)
- Starting values: lag 0.015° per °/s with a 5° cap, spring stiffness 150 (about 1.95 Hz) and damping 0.8 (about 1.5 % overshoot), strafe roll 3° at 5 m/s, turn roll up to 2°, bob 12 mm side and 8 mm up at 0.36 cycles per second per m/s (from 0.3 m/s), eases 0.3 s in and 0.2 s out, death fade 0.25 s (`assets/data/viewmodel/viewmodel_sway.tres`) · chosen 2026-12-13 (build)
- Weights: LMG 1.6, grenade launcher 1.5, every other gun 1.0. Weight scales the lag and its cap and slows the spring; it does not scale the roll or the bob (`viewmodel.tres`, `ViewmodelGunData.sway_weight`) · chosen 2026-12-13 (build)
- Sway turns about the eye (`pivot` (0, 0, 0), a field the story did not name) · chosen 2026-12-13 (build)
- The turn is read from the look (body heading and head pitch) per real second, not from the camera node, so the shot kick, the dive's film tilt and the hitstop never sway the gun · chosen 2026-12-13 (build, after the engine check)
- A turn faster than 1080°/s is clamped, so a level start or teleport cannot throw the gun; a flick of more than about 18° in one frame at 60 fps lags a little less than the same turn spread over frames · chosen 2026-12-13 (build)
- No strafe roll during a dive (the dive already rolls the camera) · chosen 2026-12-13 (build)
- Death is read from `PlayerController.input_locked`, which only the death collapse sets · chosen 2026-12-13 (build)

## Completion Notes
**Completed**: 2026-12-13 (closed on Abdul's "okey mark these as done")
**Criteria**: 9/9 passing
- The rules: the probe, 26 of 26 at 30, 60 and 144 fps, and screenshots 01-08.
- The feel: signed off by Abdul on 2026-12-13, after pulling and playing the build on Windows.
**Deviations**: None
**Test Evidence**: Visual/Feel; tests waived at qa.level minimal. Run: OBSERVED, `production/qa/evidence/story-041-gun-sway/`:
- 8 screenshots and 5 capture logs;
- `probe-60.txt`, `probe-30.txt` and `probe-144.txt`, 26 of 26 each;
- regression probes 037 and 038, and `stamp.txt`.

The sign-off is in `production/qa/evidence/story-041-gun-sway-evidence.md`. At close the stamp shows `src/viewmodel/viewmodel.gd` changed after the evidence: story 042 added `get_view_camera` to it. The sway code is unchanged, and story 042's regression run of this probe passed 26 of 26.
**Reviewed by**: self, no independent review (solo mode); engine check by godot-gdscript-specialist, no 4.5-4.7 API change applies, its three findings fixed
**Sign-off**: Abdul pulled and played the build on Windows, then wrote "okey mark these as done" on 2026-12-13. The starting values are kept as built.
