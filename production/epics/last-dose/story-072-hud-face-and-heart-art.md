# Story 072: The artist's new HUD faces and white heart: faces by heart-rate band, the heart in the zone colour

> **Epic**: Last Dose
> **Status**: Complete
> **Layer**: N/A (minimal)
> **Type**: UI
> **Estimate**: S
> **Manifest Version**: N/A (minimal — no control manifest)
> **Last Updated**: 2026-12-18

## Context

**GDD**: `design/game-brief.md` (*Art & audio direction*)
**Requirement**: Abdul's request (2026-12-18): "check the art branch and integrate its asset with current main branch … make the story", with the artist's notes:

> hud_face_0 at 0–40 bpm, hud_face_1 at 40–60, hud_face_2 at 60–120, hud_face_3 at 120–160, hud_face_4 at 160–200.
> The new heart icon is white; its colour follows the heart-rate number's colour.

**Why**: The artist redrew the HUD faces and icons in the green line style of the HUD from story 071. The faces now run in one direction, from sleepy (face 0) to panicked (face 4), so the HUD's face rule has to change with them. The old rule worsened the face *both* ways from the resting 80 bpm. The heart is now drawn white so the game can tint it. Without a tint it shows white next to a number that is blue, green, orange or red.

**What is on `art` (2026-12-18, `origin/art` at 300c141):**
- One commit by gankdroid, 300c141 "hud face + heart" (2026-12-18 21:24). Its parent is main's HEAD (934e8e4): the artist merged main back into `art` first, so it merges with no conflict. It touches none of Abdul's uncommitted files (the balance debug page and the shipping builds).
- **Faces**, `assets/art/ui/hud/hud_face_{0..4}.png` and their `_flinch` versions: green line art, 3 colours, 32x38 px. `hud_face_2` and `hud_face_2_flinch` are 33x37; `hud_face_3_flinch` and `hud_face_4_flinch` are 32x39. Before: Unity-style colour faces, 24x24.
- **`hud_icon_heart.png`**: white, 16x12 (same size as before).
- **`hud_icon_coffee.png`** (11x12) and **`hud_icon_cigarette.png`** (13x9): green, were 16x16. The HUD shows them as the held item.
- **`hud_icon_pistol.png`** (24x17), **`hud_icon_shotgun.png`** (50x9), **`hud_icon_smg.png`** (27x18): green. Nothing in the game uses them.
- By accident: **`assets/third_party/drillimpact_psx_first_person_arms/arms_01.png.import`**. The editor's "detect 3D" switched the first-person arms' texture to VRAM-compressed with mipmaps. Story 071 left the same switch out, and main keeps the gun textures lossless (ae6a28e).

**Today on main:**
- `Hud._update_face` (`src/ui/hud/hud.gd`) picks face level 0–4 from the share of the way from `HeartRateData.resting_rate` (80) to `slow_from` (10) below it or `heart_attack_above` (190) above it, at `HudData.face_danger_steps` (0.25, 0.5, 0.75). Past a limit it shows face 4. It waits `face_hysteresis_bpm` (2) before it improves.
- `HeartIcon` in `hud.tscn` (32x32, keep aspect) and in `teammate_item.tscn` is never tinted. `Hud._on_zone_changed` tints the rate glyphs (`RateRow`), the zone word and the pulse trace with `HudData.zone_colors[zone]`. `TeammateItem.show_heart` tints the teammate's `RateRow` with the zone colour it is given.
- `Face` in `hud.tscn` is 96x96 with keep-aspect, in a box with about 110 px of height at 1280x720.
- `HudData.flinch_seconds` exists, but the HUD never shows a `_flinch` face.

**Decisions (Abdul, 2026-12-18):**
- The face shows at **2x** (64x76 at 1280x720, 3x at 1920x1080): every pixel is the same size at both resolutions. The other choice, filling the old 96 px height at about 2.5x, makes the eye lines uneven.
- The art comes in as a **merge commit** of `origin/art`, so the artist's authorship stays, without `arms_01.png.import`.

**ADR Governing Implementation**: N/A (minimal — no ADRs)
**ADR Decision Summary**: N/A (minimal — no ADRs)
**ADR Version**: N/A (minimal — no ADRs)

**Engine**: Godot 4.7 | **Risk**: LOW (PNG imports and Control properties only)
**Engine Notes**: none. The PNGs keep their `.import` files, so their uids hold.

**Control Manifest Rules (this layer)**: N/A (minimal — no control manifest)

---

## Acceptance Criteria

*From Abdul's request and the artist's notes, 2026-12-18.*

**The merge**

- [x] **`origin/art` (300c141) is merged into main in one merge commit.** It brings in the 16 PNGs and keeps main's `arms_01.png.import`. Abdul's uncommitted balance-debug and shipping files are not in the merge commit and stay uncommitted. Nothing is pushed.
- [x] **The project imports the new PNGs with no errors**, and a solo run starts.

**The face follows the heart-rate bands**

- [x] **The face is chosen by bpm band, read from data** (`HudData.face_from_bpm` in `assets/data/ui/hud.tres`: 40, 60, 120, 160). Face *n* starts at its band's lower bound:

  | Rate (bpm) | Face |
  |---|---|
  | below 40 | `hud_face_0` |
  | 40 to below 60 | `hud_face_1` |
  | 60 to below 120 | `hud_face_2` |
  | 120 to below 160 | `hud_face_3` |
  | 160 and up (to `max_rate` 250) | `hud_face_4` |

- [x] **The face changes up at once and changes down `face_hysteresis_bpm` (2) late.** Rising, it changes at the band's lower bound. Falling, it changes only below that bound minus 2 bpm, so a rate sitting on a bound does not flicker. A rate change that skips several bands moves the face straight to the right one.
- [x] **The number of faces comes from the data**: `face_from_bpm.size() + 1` textures load from `face_path_format`. The old `face_danger_steps` field and the resting-rate rule are gone.
- [x] **The face shows at 2x**: the `Face` rect is 66x76, keep aspect centred. The 32x38 faces draw at 64x76 and `hud_face_2` (33x37) at 66x74, both at a whole-number scale, at 1280x720 and 1920x1080. The face box does not grow, and the bar keeps its height.

**The heart takes the number's colour**

- [x] **The HUD's heart icon is tinted with the zone colour**, the same colour as the bpm glyphs, in all five zones, and changes when the zone changes. During a pass-out or heart-attack countdown it keeps the zone colour, as the number does.
- [x] **The online teammate rows tint their heart icon with the colour of their rate number**. The stale dim and the danger pulse still work on top of it.
- [x] **The editor preview matches**: the heart icons in `hud.tscn` and `teammate_item.tscn` show the NORMAL green as their resting tint, as `RateRow`'s preview does.

**The rest of the art**

- [x] **The held-item icon (coffee, cigarette)** shows the new art in its 32x32 box, bright when held and dim when empty, as before.

## Implementation Notes

- **Merge**: `git merge --no-ff --no-commit origin/art`, then `git checkout HEAD -- assets/third_party/drillimpact_psx_first_person_arms/arms_01.png.import`, then commit. `git merge` leaves the uncommitted files alone because the merge touches none of them. Only the merge result is staged, so the commit does not take them.
- **Face rule** (`hud.gd`): `_face_level_for(rate)` counts the bounds in `face_from_bpm` that `rate` has reached. `_update_face` takes `_face_level_for(rate)` when it is higher than the face shown. It takes `_face_level_for(rate + face_hysteresis_bpm)` when that is lower. It no longer reads `heart.data`.
- **Heart tint**: `Hud._on_zone_changed` sets `%HeartIcon.self_modulate = _zone_color`. `TeammateItem.show_heart` sets its `%HeartIcon.self_modulate = zone_color`. Use `self_modulate`, because the teammate's `HeartBox.modulate` carries the stale dim and its pulse animates the icon's `scale`.
- **Layout stays in the scenes** (Abdul's preference: UI is laid out in `.tscn`, scripts only update values). `Face` size and the icons' resting tint are set in `hud.tscn` and `teammate_item.tscn`.

## Out of Scope

- **The `_flinch` faces**: they come in with the merge, but the HUD never showed a flinch face and this story does not start to. `HudData.flinch_seconds` stays unused.
- **The gun icons** (`hud_icon_pistol`, `_shotgun`, `_smg`): they come in, but nothing uses them. The gun slots show the gun's name.
- **Tinting the face**: the artist drew it green; it stays green in every zone.
- **Changing the heart zones** (`heart_rate.tres`): the face bands are the artist's and do not line up with the zones. For example, face 2 spans NORMAL (60–100) and the start of FAST.

## Files

- `assets/art/ui/hud/*.png` (16 files, from the merge)
- `src/ui/hud/hud_data.gd`: `face_from_bpm` replaces `face_danger_steps`
- `assets/data/ui/hud.tres`: `face_from_bpm = [40, 60, 120, 160]`
- `src/ui/hud/hud.gd`: the face rule, the heart tint
- `src/ui/hud/hud.tscn`: `HeartIcon` unique name and resting tint, `Face` at 66x76
- `src/ui/hud/teammate_item.gd`, `src/ui/hud/teammate_item.tscn`: the heart tint

## QA Test Cases

- Run solo at 1280x720 and 1920x1080. Set the rate (debug panel or a probe) to 5, 39, 40, 59, 60, 119, 120, 159, 160, 210. The face matches the table and the heart matches the number's colour each time.
- Hysteresis: rise to 60 → face 2; fall to 59 → still face 2; fall to 57.9 → face 1.
- Online: a teammate row's heart takes the colour of their number, dims when stale, and pulses in danger.

## Test Evidence

**Story Type**: UI
**Required evidence**: retained screenshots in `production/qa/evidence/story-072-hud-face-and-heart-art/`. Each face band with its heart colour, at 1280x720 and 1920x1080, and a teammate row. Unit tests are waived at `qa.level` minimal.
**Status**: [x] Screenshots, probe and logs retained

## Dependencies

- Story 071 (the green HUD from the last art merge): Complete.

## Completion Notes
**Completed**: 2026-12-18
**Criteria**: 10/10 passing. `.scratch/probes/p072_hud.gd` (kept as `hud-probe.gd.txt`) passes 54/54 checks at 1280x720 and at 1920x1080:
- the face for each of the rates 5, 39, 40, 59, 60, 119, 120, 159, 160 and 210;
- the 2 bpm lag (60 → 59 → 58.1 holds face 2, 57.9 → face 1, back to 2 at 60; 161 → 158.5 holds face 4, 157.5 → face 3);
- every face at exactly 2x (3x on screen at 1080p), with the bar at its 144 px height;
- the heart's tint and its drawn pixels in all five zones;
- three staged teammate rows: their hearts, the stale dim, the danger pulse.
**Deviations**:
- **The editor re-saved 44 data files** when `hud.tscn` was saved through it (21:45:28). It wrote its in-memory copies, some stale:
  - `hud.tres` lost `zone_names`, the same loss story 071 found in the artist's re-save, and the new `face_from_bpm`;
  - `debug_panel.tres` went back to its committed version, without Abdul's uncommitted Balance page.

  All were put back: 43 from HEAD (clean before this story); `debug_panel.tres` from the blob in `production/qa/evidence/balance-debug-page/stamp.txt` (`9119e7a`); `hud.tres` from HEAD plus `face_from_bpm`. Every file in that stamp matches again. The probe was re-run on the restored files. **The open editor still holds the stale copies: restart it and don't save when it asks.**
- `teammate_item.tscn` is now in the editor's own format: uids, node `unique_id`s, and `libraries/ =` for the pulse, as in `net_message_item.tscn`.
- The held-item icons (coffee 11x12, cigarette 13x9) fill their 32x32 box at about 2.7x and 2.5x, not a whole scale. This story did not change their box.
**Test Evidence**: `production/qa/evidence/story-072-hud-face-and-heart-art/`: `hud-face-bands-*.png` (heart panel and face for each rate), `hud-solo-*.png`, `hud-online-*.png`, `hud-probe.gd.txt` and `hud-probe-log-{1280,1920}.txt`, at 1280 and 1920.
**Reviewed by**: self, no independent review
**Commits**: `7407442` (the merge of 300c141, without `arms_01.png.import`); the code, data and scene changes are not committed yet
