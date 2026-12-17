# Story 059: Grenade launcher and its grenade, the artist's models: visual and feel evidence

> **Story**: `production/epics/last-dose/story-059-grenade-launcher-artist-models.md`
> **Type**: Visual/Feel
> **Captured**: 2026-12-15, Godot 4.7.2, windowed 1280x720 (Movie Maker. `.scratch/run059.sh` kept every frame in `.scratch/seq059/<b|a>_<tag>/`, and `.scratch/pick059.py` copied the named frames here)
> **Status**: captured and self-reviewed at review-sheet size and in crops. Feel sign-off waits on Abdul (nothing below is ticked)

**What changed:**
- `Gun_grenade_launcher` in `assets/data/viewmodel/viewmodel.tres` now shows `assets/art/weapons/Grenade_Launcher.glb`. The `q_gl` ext line (Poly Pizza `Grenade_Launcher.glb`) was replaced by a new id, `20_gl_glb`, with no `uid=`. Nothing in the file uses `q_gl` any more, so no viewmodel entry uses a third-party gun model now. The four matte materials were swapped in by the Poly Pizza file's `.import`, so they no longer apply. That `.import` and the four `.tres` are untouched (story 063).
- Six `Key_gl_*` reload keys moved.
- `src/weapons/grenade.tscn` shows `Grenade_Launcher_grenade.glb` in place of the primitive shell, nose and band.
- Not changed: `gun_feel.tres`, every script, every import file, every other gun, the weapon box, the slot machine and the enemies.

| Value | Before | After |
|---|---|---|
| `Gun_grenade_launcher.model` | Poly Pizza `Grenade_Launcher.glb` (`q_gl`) | `assets/art/weapons/Grenade_Launcher.glb` (`20_gl_glb`) |
| `model_fix_degrees` | (0, -90, 0) | (0, 180, 0) |
| `model_rotation_degrees` | (0, 12, 0) | **(0, 12, 0), kept** (story 056 step 4 says 0; see below) |
| `model_scale` | 0.24 | **0.5** |
| `model_offset` | (0.047, 0.016, 0.0056) | **(0.064, -0.008, 0.073)** |
| `Key_gl_r1`, `Key_gl_r6`, `Key_gl_f1` `position` (hand at the drum, start and end) | (0, -0.104, -0.0065) | **(0.02, -0.084, 0.0335)** |
| `Key_gl_r5` `position` (shell under the drum, t 0.8) | (0, -0.154, -0.0065) | **(0.02, -0.134, 0.0335)** |
| `Key_gl_f2` `position` (finish, hand at the drum) | (-0.02, -0.11, -0.02) | **(0, -0.09, 0.02)** |
| `Key_gl_f3` `position` (finish, hand across the drum) | (0.07, -0.09, -0.02) | **(0.09, -0.07, 0.02)** |
| `Key_gl_r2`-`r4`, `f4`, `f5` (the trip to the pouch and back), every key's rotation and curl | unchanged | unchanged |
| `reload_pose_offset` / `_degrees` / `_seconds` / `_release_at` (the lean) | (0, 0.03, 0.05) / (6, 10, -24) / 0.22 / 0.5 | **unchanged** (see review note 3) |
| `hold_position`, `grip_*`, `magazine_*`, `shell_*`, kick/raise/sway | unchanged | unchanged |
| `gun_feel.tres` launcher `muzzle_offset` | (0.013, 0.035, -0.16) | unchanged (the new tip is 0.8 cm from it, under the 1 cm rule) |
| `grenade.tscn` `Body/Shell`, `Body/Nose`, `Body/Band` | primitive meshes | removed |
| `grenade.tscn` sub_resources `Mesh_shell`, `Mesh_nose`, `Mesh_band`, `Mat_shell`, `Mat_nose`, `Mat_band` | each used once, by those three nodes only | removed |
| `grenade.tscn` `Body/Model` | none | instance of `Grenade_Launcher_grenade.glb` (ext `3_grenade_glb`, no `uid=`). Position (0, 0, 0.00363), rotation (-1.5708, 0, 0), **scale 0.5** |

`format=3` is kept and no id was reused. No `unique_id=` was written. `Body/BlinkLight`, `Trail`, `LaunchPuff` and the script's four node paths are unchanged. `grenade.gd` does not name `Shell`, `Nose` or `Band` (grep of `src/`).

## How the numbers were found

All values are in gun-pivot space. `.scratch/probe059.gd` gave the boxes and side profiles. It is 057's probe plus an x-profile and a rotation argument. `.scratch/glbinfo059.py` read the GLB JSON, and `glbprof057.py` gave the texture means.

| | Box (w x h x l, m) | Front (muzzle) | Lowest | Rear |
|---|---|---|---|---|
| Old Poly Pizza, as mounted (12 deg yaw included) | 0.137 x 0.132 x 0.293 | z -0.166, tip centre about (0.013, 0.034) | (0.073, -0.051, 0.083) | z 0.127 |
| Old, along its own axes (mesh bounds x 100 x 0.24) | 0.115 x 0.133 x 0.288 | | | |
| New GLB, true size | 0.144 x 0.271 x 0.751 (bore centre y 0.0856, barrel tip 4.5 cm across) | | | |
| New, as mounted (0.5, yaw 12) | 0.101 x 0.136 x 0.371 | z -0.168, tip centre (0.013, 0.035) | (0.070, -0.033, 0.072) | z 0.203 (the stock) |

- **No box fits both ways.** The length ratio is 0.38 and the height ratio is 0.49. The new model is long and thin, with a tall stock behind the grip, against the old stubby launcher.
- **Scale 0.5:**
  - It matches the old height (0.136 against 0.133).
  - It matches the grip-bottom-to-muzzle length (0.240 against 0.249).
  - The extra length is all stock: the new rear reaches 7.6 cm nearer the camera than the old one.
- **Angle: the 12 deg yaw is kept.** The old model's axis in the pivot runs from x about 0.065 at the rear to about 0.005 at the muzzle, roughly 13 deg. This is the on-screen angle, not an artefact of the old axes: the Poly Pizza mesh is symmetric about its own axis, and the -90 fix lines that axis up with -Z. So the new entry uses fix (0, 180, 0) with the same (0, 12, 0). In 01/02 the barrel lies at the same slope.
- **Place: muzzle and bore first, grip second.**
  - The tip centre sits on the old flash point (x 0.013, y 0.035), and the tip is at z -0.168 against the old -0.166, so `muzzle_offset` was left alone.
  - Cost: the new grip bottom is 1.8 cm higher than the old one (y -0.033 against -0.051) and 1.1 cm further forward. `grip_position` was not moved.
- **Drum:**
  - Old drum: z -0.10 to 0.04, y -0.042 to 0.074.
  - New drum: shorter and further back, z about -0.045 to 0.04, y -0.023 to 0.090, left face at x about 0.008.
  - The keys where the free hand is at the drum moved by (+0.02, +0.02, +0.04). This puts the shell stand-in at the same relative place on the new drum (lower left, about 30% back from its front face). The stand-in's end point (t 1.0) goes from (0.007, -0.020, -0.060) to (0.027, 0.000, -0.020).
  - These two stand-in points are arithmetic (key position plus the move, rotation unchanged). I did not run the probe again after the key move.
- **Grenade:**
  - The GLB's long axis is +Y: the nose tip is at y 0.0364, the flat base at y -0.0219, radius 0.019. It is 3.3-3.8 cm across and 5.8 cm long.
  - A -90 deg turn about X points the nose along -Z, the old flight axis (the old `Nose` sat at -Z, and the script spins `Body` about `Vector3.FORWARD`). In 24 the rounded nose faces away from the barrel.
  - At true size the artist's grenade fits his barrel tip (3.8 cm in a 4.5 cm barrel). The launcher is shown at 0.5, so the grenade is at 0.5: **1.9 cm across, 2.9 cm long**. The old primitive grenade was 4.8 cm across and 9.4 cm long, sized against the old launcher's 4.6 cm barrel.
  - In 24 (the same launcher at 0.5) the grenade is 84 px tall at the muzzle. The barrel tip is about 96 px, read off a half-size sheet.
  - The world grenade spawns at `GrenadeData.spawn_offset` in the main camera (75 deg), while the viewmodel has its own camera (`view_fov` 60). So "matches the bore" here is the artist's proportion, not a pixel match at launch.

## Screenshots

Odd numbers are before (taken before any edit), even numbers are after. Each pair is the same scene and frame number. The `.log` next to each shot is its run log. Every run log, before and after, ends with "N resources still in use at exit" and an ObjectDB leak warning from Movie Maker's quit. The after logs have no other error or warning.

**New capture scenes (5):**
- `src/player/test_range_grenade_launcher_reload.tscn`: reload at frame 40, heart held at 100 bpm. It fires one grenade first (6/12 to 5/12 at f48), and the shell is in at f80 (6/11).
- `src/player/test_range_grenade_launcher_fire.tscn`: fires at frame 36, flash held 8 frames.
- `src/player/test_range_grenade_launcher_hr190.tscn`: heart held at 190 bpm.
- `src/run/game_grenade_close.tscn`: arc mode, pause 2 frames after the shot.
- `src/run/grenade_closeup_capture.tscn`: a still close-up. The artist's launcher at 0.5 with a `grenade.tscn` 1 cm ahead of its muzzle, seen from the side. It is the only shot where the grenade model can be judged.

**Existing scenes used:** `game_overdose_launcher.tscn`, `game_grenade_arc.tscn`, `game_grenade_flying.tscn`, `game_grenade_blast.tscn`, `game_grenade_props_canteen.tscn`.

| What | Shots |
|---|---|
| Idle | 01 / 02 (reload scene, f38) |
| Reload | 03/04 the lean (f56), 05/06 shell at the drum (f72), 07/08 shell in (f80), 09/10 finish, hand at the drum (f88), 11/12 finish, hand going left (f96), 13/14 end (f140). The 1x gun crops of f38, 56, 72, 80, 88, 96, 112 and 140 are in 37 / 38 |
| Firing | 15 / 16 (f38); 3x crops of the flash 39 / 40 |
| 190 bpm (+20 deg FOV) | 17 / 18 (f119) |
| Overdosed bright / dim | 19/20 (f100), 21/22 (f130) |
| Grenade close-up at the muzzle | 23 / 24 |
| Grenade in flight, close | 25 / 26 (paused 2 frames after the shot); 4x crops 35 / 36 |
| Grenade arc / flying / blast | 27/28 (f75), 29/30 (f102), 31/32 (f81) |
| Blast shoving props (canteen) | 33 / 34 (f221, 150 frames after the blast) |

## Review notes per criterion (self review, not a sign-off)

1. **The launcher in the hands is the artist's model, with its texture** (covered).
   - `model` points at the artist's GLB, the `q_gl` line is gone, and the entry has no `model_material` line.
   - In 02, 04-14, 16 and 18 the model has a scope rail, a thin barrel with a foregrip, a drum and a long stock, all in the texture's navy. The four flat greys and wood are gone.
   - **Colour fix: none needed.**
     - The GLB has one material (`guns_d`), an embedded PNG base-colour texture, metallic 0 and no base-colour factor.
     - It has no vertex colours (attributes POSITION, NORMAL, TEXCOORD_0), and `.glb.import` has an empty `import_script/path`.
     - On screen, the navy pixels of the gun in 02 average RGB (17, 22, 35). The texture's area-weighted mean is (45, 54, 67). Both are blue-dominant, with the screen at about 40% brightness. The crop includes the gun's shaded side.
2. **It sits where the old launcher sat** (mostly; judged at sheet size and in the 1x crops 37/38).
   - **Muzzle and angle:** the muzzle is at the same screen place and the barrel at the same slope (01/02).
   - **Size:**
     - The new gun is thinner: its barrel is about half as thick on screen as the old one.
     - It is longer toward the lower right, where the stock runs off the bottom-right corner of the frame. The old gun's rear was hidden there under the HUD bar.
   - **+20 deg FOV:** in 18 the whole gun shows, with nothing at the camera. The stock leaves the frame at the right edge without filling the view.
   - **Right hand:** the grip and the right hand are under the HUD bar in every frame, before and after, so "the right hand around the grip" was **not seen**. By the numbers the grip bottom is 1.8 cm higher than before, and `grip_*` is unchanged.
3. **Its reload lines up** (partly; judged in the crops 37/38).
   - **The lean (f56):**
     - It tilts the new gun with its drum toward the free hand, as before.
     - The stock goes deeper into the lower-right corner, without reaching the camera.
     - `reload_pose_*` was left unchanged because these frames show nothing to fix. The story asked to re-line it; I judged no change was needed, and Abdul should confirm.
   - **Shell at the drum and shell in (f72, f80):**
     - The free hand comes up under the front-left of the new drum (f72) and then lies over the drum's left side (f80).
     - In the before f72 a red shell shows in the hand. In the after f72 it does not show: it is hidden behind the hand or the gun at this angle. It was not checked in a closer crop.
   - **Finish (f88, f96):** the hand goes over the top of the drum and back to the left, as before. **End (f112, f140):** the same pose as idle.
   - **The drum cannot swing open.** The GLB has one node ("Grenade Launcher") with one mesh (`Cube.022`, one primitive, 1236 vertices). For a drum that turns or swings, the artist would have to export the drum as its own object, with its origin on the drum's axis (or on the hinge if it swings out), and the parts it swings on separate from the body. **Whether the artist will split it is not known.** That is a question for Abdul to put to the artist. Out of scope here.
4. **The grenade in flight is the artist's grenade** (covered for the model; in flight it is only a dot).
   - **In 24:** the GLB sits 1 cm ahead of the barrel, nose forward, and is a little narrower than the barrel tip.
     - Body: green, RGB (43, 68, 44) on screen.
     - Nose and base: brown-orange, RGB (131, 79, 45).
     - Overall mean (76, 74, 45), against the texture's area-weighted mean (77, 83, 46).
   - **Colour fix: none needed.** It has the same material setup as the launcher (`guns_d`, embedded PNG, metallic 0, no vertex colours, empty `import_script/path`).
   - **In flight (26, crop 36):** the grenade is a bright orange-yellow dot about 6 px across, lit by its blink light, so its shape cannot be judged in game. In the before crop (35) only the old red band shows, as a ring.
   - **Trail and launch puff:** both show in 26 and 28 (the smoke at the muzzle and the trail along the arc). The blink light is seen only as the lit dot.
   - **Not checked:** the blink rate and the spin.
5. **The arc and the blast are unchanged** (partly).
   - **Code and collision:** `grenade.gd`, the grenade data and the gun are unchanged. The flight casts a ray (`intersect_ray` in `Grenade._cast`), so the mesh change cannot change what it hits.
   - **Same frames:** the blasts land on the same frame before and after (frame 71 in props, frame 76 in blast and flying). 32 and 30 show the same explosion, and the same "+180" points on the same three enemies.
   - **Different blast points:**
     - Props: (0.297, 0, 3.521) before, (0.354, 0, 3.500) after.
     - Blast: (0.178, 0.092, 5.629) before, (0.155, 0.173, 5.724) after.
     - My reading: this is the launcher's 0.5 deg spread, randomised by `_rng` in `Gun._shot_direction`, plus the kick's random yaw. **Not confirmed:** I took no second before-run to show the same scatter without the change.
   - **Props:** they were shoved in both 33 and 34, and the tables ended in different places (different blast point, tumbling bodies).
   - **Not captured:** the self-blast heart effect (story 035) has no scene in this story.
6. **An Overdosed launcher still glows and pulses** (covered in stills).
   - 20 and 22 show the whole new model pink.
   - Bright-pink pixel counts in the gun area at f100 / f130 / f160: before 7471 / 792 / 7710, after 1896 / 123 / 2013. The dip and return are the same; the lower after counts come from the thinner gun.
   - **Not checked:** that the period matches the heart rate.
7. **Evidence and sign-off** (partly).
   - Before and after shots exist for idle, mid-reload (start, middle, end and the lean), a grenade in flight, Overdosed, firing, 190 bpm, the blast and the props.
   - Abdul's sign-off is open.
   - No automated test: tests are waived at `qa.level` minimal, and the change is data and scene only.

## Known gaps

- The right hand on the grip was never seen (under the HUD bar). The grip is 1.8 cm higher than the old one and `grip_*` was not moved.
- The grenade's model is judged only in the still close-up (24). In game it is a 6 px dot at 2 frames after the shot.
- The grenade body now **casts a shadow** (the GLB instance's default). The old primitives had `cast_shadow = 0`, and turning it off here would need editable children of the instance. No capture shows the shadow.
- The shell stand-in in the hand at f72/f80 was not seen after the change, and its new place on the drum rests on arithmetic.
- The blast-point difference before and after is explained by the spread, but that was not shown with a second before-run.
- The self-blast heart effect, coffee, cigarette, dive, bullets, slow motion and death were not captured. This story's criteria ask for idle, mid-reload, in flight and Overdosed.
- Feel in motion (kick, raise and lower, sway, the shell-by-shell reload) was not looked at. Those values are unchanged.
- The slot machine's launcher (`game_slot_grenade_launcher.tscn`, story 060) was not touched or captured.

**Scratch helpers** (in `.scratch/`, outside the repo): `glbinfo059.py`, `probe059.gd`, `edit059.py`, `capseq059.sh`, `run059.sh`, `sheet059.py`, `pick059.py`.

**Pre-edit copies:** `.scratch/viewmodel.pre059.tres`, `.scratch/gun_feel.pre059.tres`, `.scratch/grenade.pre059.tscn`.

## Sign-off

- [ ] Approved: launcher feel by hand (kick, raise and lower, sway, the shell-by-shell reload with the lean) (Approved by: (waiting on Abdul))
- [ ] Approved: look in hand (size, angle, grip, colour, flash on the muzzle, Overdose glow) (Approved by: (waiting on Abdul))
- [ ] Approved: the grenade in flight (the artist's model, nose first, blink light, trail, launch puff) (Approved by: (waiting on Abdul))
- [ ] Approved: launcher `model_scale` 0.5 (height match; longer at the rear by the stock, 7.6 cm nearer the camera) (Approved by: (waiting on Abdul))
- [ ] Approved: `model_rotation_degrees` kept at (0, 12, 0) for the old on-screen angle, against story 056 step 4's 0 (Approved by: (waiting on Abdul))
- [ ] Approved: placed by the muzzle and bore, so the grip bottom is 1.8 cm higher than the old one and `grip_*` is unchanged (Approved by: (waiting on Abdul))
- [ ] Approved: keys `Key_gl_r1`, `r5`, `r6`, `f1`, `f2`, `f3` moved by (+0.02, +0.02, +0.04) to the new drum (Approved by: (waiting on Abdul))
- [ ] Approved: the reload lean (`reload_pose_*`) left unchanged, though the story asked to re-line it (Approved by: (waiting on Abdul))
- [ ] Approved: grenade scale 0.5 (1.9 x 2.9 cm, was 4.8 x 9.4 cm; a dot in flight) (Approved by: (waiting on Abdul))
- [ ] Approved: the grenade body now casts a shadow (the old primitives did not) (Approved by: (waiting on Abdul))
- [ ] Approved: the drum still does not open; ask the artist whether he will split it (Approved by: (waiting on Abdul))
- [ ] Approved: 5 new capture scenes in `src/player/` and `src/run/` (Approved by: (waiting on Abdul))

Approved by: (waiting on Abdul)
