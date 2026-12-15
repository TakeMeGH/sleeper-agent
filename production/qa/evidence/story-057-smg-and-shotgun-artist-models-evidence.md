# Story 057: SMG and shotgun, the artist's models in first person: visual and feel evidence

> **Story**: `production/epics/last-dose/story-057-smg-and-shotgun-artist-models.md`
> **Type**: Visual/Feel
> **Captured**: 2026-12-15, Godot 4.7.2, windowed 1280x720 (Movie Maker; every frame kept in a scratch folder by `capseq.sh.txt`, the named frames copied here)
> **Status**: captured and self-reviewed; feel sign-off waiting on Abdul (nothing below is ticked)

Change made: `Gun_smg` and `Gun_shotgun` in `assets/data/viewmodel/viewmodel.tres` now show `SMG.glb` and `Shotgun.glb`; both `bot.tres` overrides are gone, and with them the `bot.tres` ext_resource line (id `20_bot`), which nothing else in the file used. Four reload keys of these two guns moved (below). No script, no other gun, no import file and no `gun_feel.tres` change (`cmp` against the pre-edit copy: identical).

| Value | Before | After |
|---|---|---|
| `Gun_smg.model` | `enemy_smg.fbx` (`11_smg`) | `SMG.glb` (new ext id `11_smg_glb`, no uid written) |
| `Gun_shotgun.model` | `enemy_shotgun.fbx` (`12_shotgun`) | `Shotgun.glb` (new ext id `12_shotgun_glb`, no uid written) |
| `model_material` (both) | `bot.tres` | removed; `20_bot` ext line removed |
| `Gun_smg.model_fix_degrees` / `model_rotation_degrees` | (unset: default fbx turn) / (72.62, 18.19, -30.42) | (0, 180, 0) / (0, 0, 0) |
| `Gun_smg.model_scale` / `model_offset` | 1.66 / (0.016, -0.012, 0.057) | **1.6** / (0, -0.017, -0.003) |
| `Gun_shotgun.model_fix_degrees` / `model_rotation_degrees` | (unset) / (32.61, 15.64, -26.52) | (0, 180, 0) / (0, 0, 0) |
| `Gun_shotgun.model_scale` / `model_offset` | 0.91 / (0.02, -0.002, 0.049) | **0.74** / (0, -0.003, -0.009) |
| SMG magazine keys `Key_20`, `Key_21`, `Key_22` (t 0.42, 0.50, 0.56) `position.z` | -0.077 | **-0.022** (5.5 cm back, onto the new well) |
| Shotgun shell key `Key_33` (t 0.8) `position` | (-0.025, -0.135, 0.026) | **(-0.025, -0.097, -0.045)** (7.1 cm forward, 3.8 cm up, onto the new loading port) |
| `hold_position`, `grip_*`, `magazine_*`, `shell_*`, other keys, kick/raise values, `muzzle_offset` | unchanged | unchanged |

How the numbers were found (steps 4-6 of story 056), all in gun-pivot space (`probe057.gd.txt`, `glbprof057.py.txt`):
- Old SMG box 0.062 x 0.202 x 0.333 m (front z -0.279, bottom y -0.086); SMG.glb at true size 0.037 x 0.123 x 0.215 m. Length gives 1.55 and height 1.64; 1.6 is between them. Offsets put the muzzle on the SMG's `muzzle_offset.z` (-0.273) and the grip bottom on the old bottom: after, front z -0.2728, bottom y -0.086, box 0.059 x 0.197 x 0.343 m.
- Old shotgun box 0.029 x 0.115 x 0.626 m (front -0.453, bottom -0.073); Shotgun.glb at true size 0.033 x 0.161 x 0.841 m. Length gives 0.744 and height 0.716; 0.74 keeps the muzzle and the stock butt where the old ones were: after, front z -0.4563 (`muzzle_offset.z` -0.456), bottom y -0.0735, box 0.024 x 0.119 x 0.622 m.

## Screenshots

Odd numbers are before (old models, taken before any edit), even are after; each pair is the same scene and the same frame. Files are in `story-057-smg-and-shotgun-artist-models/`; the `.log` next to each shot is its run log. All capture scenes are new in this story except `game_overdose_hand.tscn` (story 032, gives an Overdosed SMG).

| Shot | Files | Scene (frame) | What it shows |
|---|---|---|---|
| SMG idle | [01](story-057-smg-and-shotgun-artist-models/01-before-smg-idle.png) / [02](story-057-smg-and-shotgun-artist-models/02-after-smg-idle.png) | `src/player/test_range_smg_reload.tscn` (38) | Before: one black block. After: navy SMG with top rail, same size, place and angle; right hand under it as before |
| SMG reload, hand off to the pouch | [03](story-057-smg-and-shotgun-artist-models/03-before-smg-reload-hand-to-pouch.png) / [04](story-057-smg-and-shotgun-artist-models/04-after-smg-reload-hand-to-pouch.png) | same (64) | Gun tilted; the free hand is below the view |
| SMG reload, magazine at the well (t 0.5) | [05](story-057-smg-and-shotgun-artist-models/05-before-smg-reload-mag-at-well.png) / [06](story-057-smg-and-shotgun-artist-models/06-after-smg-reload-mag-at-well.png) | same (88) | Only the gun; the free hand and the stand-in are under the HUD bar in both |
| SMG reload, hand under the gun | [07](story-057-smg-and-shotgun-artist-models/07-before-smg-reload-hand-under-gun.png) / [08](story-057-smg-and-shotgun-artist-models/08-after-smg-reload-hand-under-gun.png) | same (104) | Free hand rising under the gun, same place |
| SMG reload, hand at the bolt | [09](story-057-smg-and-shotgun-artist-models/09-before-smg-reload-hand-at-bolt.png) / [10](story-057-smg-and-shotgun-artist-models/10-after-smg-reload-hand-at-bolt.png) | same (128) | Glove at the left side of the receiver, same place |
| SMG reload, bolt pulled | [21](story-057-smg-and-shotgun-artist-models/21-before-smg-reload-bolt-pulled.png) / [22](story-057-smg-and-shotgun-artist-models/22-after-smg-reload-bolt-pulled.png) | same (140) | Same |
| SMG reload, finish | [11](story-057-smg-and-shotgun-artist-models/11-before-smg-reload-finish.png) / [12](story-057-smg-and-shotgun-artist-models/12-after-smg-reload-finish.png) | same (160) | 30/89 again, hand gone |
| SMG firing | [13](story-057-smg-and-shotgun-artist-models/13-before-smg-firing.png) / [14](story-057-smg-and-shotgun-artist-models/14-after-smg-firing.png) | `src/player/test_range_smg_fire.tscn` (38) | Gun kicked, yellow flash at the muzzle in both |
| SMG Overdosed, bright | [15](story-057-smg-and-shotgun-artist-models/15-before-smg-overdose-bright.png) / [16](story-057-smg-and-shotgun-artist-models/16-after-smg-overdose-bright.png) | `src/run/game_overdose_hand.tscn` (100) | Whole gun glows pink; after shows the new shape |
| SMG Overdosed, dim | [19](story-057-smg-and-shotgun-artist-models/19-before-smg-overdose-dim.png) / [20](story-057-smg-and-shotgun-artist-models/20-after-smg-overdose-dim.png) | same (130) | Same gun, darker pink (the pulse) |
| SMG at 190 bpm (+20 deg) | [17](story-057-smg-and-shotgun-artist-models/17-before-smg-hr190.png) / [18](story-057-smg-and-shotgun-artist-models/18-after-smg-hr190.png) | `src/player/test_range_smg_hr190.tscn` (119) | Gun whole, no cut edge, nothing at the camera |
| SMG bullets | [23](story-057-smg-and-shotgun-artist-models/23-before-smg-bullets.png) / [24](story-057-smg-and-shotgun-artist-models/24-after-smg-bullets.png) | `src/player/game_smg_bullets.tscn` (149; 3 shots, frozen on the last) | Canteen; flash at the front of the gun, 27/90 |
| Shotgun idle | [25](story-057-smg-and-shotgun-artist-models/25-before-shotgun-idle.png) / [26](story-057-smg-and-shotgun-artist-models/26-after-shotgun-idle.png) | `src/player/test_range_shotgun_reload.tscn` (38) | After: navy barrel and receiver, brown forend and stock, same length and angle |
| Shotgun reload, shell from the pouch | [27](story-057-smg-and-shotgun-artist-models/27-before-shotgun-reload-shell-from-pouch.png) / [28](story-057-smg-and-shotgun-artist-models/28-after-shotgun-reload-shell-from-pouch.png) | same (62) | After: the red shell under the receiver, ahead of the trigger guard (after the key move) |
| Shotgun reload, shell at the port | [29](story-057-smg-and-shotgun-artist-models/29-before-shotgun-reload-shell-at-port.png) / [30](story-057-smg-and-shotgun-artist-models/30-after-shotgun-reload-shell-at-port.png) | same (66) | Fingers spread under the receiver, shell gone in, 6/23 |
| Shotgun pump, forward | [31](story-057-smg-and-shotgun-artist-models/31-before-shotgun-reload-pump-forward.png) / [32](story-057-smg-and-shotgun-artist-models/32-after-shotgun-reload-pump-forward.png) | same (74) | Left glove on the forend |
| Shotgun pump, back | [33](story-057-smg-and-shotgun-artist-models/33-before-shotgun-reload-pump-back.png) / [34](story-057-smg-and-shotgun-artist-models/34-after-shotgun-reload-pump-back.png) | same (82) | Glove slid back along the forend |
| Shotgun pump, forward again | [45](story-057-smg-and-shotgun-artist-models/45-before-shotgun-reload-pump-forward-again.png) / [46](story-057-smg-and-shotgun-artist-models/46-after-shotgun-reload-pump-forward-again.png) | same (90) | Glove forward again |
| Shotgun firing | [35](story-057-smg-and-shotgun-artist-models/35-before-shotgun-firing.png) / [36](story-057-smg-and-shotgun-artist-models/36-after-shotgun-firing.png) | `src/player/test_range_shotgun_fire.tscn` (38) | Big kick, flash; after, the flash sits on the new muzzle |
| Shotgun at 190 bpm (+20 deg) | [37](story-057-smg-and-shotgun-artist-models/37-before-shotgun-hr190.png) / [38](story-057-smg-and-shotgun-artist-models/38-after-shotgun-hr190.png) | `src/player/test_range_shotgun_hr190.tscn` (119) | Gun whole, no cut edge |
| Shotgun Overdosed, bright | [39](story-057-smg-and-shotgun-artist-models/39-before-shotgun-overdose-bright.png) / [40](story-057-smg-and-shotgun-artist-models/40-after-shotgun-overdose-bright.png) | `src/run/game_overdose_shotgun.tscn` (100) | Whole gun glows pink |
| Shotgun Overdosed, dim | [41](story-057-smg-and-shotgun-artist-models/41-before-shotgun-overdose-dim.png) / [42](story-057-smg-and-shotgun-artist-models/42-after-shotgun-overdose-dim.png) | same (130) | Darker pink (the pulse) |
| Shotgun bullets | [43](story-057-smg-and-shotgun-artist-models/43-before-shotgun-bullets.png) / [44](story-057-smg-and-shotgun-artist-models/44-after-shotgun-bullets.png) | `src/player/game_shotgun_bullets.tscn` (149; 1 shot, frozen) | Canteen; flash at the muzzle |

The after reload shots (02-12, 22, 26-34, 46) come from the run after the key move. The other after shots (14, 16, 18, 20, 24, 36-44) were taken after the model swap and before the key move. Those scenes play no reload, so the move does not change them.

`iterations/` keeps the before/after reload sheets: `cmp-smg-reload-before-key-move.png`, `cmp-shotgun-reload-before-key-move.png` (with the shell key as it was) and `cmp-shotgun-reload-after-key-move.png`, plus the pre-edit `viewmodel.pre057.tres.txt`. Scripts: `probe057.gd.txt` (old/new boxes and stand-in centres per key), `glbprof057.py.txt` (GLB side profile in pivot space with the texture colour of each part), `setguns057.py.txt`, `cmp057.py.txt`, `capseq.sh.txt`.

## Review notes per criterion (self review, not a sign-off)

1. **Both guns are the artist's models** (covered). `model` points at the GLBs; both `model_material` lines and the `20_bot` ext line are gone. Shots 02, 26, 18, 38. **Colour fix: none needed.** Each GLB has one material (`guns_a`) with an embedded sRGB base-colour texture, metallic 0. There are no vertex colours (attributes: POSITION, NORMAL, TEXCOORD_0) and no base-colour factor, which is the same setup as `Pistol.glb`. Measured on the after idle frame (Pillow):
   - **SMG:** the gun's navy pixels average RGB (17, 22, 34), against the texture's body colour (32, 39, 54). Same blue hue at about 60% brightness, which the test-range light explains, as for the pistol.
   - **Shotgun barrel and receiver:** (21, 20, 36) against texture (38, 38, 59).
   - **Shotgun brown parts:** the forend and stock are (131, 64, 27) in the texture and read brown on screen. The screen measure, (78, 47, 33), also takes in the brown arms, so I don't treat it as a clean number.

   `*.glb.import` files were not touched; `--import` ran clean twice.
2. **Each sits where its old model sat** (partly). Size, place and angle match in 01/02, 25/26 and 17/18, 37/38. At 190 bpm, +20 deg (18, 38), both guns show whole with nothing at the camera.
   - **SMG right hand:** the new grip (brown) spans z 0.006 to 0.054, bottom y -0.086, and `grip_position.z` is 0.062. In 02 the hand sits under the gun as before, but the grip itself is mostly behind the HUD bar, so "hand around the grip" is not seen in detail.
   - **Shotgun right hand:** it holds the brown stock wrist (26). The new model's trigger guard is at z -0.041 to -0.071 in the pivot, further forward than the old one (z about 0.02 to 0.06), because the new gun has a longer stock for its length. So the hand now sits further behind the trigger than it did. Fixing that would mean moving the gun back (and its `muzzle_offset`) or moving `grip_position` forward (the arm moves on screen). I did neither; Abdul's eye.
   - **Deviations:** SMG scale 1.6 and shotgun scale **0.74** (the shotgun is drawn at 74% of its true size), chosen so each fills the old model's box (step 5).
3. **The SMG's reload lines up** (partly; numbers only). The new magazine well is at z -0.085 to -0.13 (well centre about -0.108), with the magazine bottom at y -0.071. At the insert key the stand-in's centre was at z -0.163, about 5.5 cm ahead of the well, under the barrel shroud. Keys 20-22 moved 5.5 cm back, so the probe now gives the stand-in centre at z -0.108 for t 0.42, 0.5 and 0.56.
   - **Not seen:** as with the pistol, the stand-in and the free hand are under the HUD bar for the whole insert (05/06), so no still shows the magazine meeting the well.
   - **Left as it was:** the stand-in's length (`magazine_size.x` 0.12) is longer than the new magazine shows (about 7 cm), so at the insert the stand-in reaches about 3.8 cm below the model's magazine. Its x (2.2 cm right of the centre line) is also unchanged; it was the same with the old model.
   - **Seen:** the hand's start (03/04), its rise under the gun (07/08), the bolt (09/10, 21/22) and the finish (11/12) are at the same place before and after.
4. **The shotgun's shell reload lines up** (mostly covered).
   - **Loading port:** under the receiver at z -0.10 to -0.145, where the texture has a light metal patch. At t 0.8 the old key put the shell at z -0.059 to -0.003, under the trigger guard, about 7 cm behind the port. After the move of `Key_33`, the shell's front end is at about y +0.005, z -0.130, inside the port. The rear end is at y -0.037, z -0.074, below the trigger guard and clear of it.
   - **Shell in the shots:** 28 shows the red shell under the receiver ahead of the trigger guard, and 30 the fingers at the port.
   - **Pump:** the new pump (brown forend) is at z -0.16 to -0.32. The pump keys put the wrist at z -0.17 (forward) and -0.095 (back), 2.3 cm under it. 32, 34 and 46 show the glove on the forend going back and forward, at the same place as before. The model is one mesh, so the forend itself does not move; that was also true of the old model.
   - **Not seen:** the shell entering in close-up; the hand covers it from this view.
5. **Firing still feels the same** (partly).
   - **Feel values:** no kick, recoil, raise, sway or settle value changed, so the feel is unchanged in data; 14 and 36 show the same kick pose.
   - **Flash:** on the new muzzles in 14, 24, 36 and 44. By the numbers, the SMG's muzzle tip is within 0.2 mm of `muzzle_offset` in z and about 4 mm in y; the shotgun's is within 0.3 mm in z and under 1 mm in y. So `gun_feel.tres` was not changed.
   - **Bullets:** the streaks start from the same point by code, but no still shows a streak clearly.
   - **Not checked:** full-auto kick in motion, sway and raise/lower were not looked at in motion. That is Abdul's feel check.
6. **An Overdosed SMG and shotgun still glow** (covered in stills). 16/20 and 40/42 show the whole new model glowing pink, and the same frames before (15/19, 39/41) show the old models.
   - **Pulse:** the glow pulses: the mean red of the pink pixels is 174 at frame 100, 133 at 130 and 175 at 160 (SMG after), and 175 / 135 / 176 for the shotgun after. Before, the SMG gives 172 / 137 / 173.
   - **Tied to the heart?** I did not check that the period matches the heart rate.
   - **Texture under the glow:** it does not show under the glow, before or after; I did not judge whether story 032 meant it to.
7. **Evidence and sign-off** (partly). Before and after shots exist for idle, mid-reload, firing and Overdosed for both guns, plus 190 bpm and bullets. Abdul's sign-off is open. No automated test: tests are waived at `qa.level` minimal and the change is data only.

## Known gaps

- The SMG's magazine stand-in is never on screen (under the HUD bar), so its move onto the new well rests on the probe numbers only. Its length was not shortened.
- The shotgun's right hand holds the stock further behind the trigger guard than before (criterion 2); not changed.
- Shotgun scale 0.74 draws the gun at 74% of true size; SMG 1.6 at 160% (the old models were drawn this way too, at 0.91 and 1.66 of their files).
- Coffee, cigarette, dive, slow motion and death (step 10 of story 056) were not captured for these two guns; this story's criteria ask for idle, mid-reload, firing and Overdosed.
- No bullet streak is visible in a still; the flash is.
- Feel in motion (full-auto kick, the shotgun's big kick, sway, raise and lower) not looked at; data unchanged.
- The overdose pulse was measured on three frames; its match to the heart rate was not checked.
- The firing scenes let the heart drift (78 bpm); the reload scenes hold 100 bpm.
- In the shotgun reload run the HUD shows "0 BPM PASS OUT" for the one frame of the debug fire (frame 40, before and after). It is the same before and after, outside this story, and I did not look into it.
- The enemies' SMG and shotgun, the slot machine's guns (story 060) and the HUD icons were not touched.

## Note for the next guns (058, 059)

Capturing a whole run once and picking frames from it (`capseq.sh.txt`, then a contact sheet) is faster than one run per frame. It also shows where the reload hand actually is before picking frames. Check the GLB's side profile with the texture colour (`glbprof057.py.txt`) to find the magazine well, the loading port and the pump. Then compare with the stand-in centres from `probe057.gd.txt`.

## Sign-off

- [ ] Approved: SMG feel by hand (full-auto kick, recoil, raise and lower, sway, magazine reload) (Approved by: (waiting on Abdul))
- [ ] Approved: shotgun feel by hand (big kick, raise and lower, sway, shell reload and pump) (Approved by: (waiting on Abdul))
- [ ] Approved: look in hand for both (size, grip, colour, flash position, Overdose glow) (Approved by: (waiting on Abdul))
- [ ] Approved: model scales SMG 1.6 and shotgun 0.74 (not near 1.0) (Approved by: (waiting on Abdul))
- [ ] Approved: reload keys moved to the new models (SMG `Key_20`-`Key_22` z -0.077 to -0.022; shotgun `Key_33` to (-0.025, -0.097, -0.045)), and the shotgun's right hand left on the stock behind the new trigger guard (Approved by: (waiting on Abdul))

Approved by: (waiting on Abdul)
