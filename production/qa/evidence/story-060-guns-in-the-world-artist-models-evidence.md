# Story 060: Guns in the world (slot machine, tossed gun, enemies' guns): visual and feel evidence

> **Story**: `production/epics/last-dose/story-060-guns-in-the-world-artist-models.md`
> **Type**: Visual/Feel
> **Captured**: 2026-12-15, Godot 4.7.2, windowed 1280x720 (Movie Maker, `.scratch/capture.sh`; per-frame shots in `.scratch/cap060/`, sheets by `.scratch/sheet060.py`)
> **Status**: slot machine, enemies and boss done (fix round 1 built the enemy guns with the coordinator's two decisions: wrapper scenes and a shared material); the tossed gun is left as a sign-off row. Nothing below is ticked.

## Files changed

| File | Change |
|---|---|
| `assets/data/economy/weapon_box.tres` | Seven `world_model`s point at the artist's GLBs (new ids `a_smg`, `a_sg`, `a_rev`, `a_ar`, `a_lmg`, `a_mk`, `a_gl`, no `uid=`); the eight old ext lines removed once unused (`11_msmg`, `12_msg`, `13_bot`, `q_rev`, `q_ar`, `q_lmg`, `q_mk`, `m_gl`); `world_material` dropped (SMG, shotgun); `world_rotation_degrees` dropped (SMG, launcher). |
| `src/weapons/held/enemy_pistol.tscn` (new) | Node3D root `EnemyPistol` at the palm; instance of `Pistol.glb` turned and offset onto the old `enemy_pistol.fbx` frame; Node3D `muzzle_tip` at the barrel end, +Z along the barrel. |
| `src/weapons/held/enemy_smg.tscn` (new) | The same for `SMG.glb` (root `EnemySMG`). |
| `src/weapons/held/enemy_shotgun.tscn` (new) | The same for `Shotgun.glb` (root `EnemyShotgun`). |
| `assets/art/materials/enemy_guns_a.tres` (new) | StandardMaterial3D modelled on `placeholders.tres`: `albedo_texture` = `res://assets/art/weapons/Pistol_sa_texture_pistol.png`, metallic 0, metallic_specular 0.5, roughness 1.0, `texture_filter` 0. |
| `assets/data/enemies/ranged_pistol.tres`, `ranged_smg.tres`, `ranged_shotgun.tres` | `prop_scene` -> the wrapper (new id `10_prop`; old `3_prop` FBX line removed); `hand_scale = 1.0` written out; `hand_position` and `hand_rotation_degrees` unchanged (see below). |
| `assets/data/enemies/visual_ranged.tres` | `prop_material` -> `enemy_guns_a.tres` (new id `9_guns`); `body_material` still `placeholders.tres`. |
| `assets/data/enemies/visual_boss.tres` | `held_prop_scene` -> `enemy_smg.tscn` (new id `10_gun`), `prop_material` -> `enemy_guns_a.tres` (new id `11_guns`); the now unused `7_prop` (enemy_smg.fbx) and `8_prop` (placeholders.tres) lines removed; `held_prop_scale = 1.0` written out; `held_prop_position` and `held_prop_rotation_degrees` unchanged. |
| `src/run/game_enemy_gun_{pistol,smg,shotgun,boss}.tscn` (new) | Capture scenes: `game_bullets_enemy.tscn` variants, enemy 4 m ahead (`enemy_distance` 4, angle 0), forced shot at age 100 (none for the boss: `BossEnemy` has no `fire_once`), no dodge, no pause. |

No GDScript, no import file, no other data changed. The old models on disk are untouched (story 063). Backups: `.scratch/*.pre060.tres`. `--headless --import` after each edit batch: exit 0, no ERROR lines (`.scratch/import060.log`, `.scratch/import060b.log`).

**Who else uses the two visuals (checked before changing `prop_material`):** `visual_ranged.tres` is used by `ranged_pistol/smg/shotgun.tres` and `ranged.tres`; `ranged.tres` has no gun and no prop (no `gun`/`prop` line), so nothing else held a prop that needed `placeholders.tres`. `visual_boss.tres` is used by `boss.tres` only; the boss plates use `plate_material`, untouched. The melee bat uses `visual_melee.tres`, untouched.

**Texture:** `Pistol_sa_texture_pistol.png` on disk has the same MD5 (c278fc97a5...) as the image embedded in Pistol.glb, SMG.glb and Shotgun.glb.

## Slot machine values (`weapon_box.tres`)

| Value | Before | After |
|---|---|---|
| `E_smg.world_model` | `enemy_smg.fbx` | `SMG.glb` |
| `E_smg.world_rotation_degrees` / `world_material` | (0, 0, -40) / `bot.tres` | **removed** / **removed** |
| `E_sg.world_model` / `world_material` | `enemy_shotgun.fbx` / `bot.tres` | `Shotgun.glb` / **removed** |
| `E_revolver`, `E_assault_rifle`, `E_lmg`, `E_marksman_rifle` `.world_model` | Quaternius `Revolver_3`, `AssaultRifle2_1`, `Bullpup_2`, `SniperRifle_4` | `Revolver.glb`, `Assault_Rifle.glb`, `Machine_gun.glb`, `Marksman.glb` |
| `E_grenade_launcher.world_model` / `world_rotation_degrees` | Poly Pizza `Grenade_Launcher.glb` / (0, 180, 0) | `assets/art/weapons/Grenade_Launcher.glb` / **removed** |
| `world_length` (all seven) | 0.65 | 0.65 |

`WeaponBox.build_model_pivot` centres a model on its mesh bounds, scales its longest side to `world_length` and lays it along X; the reel icons render the same pivot as a flat silhouette. All seven GLBs are longest along Z (glTF faces +Z: the muzzle is at +Z), so one lay turns them all the same way, side-on and upright. No FBX turn or scale is hard-coded in the box.

## Enemy gun values

| Value | Before | After |
|---|---|---|
| `ranged_pistol` `prop_scene` | `enemy_pistol.fbx` | `src/weapons/held/enemy_pistol.tscn` |
| `ranged_smg` `prop_scene` | `enemy_smg.fbx` | `src/weapons/held/enemy_smg.tscn` |
| `ranged_shotgun` `prop_scene` | `enemy_shotgun.fbx` | `src/weapons/held/enemy_shotgun.tscn` |
| `visual_boss` `held_prop_scene` | `enemy_smg.fbx` | `src/weapons/held/enemy_smg.tscn` |
| `hand_scale` (three ranged) / `held_prop_scale` (boss) | 1.0 (default, unset) | 1.0 (written): the GLBs at true size |
| `hand_position`, `hand_rotation_degrees`, `held_prop_position`, `held_prop_rotation_degrees` | unchanged | unchanged: the wrapper puts the GLB in the old FBX's palm frame |
| `prop_material` (`visual_ranged`, `visual_boss`) | `placeholders.tres` | `enemy_guns_a.tres` |
| `prop_position`, `prop_scale`, `prop_color`, `prop_box_size` | unchanged | unchanged: only used by `ranged_enemy.gd`'s no-visual fallback; not observed |

Wrapper transforms (wrapper root = palm, the old FBX root frame):

| Wrapper | GLB `position` | GLB `quaternion` | `muzzle_tip` `position` (same quaternion) | Palm in GLB space |
|---|---|---|---|---|
| `enemy_pistol.tscn` | (-0.00029, 0.00164, -0.01962) | (0.55672, -0.21814, -0.29066, 0.74699) | (-0.06920, -0.07290, 0.07080) | (0.001, 0.019, 0.007): top front of the grip |
| `enemy_smg.tscn` | (-0.02768, -0.03477, 0.01567) | (0.51951, -0.28268, -0.28639, 0.75378) | (-0.14230, -0.12370, 0.11670) | (-0.009, -0.001, -0.046): the rear grip |
| `enemy_shotgun.tscn` | (-0.01753, -0.04609, 0.04515) | (0.21186, -0.17663, -0.27444, 0.92120) | (-0.26542, -0.18970, 0.57915) | (-0.022, 0.021, -0.060): the grip behind the trigger |

## How the numbers were found

- `.scratch/probe060.gd` dumped the mesh points and the `*_tip` node of each old `enemy_*.fbx` and each GLB (`.scratch/pts060.json`). `.scratch/fit060.py` found each old prop's barrel axis (longest principal axis, signed toward its `*_tip`) and up axis (second axis, sign chosen by the better shape match), mapped the GLB onto them (GLB +Z = barrel, +Y = up) at true size, and slid it by nearest-point matching onto the old prop. The palm (wrapper origin) then lands on the GLB's grip: pistol and SMG as fitted; the shotgun fit put the palm in the stock (GLB z -0.105), so it was moved 4.5 cm forward onto the grip (z -0.060) by hand.
- Shape match (mean nearest-point distance, old vs new): pistol 15.8 mm, SMG 7.1 mm, shotgun 37.5 mm (the artist's shotgun is 0.84 m long, the old one 0.69 m; true size kept).
- `muzzle_tip` sits at the GLB's barrel end (front face, mean height of the front 1 cm) with the GLB's own turn, so its +Z runs along the barrel: `EnemyPoseModifier` aims the barrel by the muzzle node's +Z (old tips: z along the barrel, dot 0.97-1.0).
- Old prop lengths vs GLB: pistol 0.167 / 0.163 m, SMG 0.202 / 0.214 m, shotgun 0.694 / 0.841 m, so true size (`hand_scale` 1.0) keeps the pistol and SMG at the old size.

## Screenshots

`production/qa/evidence/story-060-guns-in-the-world-artist-models/` (odd = before, even = after):

| Shot | What |
|---|---|
| `01-box-offer-sheet-before.png` / `02-box-offer-sheet-after.png` | The offered model of each of the seven guns over the machine (forced views, see below). |
| `03-box-rolling-before.png` / `04-box-rolling-after.png` | The reels mid-spin (`src/run/game_box_rolling.tscn`). |
| `05-gun-toss.png` | The tossed gun on the floor (`src/run/game_gun_toss.tscn`, 120 frames); after stories 056-059, nothing changed here. |
| `07-enemy-flash-before.png` / `08-enemy-flash-after.png` | Pistol, SMG, shotgun at the forced shot (movie frame 101) and the boss (frame 130), `src/run/game_enemy_gun_*.tscn`. |
| `09-enemy-closeups-before.png` / `10-enemy-closeups-after-pistol-smg.png`, `12-enemy-closeups-after-shotgun-boss.png` | Each enemy pinned 1.8 m in front of the camera, turned 35 deg, through its own idle/run/aim/attack (`.scratch/pin060_*.tscn`, frames 45, 75, 105, 135 after; 75 and 105 before). 11 is not used: 09 is the before for both. |

**Forced offer shots:** `.scratch/box_cap060.gd` (a copy of `box_capture.gd` with `want_gun`) lands a real roll, then calls `box._show_model(want_gun)`, raises `cycle_slot` to `float_height`, sets its turn to 0 and labels it "<GUN> (forced)", because the seed probe does not always match the box's own pull and a graded win holds the model back. The column and tint colour are the real landing's, not that gun's tier.

**Pinned close-ups:** `.scratch/enemy_pin060.gd` spawns the enemy with `spawner.spawn_enemy` and sets its position and yaw every physics frame after the AI (priority 1000); the AI, animation, aim and firing run as normal. The before close-ups used the five `.scratch/*.pre060.tres` copied in and the edited files copied back afterwards; each restore byte-checked with `cmp` (`.scratch/run060.log`).

Every capture log ends with `ERROR: N resources still in use at exit` (Movie Maker quit leak, before and after alike). No `SCRIPT ERROR` lines.

## Review notes per criterion (self review, not a sign-off)

1. **Slot machine offers the artist's guns: done, seen (02, `.scratch/cap060/offer_zoom.png`).** All seven are the artist's guns, side-on, upright, muzzles one way, the same 0.65 m as before, the texture showing under the box's tier tint (`gun_tint_alpha` 0.3, unchanged): the SMG's and revolver's wooden grips, the rifle's orange handguard. The SMG's dark body has little contrast on the tan column (so had the old SMG, 01).
2. **Reel icons: partly checked (04, `.scratch/cap060/reels_zoom.png`).** The icons are the new silhouettes; the revolver and SMG are clearly apart; the assault rifle, LMG and marksman rifle are thinner than the old chunky icons and only told apart at 3x by the scope, the LMG's box and the AR's magazine. The shotgun and launcher icons are not clearly identified in that one frame, and every gun in every tier colour was not captured. Knobs if too thin: `icon_ortho_height` (0.4) or a longer `world_length` on the long guns; neither changed.
3. **Tossed gun: left for sign-off.** 05 shows the artist's SMG lying on the floor. Not checked: the tumble (one frame) and true size: `gun_toss.gd` copies the held model with its global scale, which includes `viewmodel.tres` `Gun_smg.model_scale = 1.6`, so it is probably larger than the GLB's 0.215 m. Same code as before (stories 025/039).
4. **Ranged enemies hold the artist's guns: done, checked at sheet size, not zoomed (10, 12; before: 09).** The enemies were pinned 1.8 m away.
   - Pistol and SMG: the gun stays in the right hand in every frame from 45 to 135, mostly in run poses; the pistol enemy holds it at chest height at 135.
   - Shotgun: held by the stock and grip in the right hand, with the barrel across the front of the body (75, 105) or hanging along the leg while running (45, 135).
   - At this size I saw no gun floating off a hand or passing through a torso.
   - The shotgun's wooden stock and pump show, so the shared material carries the texture.
   - Compared with before (09), the pistol and SMG sit where the old ones did; the shotgun is longer.
   - Not checked: the frames are dark and small and I did not zoom into the hands. No frame clearly shows the aim pose, as opposed to running or firing, so the fit while aiming is Abdul's call.
5. **The boss holds the artist's SMG: done, checked at sheet size, not zoomed (12; before: 09).** The SMG hangs in the boss's right hand at 45, 75 and 105. At 135 the boss fires, and the flash is at the gun. It uses the same wrapper and hand values as the SMG enemy.
6. **Muzzle flashes and bullets start at the new muzzles: done by log, flash seen.** The forced shot's start point (`CAPTURE enemy shot from`) before -> after: pistol (0.299, 0.965, 7.317) -> (0.306, 0.974, 7.341); SMG (0.462, 0.791, 7.258) -> (0.473, 0.782, 7.267); shotgun (0.787, 1.391, 3.616) -> (0.676, 1.421, 3.557). These are hand-height muzzle points, not the eyes (`eye_height` 1.5 m), so `has_muzzle()` finds `muzzle_tip` and the bullet starts there; the shotgun's moved with its longer barrel. 08 shows the flash sphere at the pistol and SMG enemies' gun hand, where it was before (07). The flash is drawn at `muzzle_flash_size` 0.22 m, larger than the guns, so it covers the muzzle in those frames. The shotgun enemy had its back to the camera at the shot.
7. **Evidence:** as listed above.

## Known gaps

- The tossed gun's size (criterion 3) and the icons in every tier colour (criterion 2) are not checked; both are sign-off rows.
- The fallback placement (`prop_position`, `prop_scale`, `prop_rotation_degrees`) applies only when an enemy has no visual; with a wrapper it would show the GLB in the palm frame, as the old FBX did. Not observed.
- The `src/run/game_enemy_gun_*.tscn` scenes show the enemies running (at 4 m they are inside their band and move off), so the close-ups come from the scratch pinned scenes.

## Sign-off

| Item | Approved |
|---|---|
| Slot machine: offered models look right (02) | [ ] Approved by: (waiting on Abdul) |
| Reel icons: every gun told apart at a glance, in each tier colour (04; long guns thinner than before) | [ ] Approved by: (waiting on Abdul) |
| Tossed gun: artist's model, true size, tumble and landing (05; size not confirmed) | [ ] Approved by: (waiting on Abdul) |
| Pistol enemy gun fit (10) | [ ] Approved by: (waiting on Abdul) |
| SMG enemy gun fit (10) | [ ] Approved by: (waiting on Abdul) |
| Shotgun enemy gun fit (12) | [ ] Approved by: (waiting on Abdul) |
| Boss SMG fit (12) | [ ] Approved by: (waiting on Abdul) |
| Muzzle flash and bullet start at the new muzzles (08, log) | [ ] Approved by: (waiting on Abdul) |
| New file `src/weapons/held/enemy_pistol.tscn` | [ ] Approved by: (waiting on Abdul) |
| New file `src/weapons/held/enemy_smg.tscn` | [ ] Approved by: (waiting on Abdul) |
| New file `src/weapons/held/enemy_shotgun.tscn` | [ ] Approved by: (waiting on Abdul) |
| New file `assets/art/materials/enemy_guns_a.tres` (and `prop_material` on both visuals) | [ ] Approved by: (waiting on Abdul) |
| New capture scenes `src/run/game_enemy_gun_{pistol,smg,shotgun,boss}.tscn` | [ ] Approved by: (waiting on Abdul) |
| Departure: `E_smg.world_rotation_degrees` (0,0,-40) dropped | [ ] Approved by: (waiting on Abdul) |
| Departure: `E_grenade_launcher.world_rotation_degrees` (0,180,0) dropped | [ ] Approved by: (waiting on Abdul) |
| Departure: `world_length` 0.65 kept for all seven (compact guns at rifle length, as before) | [ ] Approved by: (waiting on Abdul) |
| Departure: enemy guns at true size (`hand_scale`/`held_prop_scale` 1.0); the artist's shotgun is 0.84 m vs the old 0.69 m | [ ] Approved by: (waiting on Abdul) |
| Departure: shotgun palm moved 4.5 cm forward of the shape fit, by hand | [ ] Approved by: (waiting on Abdul) |
| Departure: `hand_position`/`hand_rotation_degrees` and the boss's `held_prop_*` placement left as they were (the fit lives in the wrappers) | [ ] Approved by: (waiting on Abdul) |
| Departure: offer shots and enemy close-ups are forced/pinned scratch views | [ ] Approved by: (waiting on Abdul) |
