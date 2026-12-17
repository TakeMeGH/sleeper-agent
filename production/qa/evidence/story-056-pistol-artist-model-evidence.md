# Story 056: Pistol, the artist's model in first person: visual and feel evidence

> **Story**: `production/epics/last-dose/story-056-pistol-artist-model.md`
> **Type**: Visual/Feel
> **Captured**: 2026-12-15, Godot 4.7.2, windowed 1280x720 (Movie Maker, `.scratch/capture.sh`, last frame kept)
> **Status**: captured and self-reviewed; feel sign-off waiting on Abdul (nothing below is ticked)

Change made: `Gun_pistol` in `assets/data/viewmodel/viewmodel.tres` now shows `assets/art/weapons/Pistol.glb`; the `bot.tres` override is gone from that entry only. No script, no other gun, no `gun_feel.tres`, no import file changed.

| Value (`Gun_pistol`) | Before | After |
|---|---|---|
| `model` | `enemy_pistol.fbx` (`10_pistol`) | `Pistol.glb` (new ext id `10_pistol_glb`, no uid written) |
| `model_material` | `bot.tres` | removed (the artist's texture shows) |
| `model_fix_degrees` | (-67.85357, -173.5492, 61.65537) | (0, 180, 0) |
| `model_rotation_degrees` | (20.14, -26.13, -2.03) | (0, 0, 0) |
| `model_scale` | 1.45 | 1.4 |
| `model_offset` | (0.001, -0.003, -0.011) | (0, -0.0088, -0.009) |
| `hold_position`, `grip_*`, `magazine_*`, `reload_keys`, `finish_keys`, kick/raise values | unchanged | unchanged (see criteria 2 and 3) |

## Screenshots

Odd numbers are before (old model), even are after (Pistol.glb); each pair is the same scene and frame count. Files are in `story-056-pistol-artist-model/`.

| Shot | Files | Scene (frames) | What it shows |
|---|---|---|---|
| Idle | [01](story-056-pistol-artist-model/01-before-idle.png) / [02](story-056-pistol-artist-model/02-after-idle.png) | `src/player/test_range.tscn` (45) | Pistol in the right hand, coffee in the left. Before: one black wedge. After: navy pistol with slide, rear sight, ejection port and the red dot, same size and place |
| Reload, free hand off the pouch | [03](story-056-pistol-artist-model/03-before-reload-mag-moving.png) / [04](story-056-pistol-artist-model/04-after-reload-mag-moving.png) | `src/player/test_range_pistol_reload.tscn` (new, 36) | Only the gun hand is on screen; the free hand is below the view |
| Reload, magazine at the well | [05](story-056-pistol-artist-model/05-before-reload-mag-at-well.png) / [06](story-056-pistol-artist-model/06-after-reload-mag-at-well.png) | same (44) | Same: the free hand and the magazine stand-in are below the view |
| Reload, free hand under the grip | [07](story-056-pistol-artist-model/07-before-reload-rack.png) / [08](story-056-pistol-artist-model/08-after-reload-rack.png) | same (75) | Free hand comes up under the grip and covers the gun hand's fingers, as before |
| Reload, rack at the slide | [31](story-056-pistol-artist-model/31-before-reload-rack-slide.png) / [32](story-056-pistol-artist-model/32-after-reload-rack-slide.png) | same (86) | Free hand at the rear of the grip/slide, same place before and after |
| Reload, finish | [09](story-056-pistol-artist-model/09-before-reload-finish.png) / [10](story-056-pistol-artist-model/10-after-reload-finish.png) | same (112) | Free hand coming back in from the lower left, 12/12 rounds again |
| Firing | [11](story-056-pistol-artist-model/11-before-firing.png) / [12](story-056-pistol-artist-model/12-after-firing.png) | `src/player/test_range_pistol_fire.tscn` (new, 38) | Gun kicked up, yellow flash at the front of the slide |
| Widest heart-rate view (190 bpm, +20 deg) | [13](story-056-pistol-artist-model/13-before-hr190.png) / [14](story-056-pistol-artist-model/14-after-hr190.png) | `src/player/test_range_hr_screen_high.tscn` (120) | Pistol whole, no cut edge; the grip bottom shows below the palm in both |
| Coffee | [15](story-056-pistol-artist-model/15-before-coffee.png) / [16](story-056-pistol-artist-model/16-after-coffee.png) | `src/player/test_range_hold_coffee.tscn` (60) | Cup raised in the left hand, pistol unchanged in the right |
| Cigarette | [17](story-056-pistol-artist-model/17-before-cigarette.png) / [18](story-056-pistol-artist-model/18-after-cigarette.png) | `src/player/test_range_hold_cigarette.tscn` (60) | Cigarette in the left hand at the bottom, pistol unchanged |
| Dive, launch | [19](story-056-pistol-artist-model/19-before-dive-launch.png) / [20](story-056-pistol-artist-model/20-after-dive-launch.png) | `src/player/test_range_pistol_dive.tscn` (new, 18) | View tilting into the dive, pistol in hand |
| Dive, airborne | [21](story-056-pistol-artist-model/21-before-dive-airborne.png) / [22](story-056-pistol-artist-model/22-after-dive-airborne.png) | same (30) | Camera rolled, gun and both hands in view, ammo down (firing during the dive) |
| Dive, slide | [23](story-056-pistol-artist-model/23-before-dive-slide.png) / [24](story-056-pistol-artist-model/24-after-dive-slide.png) | same (46) | Camera low and tilted, gun in view |
| Death collapse (mid-fall) | [25](story-056-pistol-artist-model/25-before-death-fall.png) / [26](story-056-pistol-artist-model/26-after-death-fall.png) | `src/run/game_death_fall.tscn` (130) | Identical: view rolled, no gun in the frame in either |
| Bullets | [27](story-056-pistol-artist-model/27-before-bullets.png) / [28](story-056-pistol-artist-model/28-after-bullets.png) | `src/player/game_pistol_bullets.tscn` (new, 150) | Frozen on the shot frame (`pause_after_last = 0`): flash at the front of the slide |
| Slow motion | [29](story-056-pistol-artist-model/29-before-slow-motion.png) / [30](story-056-pistol-artist-model/30-after-slow-motion.png) | `src/player/test_range_shift_slow.tscn` (60) | SLOW band, pistol in hand |
| Dropped gun at rest | [33](story-056-pistol-artist-model/33-before-death-rest.png) / [34](story-056-pistol-artist-model/34-after-death-rest.png) | `src/run/game_death_rest.tscn` (200) | The gun on the floor after the collapse: before a black blob; after the navy pistol |

Odd shots 27, 31 and 33 were taken by copying the pre-edit `viewmodel.tres` (kept outside the repo) over the live file, capturing, and copying the edited file back (checked identical with `cmp`). All other before shots (01-25, 29) were taken before any edit.

`story-056-pistol-artist-model/iterations/` keeps the tuning shots, kept because they show why the scale is 1.4: `b-idle-s1.0.png` (scale 1.0), `a-idle-s1.24.png` (1.24), `c-*-s1.4.png` (1.4 idle, firing, reload, heart rate 190), and `death-fall-f88/96/104/114.png`, `death-rest-f200.png` (scan for the dropped gun). Probe scripts used for the numbers: `probe_model.gd.txt` (vertex extents of a model in gun-pivot space), `probe_mag.gd.txt` (magazine stand-in position per reload key), `setpistol.py.txt` (rewrites keys in the `Gun_pistol` block). The `.log` files next to the shots are the capture logs.

## Review notes per criterion (self review, not a sign-off)

1. **The pistol is the artist's model** (covered). `Gun_pistol.model` is `Pistol.glb`; the override line is gone (diff of `viewmodel.tres` against the pre-edit copy shows only the changes in the table above). Shots 02, 14, 34. **Colour fix: none needed.** The GLB has one material (`guns_a`): an embedded sRGB base-colour texture, metallic 0, no vertex colours and no base-colour factor, so the importer reads it as sRGB albedo. The Quaternius problem (linear vertex colours read as sRGB) cannot occur here. Measured on shot `iterations/c-idle-s1.4.png`: the gun's mean pixel is RGB (25, 25, 42) against the texture's pistol region mean (50, 50, 68): the same blue-navy hue at about half the brightness, which the test range lighting explains (ambient 0.6, mostly side faces in view). It is dark in the texture itself; in the dark canteen (28, 34) it reads nearly black-navy. Whether that is dark enough to need a lighter albedo is Abdul's eye. `Pistol.glb.import` was not touched (`--import` ran clean afterwards).
2. **It sits where the old pistol sat** (covered in stills, with one deviation). Same size, place and angle: 01/02 and 13/14 (side by side at 3x: slide top-left corner at the same pixel, grip bottom below the palm in the same place). The right hand closes around the grip: the fingers sit in front of the grip as before, no finger is seen through the frame (3x crops of 01/02 and 13/14). Nothing clips at normal fov (02) or at 190 bpm (14: gun whole, no cut edge). **Deviation: `model_scale` is 1.4, not near 1.0.** At 1.0 (`iterations/b-idle-s1.0.png`) the pistol is mostly hidden behind the arms rig's hand; 1.4 gives the old gun's box (old 0.037 x 0.165 x 0.218 m in the gun pivot, new 0.034 x 0.166 x 0.229 m). The 1.4 follows the "same size, place and angle as before" line of the criterion over the "near 1.0" line of the notes; Abdul decides.
3. **The reload lines up** (partly). Covered: the free hand reaches the rear of the slide and the grip at the same place as before (31/32, 07/08) and returns the same way (09/10). The reload keys and finish keys were not changed. **Not covered by eye: the magazine stand-in leaving and entering the well.** In every reload frame, before and after, the free hand and the stand-in are below the view (the insert is under the bottom edge, behind the HUD bar), so no still shows it. Numbers (`probe_mag.gd.txt`): at the insert key (t 0.5) the stand-in's box spans x 0.002 to 0.042, y -0.122 to -0.028, z -0.059 to 0.015 in the gun pivot; the new grip (y below -0.02) spans x -0.017 to 0.017, y -0.069 to -0.036, z -0.021 to 0.042. So the stand-in sits about 2 cm right of and 3 cm ahead of the grip's centre line, as it did for the old grip (about 2.7 cm ahead); the new grip bottom is about 8 mm further back than the old one. I did not retune `magazine_*` because no capture could show the result.
4. **Firing still feels the same** (partly). No kick, recoil, raise, sway or settle value changed, so the feel is unchanged by construction; the pose in 12 shows the same kick. Flash: at the front of the slide in 12 and 28, about 3 mm from the new model's muzzle (the model's muzzle ends at z -0.181 in the gun pivot, `gun_feel.tres` has the pistol's `muzzle_offset` at (0, 0.065, -0.178), which I did not change). Bullets: the streak start is the same point by code (`GunFeel.get_muzzle_point` projects `muzzle_offset`), but **no still shows a streak** (28 is frozen on the shot frame and the streak is not visible), so "bullets start at the new muzzle" rests on the code and the flash. Not captured: the raise and lower on a switch, sway with the pistol, and the feel itself (hand, ear).
5. **The rest of the first person still works** (mostly covered). Coffee 16 and cigarette 18: the prop is in the left hand and the pistol is unchanged. Dive 20, 22, 24 and slow motion 30: gun and hands in view, no clipping. Death: the dropped gun is a copy of the viewmodel mount (`death_collapse.gd`, `_release_gun`), so it carries the new model and scale; **34 shows it lying on the floor as the navy pistol.** **Not seen: the gun in mid-air.** At the freeze used by `game_death_fall.tscn` (25/26) and at four earlier frames (`iterations/death-fall-f*.png`) the gun is already out of the picture, so the fall of the drop is not covered.
6. **Steps for the next guns written down** (covered): section below.
7. **Evidence and sign-off** (partly): before and after screenshots exist for idle, mid-reload, firing and +20 deg; Abdul's sign-off is open (below). No automated test: tests are waived at `qa.level` minimal and the change is data only.

## Known gaps

- The magazine stand-in is not seen in any shot (criterion 3); it was left as it was.
- No bullet streak is visible in a still (criterion 4).
- The mid-air drop of the gun on death is not seen (criterion 5); only the gun at rest.
- Raise/lower, sway and kick feel with the new model are unchanged in data but were not looked at in motion.
- The new pistol reads dark navy, nearly black in the canteen; judged by eye only.
- `gun_feel.tres` (pistol `muzzle_offset`) is outside this story's file list. It still fits because the model was fitted to the old muzzle point; at scale 1.0 it would not.
- The existing capture scenes `test_range_feel_reload.tscn`, `test_range_feel_flash.tscn` and `test_range_dive_*.tscn` set `debug_gun_index = 1`, which gives the SMG, not the pistol. `test_range_reload.tscn` (pistol) lets the heart rate drift into the slow band (53 bpm in the first capture), which stretches the reload; the new `test_range_pistol_reload.tscn` holds 100 bpm.
- No `stamp.txt` was written (it belongs to the sign-off).
- The enemy pistol's gun, the weapon box and the HUD icon were not touched (out of scope: story 060 and the 2D icon).

## Steps for the next guns

Do these in this order for the SMG and shotgun (057), the box guns (058) and the launcher (059). Replace `pistol` with the gun.

1. **Before shots first.** Copy `assets/data/viewmodel/viewmodel.tres` somewhere outside the repo (git is not used for this); you will want it to take more "before" shots later. Pick scenes that really show the gun: `debug_gun_index` 1 or 2 with an empty `debug_give_guns` gives the SMG and shotgun; the other guns need `debug_give_guns` (see `test_range_gun_revolver.tscn`). Take idle, reload (frames below), firing, heart rate 190 (`test_range_hr_screen_high.tscn` shows slot 0, so make a variant with the gun index), coffee, cigarette, a dive, bullets, slow motion, death rest.
2. **Read the GLB.** Parse the JSON chunk with `python -I` (node names, vertex bounds, material, texture). Note the material for the colour check (sRGB base-colour texture and no vertex colours means no import script is needed; vertex colours or a base-colour factor would mean look again).
3. **Swap the model, drop the override.** Add an `[ext_resource]` for the GLB with a new unique id and no `uid=`, point `model` at it, delete that gun's `model_material` line (keep `bot.tres` ext id if another gun uses it). Run `godot --headless --path . --import` once.
4. **`model_fix_degrees`.** glTF faces +Z, the viewmodel wants the muzzle toward -Z: use (0, 180, 0) and set `model_rotation_degrees` to 0 (the old values were tuned to the old model's odd axes). Check with `probe_model.gd.txt`: the "front (min z)" vertex must be the muzzle. A zero fix means "use the default fbx turn", so never leave it at (0, 0, 0).
5. **`model_scale`.** Run `probe_model.gd.txt` with the current values to get the old model's box in the gun pivot, then pick the scale that gives the new model the old height and length. Do not aim for 1.0: at true size the pistol was hidden behind the hand. For the pistol this gave 1.4.
6. **`model_offset`.** Put the grip bottom y and the muzzle z where the old ones were: `offset_y = old_bottom_y - new_bottom_y * scale`, `offset_z = old_front_z - new_front_z * scale` (old front z is also the gun's `muzzle_offset.z` in `gun_feel.tres`). Capture idle and compare a 3x crop of before and after (slide corner at the same pixel, grip bottom under the palm).
7. **Muzzle flash.** Capture the firing scene with `debug_flash_hold_frames`; the flash must sit on the muzzle. The point is `muzzle_offset` in `gun_feel.tres`, which is not in these stories' file lists: if the flash is off by more than about 1 cm, name that file in the story and move it.
8. **Hand: `hold_position`, `grip_*`.** Only if the 3x crop shows fingers through the frame, a gap, or the gun floating off the palm. For the pistol none were needed.
9. **Reload: `magazine_*`, `reload_keys`, `finish_keys`, `shell_*`.** Run `probe_mag.gd.txt` to see where the stand-in sits against the new magazine well at each key. Capture the reload at frames where the free hand is on screen: use a scene that holds the heart rate (100 bpm) so the player-time slow band does not stretch the timeline; start the reload at frame 15 and use `15 + 90 * p` with the warped key times (the pistol: 36, 44, 75, 86 and 112 for 1.5 s). Check start, middle, end and the finish.
10. **Everything else, after.** Idle, reload frames, firing, heart rate 190, coffee, cigarette, dive (frames 18, 30, 46), bullets (`game_pistol_bullets.tscn` with `gun` set, `pause_after_last = 0`), slow motion, and the dropped gun at rest (`game_death_rest.tscn`, 200 frames). Look at the death mid-fall too and say if the gun is not in the picture.
11. **Colour.** Compare the mean colour of the gun's pixels with the texture's (Pillow, as in review note 1). Add an import fix only if the hue is off, and say why.
12. **Write the evidence doc** with the unticked sign-off, and list every shot that could not show what it was meant to.

## Sign-off

- [ ] Approved: feel by hand (kick, recoil, raise and lower, sway, reload with the new pistol) (Approved by: (waiting on Abdul))
- [ ] Approved: look in hand (size, grip, colour, flash position) (Approved by: (waiting on Abdul))
- [ ] Approved: model scale 1.4 instead of near 1.0 (Approved by: (waiting on Abdul))

Approved by: (waiting on Abdul)
