# Story 058: Revolver, assault rifle, LMG and marksman rifle, the artist's models in first person: visual and feel evidence

> **Story**: `production/epics/last-dose/story-058-box-guns-artist-models.md`
> **Type**: Visual/Feel
> **Captured**: 2026-12-15, Godot 4.7.2, windowed 1280x720 (Movie Maker; every frame kept in `.scratch/seq058/<tag>/` by `.scratch/capseq058.sh`, the named frames copied here by `.scratch/pick058.py`)
> **Status**: captured and self-reviewed at review-sheet size; feel sign-off waiting on Abdul (nothing below is ticked)

Change made: `Gun_revolver`, `Gun_assault_rifle`, `Gun_lmg` and `Gun_marksman_rifle` in `assets/data/viewmodel/viewmodel.tres` now show `Revolver.glb`, `Assault_Rifle.glb`, `Machine_gun.glb` and `Marksman.glb`. The four Quaternius ext lines (`q_rev`, `q_ar`, `q_lmg`, `q_mk`) were replaced by new ids with no `uid=`; nothing in the file uses the old ids any more. None of the four entries had a `model_material` line. Four reload keys moved and two `muzzle_offset` values in `assets/data/weapons/gun_feel.tres` moved (below). No script, no import file, no other gun. The Quaternius files on disk are untouched.

| Value | Before | After |
|---|---|---|
| `Gun_revolver.model` | `Revolver_3.fbx` (`q_rev`) | `Revolver.glb` (`16_revolver_glb`) |
| `Gun_assault_rifle.model` | `AssaultRifle2_1.fbx` (`q_ar`) | `Assault_Rifle.glb` (`17_ar_glb`) |
| `Gun_lmg.model` | `Bullpup_2.fbx` (`q_lmg`) | `Machine_gun.glb` (`18_lmg_glb`) |
| `Gun_marksman_rifle.model` | `SniperRifle_4.fbx` (`q_mk`) | `Marksman.glb` (`19_marksman_glb`) |
| `model_fix_degrees` / `model_rotation_degrees` (all four) | (0, 90, 0) / (0, 0, 0) | (0, 180, 0) / (0, 0, 0) |
| `Gun_revolver.model_scale` / `model_offset` | 0.17 / (0, -0.0121, -0.0085) | **1.4** / (0, 0.0122, -0.03) |
| `Gun_assault_rifle.model_scale` / `model_offset` | 0.16 / (0.002, -0.0391, -0.0092) | **1.03** / (0, -0.008, -0.02) |
| `Gun_lmg.model_scale` / `model_offset` | 0.15 / (0.002, -0.0223, 0.0145) | **0.65** / (0, 0.0323, -0.0126) |
| `Gun_marksman_rifle.model_scale` / `model_offset` | 0.13 / (0, -0.0074, 0.0465) | **0.85** / (0, -0.037, 0.0208) |
| Revolver shell key `REV_33` (t 0.8) `position.z` | 0.014 | **0.001** (1.3 cm forward, onto the new cylinder's rear face) |
| LMG magazine keys `LMG_20`, `LMG_21`, `LMG_22` (t 0.42, 0.50, 0.56) `position.z` | 0.198 | **-0.016** (21.4 cm forward: the old bullpup's magazine was behind the grip, the new ammo box is ahead of it) |
| `gun_feel.tres` revolver `muzzle_offset` | (0, 0.073, -0.31) | **(0, 0.073, -0.238)** |
| `gun_feel.tres` LMG `muzzle_offset` | (0.002, 0.096, -0.393) | **(0.002, 0.096, -0.427)** |
| `hold_position`, `grip_*`, `magazine_*`, `shell_*`, other keys, kick/raise/sway values, AR and marksman `muzzle_offset` | unchanged | unchanged |

The keys that moved are used by these guns only (`REV_*`, `LMG_*`). The shared keys (`Key_15`-`Key_19`, `Key_23`-`Key_28` with the SMG; `Key_31`, `Key_32`, `Key_39` with the shotgun) were not touched.

## How the numbers were found

All in gun-pivot space (`.scratch/probe057.gd` for the boxes and the stand-in centres per key, `.scratch/glbprof057.py` for each GLB's side profile with its texture colour). Old boxes are the Quaternius models as mounted before this story.

| Gun | Old box (w x h x l, m) | GLB at true size | Length / height ratio | Chosen | After box |
|---|---|---|---|---|---|
| Revolver | 0.050 x 0.167 x 0.338 (front -0.310, grip bottom -0.069, rear 0.028) | 0.031 x 0.120 x 0.205 | 1.65 / 1.39 | 1.4 | 0.044 x 0.169 x 0.287 (front -0.238, bottom -0.069, rear 0.049) |
| Assault rifle | 0.054 x 0.286 x 0.827 (front -0.587, lowest -0.154 at its long magazine, rear 0.240) | 0.058 x 0.205 x 0.803 | 1.03 / 1.40 | 1.03 | 0.060 x 0.211 x 0.827 (front -0.583, bottom -0.091, rear 0.244) |
| LMG | 0.048 x 0.227 x 0.564 (front -0.394, grip bottom -0.085, rear 0.171) | 0.121 x 0.204 x 0.979 | 0.58 / 1.11 | 0.65 | 0.078 x 0.133 x 0.636 (front -0.427, bottom 0.002, rear 0.210) |
| Marksman | 0.059 x 0.174 x 0.824 (front -0.598, lowest -0.100 at the stock butt, rear 0.226) | 0.052 x 0.208 x 0.946 | 0.87 / 0.84 | 0.85 | 0.044 x 0.177 x 0.804 (front -0.598, bottom -0.068, rear 0.206) |

Where this departs from story 056's step 6 (grip bottom on the old bottom, muzzle on the old muzzle):
- **Revolver: grip first, muzzle moved.** The new revolver's barrel is much shorter for its height than the old one (length ratio 1.65, height 1.39). Putting its muzzle on the old muzzle at 1.4 would have put the grip about 7.8 cm ahead of the hand. So the grip bottom sits on the old grip bottom (y -0.069, z about 0 to 0.04), and the muzzle lands 7.2 cm further back, at z -0.238. The flash point (`muzzle_offset`) moved with it. 1.4 is the height match, and the pistol's scale too.
- **Assault rifle and marksman: bore line and muzzle.** Their old lowest points were a long magazine (AR) and the stock butt (marksman), not the grip, so the new models were placed with the bore on the old `muzzle_offset` (y 0.063 and 0.0195) and the muzzle on the old muzzle z. The new tips are within 3.6 mm (AR) and 0 mm (marksman) of `muzzle_offset`, so `gun_feel.tres` was left alone for them. The marksman's 0.85 is just under its length ratio, so it is no longer than before. The AR's 1.03 keeps its old length.
- **LMG: no box fits.** The old model was a short, tall bullpup (length ratio 0.58, height ratio 1.11). Scale 0.65 keeps the new gun far smaller in side area than the old one (0.636 x 0.133 m against 0.564 x 0.227 m). It puts the bore on the old bore height (y 0.096) and the grip near the old grip z. The muzzle ends 3.4 cm deeper than before (z -0.427), and `muzzle_offset.z` moved with it. At 0.58 the gun would have been 0.12 m tall and thin next to the hand.

## Screenshots

Odd numbers are before (old models, taken before any edit), even are after; each pair is the same scene and the same frame. Files are in `story-058-box-guns-artist-models/`; the `.log` next to each shot is its run log. Every run log ends with "N resources still in use at exit", before and after alike, from Movie Maker's quit. All 16 capture scenes are new in this story (the existing `test_range_gun_*.tscn` were not changed):
- `src/player/test_range_{revolver,assault_rifle,lmg,marksman}_reload.tscn`: reload at frame 40, heart rate held at 100 bpm.
- `src/player/test_range_{revolver,assault_rifle,lmg,marksman}_fire.tscn`: fires at frame 36, flash held 8 frames.
- `src/player/test_range_{revolver,assault_rifle,lmg,marksman}_hr190.tscn`: heart rate held at 190 bpm.
- `src/run/game_overdose_{revolver,assault_rifle,lmg,marksman}.tscn`: `overdose_capture.gd` with the gun set.

The LMG reload lasts 5.5 s, longer than the first before-run, so the LMG's before reload shots (43-51) come from a second run of 410 frames (`b2_lmg_reload`). For that run, the pre-edit `viewmodel.tres` and `gun_feel.tres` were copied back in and then restored; `cmp` confirmed the restore.

| Gun | Idle | Reload | Firing | 190 bpm (+20 deg) | Overdosed bright / dim |
|---|---|---|---|---|---|
| Revolver | 01 / 02 (reload scene, f38) | 03/04 shell from the pouch (f58), 05/06 shell at the cylinder (f66), 07/08 shell in (f70), 09/10 finish, hand on the gun (f86), 11/12 end (f110) | 13 / 14 (f38) | 15 / 16 (f119) | 17/18 (f100), 19/20 (f130) |
| Assault rifle | 21 / 22 | 23/24 start (f64), 25/26 magazine at the well (f106), 27/28 hand under the gun (f128), 29/30 hand at the bolt (f152), 31/32 end (f200) | 33 / 34 | 35 / 36 | 37/38, 39/40 |
| LMG | 41 / 42 | 43/44 start (f100), 45/46 magazine at the box (f205), 47/48 magazine in (f225), 49/50 hand at the bolt (f300), 51/52 end (f405) | 53 / 54 | 55 / 56 | 57/58, 59/60 |
| Marksman | 61 / 62 | 63/64 start (f80), 65/66 magazine at the well (f118), 67/68 magazine in (f127), 69/70 hand at the bolt (f175), 71/72 end (f230) | 73 / 74 | 75 / 76 | 77/78, 79/80 |
| All four | 81 (before) / 82 (after): `NN-<side>-four-guns-contact-sheet.png`, the four idle shots side by side | | | | |

Reload frames were chosen from the key times (60 fps, reload from frame 40; the revolver loads one round, 0.55 s, then the 0.5 s finish) and checked on a contact sheet of the whole before run. They were not tuned per frame.

## Review notes per criterion (self review, not a sign-off)

These were judged on before/after review sheets at 35% size (`.scratch/seq058/review_<gun>.png`) and one 60% idle crop sheet. No 3x close-up crop was made in this story (see Known gaps).

1. **All four are the artist's models** (covered, with one exception outside this story).
   - `model` points at the four GLBs. No `model_material` line exists on these entries, and the four `q_*` ext lines are gone. Shots 02, 22, 42, 62 and 82.
   - **Exception:** `Gun_grenade_launcher` still uses `q_gl` (`quaternius_poly_pizza/Grenade_Launcher.glb`). That is story 059's gun and was not touched here, so "no viewmodel entry uses a Quaternius model" is not yet true for the whole file.
   - **Colour fix: none needed.** Each GLB has one material (`guns_b` for the revolver and LMG, `guns_c` for the AR and marksman) with an embedded PNG base-colour texture and metallic 0. There are no vertex colours (attributes: POSITION, NORMAL, TEXCOORD_0) and no base-colour factor, the same setup as the pistol, SMG and shotgun. Each `.glb.import` has an empty `import_script/path`.
   - **On screen** the after shots show the texture's colours: navy bodies, a brown-red grip on the revolver, a brown-red handguard on the AR and a green ammo box on the LMG. The LMG's green pixels measure RGB (17, 34, 20) against the texture's (36, 71, 42), the same hue at about half brightness under the test-range light.
   - **Not clean:** the navy measure also takes in the dark sky (the crop reaches it) and the warm one takes in the brown arms, so those two numbers are left out here.
2. **Each sits where its old model sat** (mostly; judged at sheet size).
   - **Place, angle and size:** in 01/02, 21/22, 41/42, 61/62 and the contact sheets 81/82, each new gun points the same way from the same place. The revolver, AR and marksman are about the old size.
   - **LMG:** visibly slimmer and less tall than the old bullpup. Its thin tube stock reaches toward the lower right, and its barrel reaches a little deeper toward the crosshair (3.4 cm). It does not cover more of the screen than the old one.
   - **+20 deg FOV:** at 190 bpm (16, 36, 56, 76), all four guns show whole, with nothing at the camera.
   - **Right hand:** the right glove sits under each gun as before. The revolver's brown grip shows above the glove (02). For the long guns the lower grip is behind the HUD bar, so "hand around the grip" is not seen in detail.
   - **Short grips:** the new models' pistol grips are short (the AR's reaches about 4.5 cm below the receiver, the old one 12 cm). The hand's `grip_position` was not moved.
3. **Each reload lines up** (partly; numbers plus sheet-size stills).
   - **Revolver:** the new cylinder's rear face is at about z -0.071, and its sides at x ±0.022. Before the move, the shell's front end at t 0.8 stopped 1.3 cm short of that face. After `REV_33` moved, the probe gives the shell centre at (-0.045, 0.003, -0.056), front end at about z -0.071, 2.3 cm left of the cylinder's side, as it was with the old model. In 05-08 the free hand and the red shell come up to the left of the cylinder in both, at the same place on screen. The shell going into the cylinder was not checked in a close-up.
   - **Assault rifle:** the new magazine well is at z about -0.11 to -0.18 (centre -0.142). The stand-in's centre at the insert is z -0.155, 1.3 cm off, so no key moved. The insert itself is under the HUD bar in 25/26, before and after. The hand under the gun (27/28), at the bolt (29/30) and the end (31/32) are at the same place.
   - **LMG:** the old bullpup's magazine was behind the grip (stand-in centre at z 0.112). The new ammo box hangs under and beside the receiver ahead of the grip, at z about -0.07 to -0.13 (centre -0.102), bottom y 0.025, ±3.9 cm wide. `LMG_20`-`LMG_22` moved 21.4 cm forward, so the stand-in's centre is now at z -0.102 for t 0.42 to 0.56, under the box.
     - **Not seen:** at 45-48 the free hand and the stand-in are not visible above the HUD bar (before or after), so the stand-in meeting the box is shown by the probe numbers only.
     - **Seen:** the hand at the bolt (49/50) reaches the left of the receiver.
     - **Left as it was:** the stand-in's size (`magazine_size` 0.1 x 0.018 x 0.045) is a thin magazine, not a box; it was not changed.
   - **Marksman:** the new magazine is at z about -0.06 to -0.115 (centre -0.087). The stand-in's centre at the insert is -0.098, 1.1 cm off, so no key moved. The insert (65-68) is low on screen, with the hand partly behind the gun; the bolt (69/70) and the end (71/72) are at the same place.
4. **Firing still feels the same** (partly).
   - **Feel values:** no kick, recoil, raise, sway or settle value changed.
   - **Flash:** in 14, 34, 54 and 74 the flash sits at the new muzzle. For the revolver and the LMG, it is there only because their `muzzle_offset` moved; in 13/14 the before flash is far above the after one.
   - **Bullets:** no bullet scene was captured in this story. The tracer starts at `muzzle_offset` by code, so it follows the flash, but no still shows it.
   - **Not checked:** kick, full-auto and sway in motion. That is Abdul's feel check.
5. **An Overdosed gun still glows** (covered in stills). 18/20, 38/40, 58/60 and 78/80 show the whole new model pink. The count of bright-pink pixels in the gun area drops at frame 130 and comes back at 160, before and after alike:

   | Gun | Before (f100 / f130 / f160) | After (f100 / f130 / f160) |
   |---|---|---|
   | Revolver | 7929 / 1440 / 7995 | 7403 / 57 / 7422 |
   | AR | 26481 / 204 / 26782 | 18033 / 102 / 18535 |
   | LMG | 34238 / 675 / 34698 | 17229 / 149 / 17751 |
   | Marksman | 13886 / 1235 / 13974 | 15305 / 126 / 15413 |

   I did not check that the period matches the heart rate.
6. **Each reads as itself and the four can be told apart** (covered by eye, 82). They differ in outline:
   - **Revolver:** a short handgun with a brown grip.
   - **Assault rifle:** a long rifle with a brown-red handguard.
   - **LMG:** a bulky receiver with a green ammo box and a thin tube stock.
   - **Marksman:** a long, thin rifle with a large scope.
7. **Evidence and sign-off** (partly). Before and after shots of each gun exist for idle, mid-reload, firing and Overdosed, plus 190 bpm and the contact sheets. Abdul's sign-off is open. No automated test: tests are waived at `qa.level` minimal and the change is data only.

## Known gaps

- No 3x close-up crops were made: the hand on each grip, the revolver's shell at the cylinder, and the flash against the muzzle were judged at review-sheet size only.
- The LMG's and AR's magazine stand-ins are never seen at the new box or well (under the HUD bar); those rest on the probe numbers. The LMG stand-in is still a thin magazine, not a box.
- The grenade launcher still uses a Quaternius model (`q_gl`); story 059.
- The new long guns' grips are short. The right hand was not re-posed (`grip_*` unchanged) and is mostly under the HUD bar.
- Scales: revolver 1.4, AR 1.03, LMG 0.65, marksman 0.85 of the GLBs' true sizes.
- Bullets, coffee, cigarette, dive, slow motion and death (story 056 step 10) were not captured for these four; this story's criteria ask for idle, mid-reload, firing and Overdosed.
- Feel in motion (kick, the LMG's sustained fire, the marksman's big kick, sway, raise and lower) was not looked at; data unchanged.
- The firing scenes let the heart drift (78 bpm), and the reload scenes hold 100 bpm.
- The weapon box, the slot machine's guns (story 060), the HUD icons and the enemies were not touched.

Scratch helpers (outside the repo, in `.scratch/`): `capseq058.sh`, `pick058.sh`, `before058.sh`, `after058.sh`, `setguns058.py`, `pick058.py`, `sheet058.py`, plus 057's `probe057.gd` and `glbprof057.py`. Pre-edit copies: `.scratch/viewmodel.pre058.tres`, `.scratch/gun_feel.pre058.tres`.

## Sign-off

- [ ] Approved: revolver feel by hand (big kick, raise and lower, sway, round-by-round reload) (Approved by: (waiting on Abdul))
- [ ] Approved: assault rifle feel by hand (full-auto kick, sway, magazine reload) (Approved by: (waiting on Abdul))
- [ ] Approved: LMG feel by hand (sustained fire, heavy sway, the long reload) (Approved by: (waiting on Abdul))
- [ ] Approved: marksman rifle feel by hand (big kick, sway, magazine reload) (Approved by: (waiting on Abdul))
- [ ] Approved: look in hand for all four (size, grip, colour, flash position, Overdose glow, telling the four apart) (Approved by: (waiting on Abdul))
- [ ] Approved: revolver model scale 1.4, placed by the grip rather than the muzzle (barrel 7.2 cm shorter on screen) (Approved by: (waiting on Abdul))
- [ ] Approved: assault rifle model scale 1.03 (Approved by: (waiting on Abdul))
- [ ] Approved: LMG model scale 0.65 (no old-box match exists; slimmer than the old bullpup, muzzle 3.4 cm deeper) (Approved by: (waiting on Abdul))
- [ ] Approved: marksman rifle model scale 0.85 (Approved by: (waiting on Abdul))
- [ ] Approved: revolver shell key `REV_33` z 0.014 to 0.001 (Approved by: (waiting on Abdul))
- [ ] Approved: LMG magazine keys `LMG_20`-`LMG_22` z 0.198 to -0.016 (magazine moved from behind the grip to the ammo box ahead of it) (Approved by: (waiting on Abdul))
- [ ] Approved: revolver `muzzle_offset` z -0.31 to -0.238 in `gun_feel.tres` (Approved by: (waiting on Abdul))
- [ ] Approved: LMG `muzzle_offset` z -0.393 to -0.427 in `gun_feel.tres` (Approved by: (waiting on Abdul))
- [ ] Approved: 16 new capture scenes in `src/player/` and `src/run/` instead of retuning `test_range_gun_*.tscn` (Approved by: (waiting on Abdul))

Approved by: (waiting on Abdul)
