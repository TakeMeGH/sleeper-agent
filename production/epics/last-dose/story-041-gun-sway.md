# Story 041: Gun sway: the gun lags behind a turn, tilts into a strafe and bobs while walking

> **Epic**: Last Dose
> **Status**: Ready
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

- [ ] **Turn lag.** When the view turns, the gun and both hands trail the turn, then catch up.
  - They rotate against the turn: yaw against a left or right turn, pitch against an up or down look.
  - The lag grows with turn speed, up to a cap, and settles back with a soft spring, with no snap and no endless wobble.
  - A flick of the mouse gives a short lag that settles. A slow pan gives a small, steady lag.
- [ ] **Strafe tilt.** Moving sideways rolls the gun a few degrees into the strafe, and turning adds a little roll. Moving forward or back does not roll it.
- [ ] **Walk bob.** Walking on the ground moves the gun in a small looping bob.
  - Its rate follows the player's ground speed, so superspeed bobs faster.
  - It eases in when the player starts moving and eases out to rest when they stop.
  - It stops in the air (the dive's leap and fall, a drop). The landing keeps its own dip, and the dive's slide does not bob.
- [ ] **The view and the aim stay steady.** Sway moves only the viewmodel (gun and hands).
  - The world camera, the crosshair, where shots go and the aim tremor at a high heart rate (story 002's zones) are unchanged by sway.
  - With sway on and off, a shot at a still target lands on the same point.
- [ ] **It layers with the gun's other motion.** Sway adds to the shot kick, raise, swap, reload lean, consume pose, dip and death drop, and fights none of them.
  - The free hand holding a coffee or a cigarette sways with the gun.
  - It fades out when the player dies (story 018) and is still while the game is paused (the upgrade cards, story 038).
- [ ] **The same at any frame rate.** At 30, 60 and 144 fps, the same turn, strafe or walk gives the same motion (within a small tolerance). A turn of the same angle in one frame or over several gives the same peak lag, within the cap.
- [ ] **Heavier guns sway more and settle slower.** Each gun has a sway weight in data.
- [ ] **Every value is in data.** That covers:
  - turn lag per degree per second, the lag cap, and the spring's stiffness and damping;
  - strafe roll and turn roll in degrees;
  - bob size (side and up), bob rate per m/s, and the ease in and out times;
  - each gun's weight;
  - an on/off switch.

**Feel**

- [ ] The gun feels held: it has weight on a turn and life on a walk, never floaty or seasick, and it never hides the crosshair or the muzzle flash.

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

- `src/viewmodel/viewmodel.gd` (the sway offset, the spring, the bob)
- `src/viewmodel/viewmodel_data.gd` (a `sway` field)
- New: `src/viewmodel/viewmodel_sway_data.gd` (+ `.uid`), `assets/data/viewmodel/viewmodel_sway.tres`
- `src/viewmodel/viewmodel_gun_data.gd` (`sway_weight`) and the viewmodel gun entries that use it
- New capture: `src/run/sway_capture.gd` and `src/run/game_sway_*.tscn`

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

**Status**: [ ] Not yet created

---

## Dependencies

- Depends on: `story-004-viewmodel-and-consuming.md`, `story-011-shooting-feel.md` (same folder)
- Also touches: stories 007 (the dive), 018 (the death drop), 037 (the player's own time), 038 (the pause)

## Calls beyond the design

For Abdul's review.

- "Sway" means the gun sways as the player moves, and the view stays steady · chosen by Abdul 2026-12-13
- Turn lag, strafe roll and walk bob, with no bob in the air or during the slide · chosen 2026-12-13 (story creation)
- Heavier guns sway more and settle slower (a weight per gun) · chosen 2026-12-13 (story creation)
- The free hand sways with the gun, since the whole arms rig moves together · chosen 2026-12-13 (story creation)
