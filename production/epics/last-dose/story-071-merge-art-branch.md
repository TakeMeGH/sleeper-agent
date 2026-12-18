# Story 071: Merge the art branch: the green HUD, two pixel fonts and the textured slot machine

> **Epic**: Last Dose
> **Status**: Complete
> **Layer**: N/A (minimal)
> **Type**: Integration
> **Estimate**: M
> **Manifest Version**: N/A (minimal — no control manifest)
> **Last Updated**: 2026-12-18

## Context

**GDD**: `design/game-brief.md` (*Art & audio direction*)
**Requirement**: Abdul's request (2026-12-17, again 2026-12-18): "make story to merge and integrate all the new changes in art branch". Stories 056–063 took in the art branch's last merge (0b83a64, 2026-12-15). This story takes in what the artist has committed since.

**Why**: The artist's new HUD look, fonts and slot machine models are only on `art`. Merged as they are, they would also bring in a 4 MB locked DLL and 45 files the editor re-saved by accident. One of those re-saves breaks the HUD's heart-zone word. The merge has to keep the art and leave out the accidents. The art then has to work everywhere the game shows it, not only in the editor preview, and the slot machine models have to be put on the machine: the artist added them, but nothing uses them yet.

**What is on `art` today (2026-12-18, `origin/art` at 9fb5ccf):**
- Two commits of the artist's own (gankdroid):
  - 2ceaf1d "hud test" (2026-12-17);
  - 9fb5ccf "slot machine" (2026-12-17 22:37).
- a404ada merged main (up to c0c0466) into art between those two commits. The local `art` branch is behind (869fcd9), so use `origin/art`.
- The merge base is c0c0466. Main is two commits ahead, both pushed: 37cc543 (the viewmodel hand refit) and 4251ce9 (story 070, the debug panel). Main also has Abdul's uncommitted work: viewmodel lighting, gun texture imports, `export_presets.cfg`, and the shadow settings in `project.godot`. `art` touches none of those files.
- A trial merge into 4251ce9 (`git merge-tree`) has **one conflict**: `assets/data/viewmodel/viewmodel.tres`. Main refit the hands in it (37cc543). `art` only re-saved the older copy: loaded, it holds the same values as the merge base (`.scratch/probes/p071_resave.gd`). Main's version wins.

What the artist meant to change:

| Change | Files | In the game today? |
|---|---|---|
| **Green HUD frame**: dark green fill, green bevel, white bevel texture, on the bar and every box | `assets/data/ui/hud_styles/bar_greens.tres` (new), `assets/art/ui/hud/hud_bevel_white.png` (new), `src/ui/hud/hud.tscn` (the bar and six boxes switched from `bar.tres` / `box.tres` to `bar_greens.tres`) | Only the bar and the boxes laid out in `hud.tscn`. The gun slots and the online teammate rows are made at runtime, from `gun_slot.tscn` (`slot.tres`) and `teammate_item.tscn` (`box.tres`), so they keep the old look. The three placeholder gun slots the artist restyled only show in the editor. |
| **Heart icon and pulse strip** redrawn, the pulse's back made transparent | `hud_icon_heart.png`, `hud_pulse_strip.png`, `hud.tscn` (`back_color` alpha 0) | Yes |
| **Jersey 10 font** on every `Label` and the `HudBanner` | `assets/art/fonts/Jersey_10/` (with `OFL.txt`), `assets/data/ui/hud_theme.tres` | Yes, and it is wider than the HUD's old font. `hud_theme.tres` also styles the upgrade cards, the co-op overlay, the net messages, the teammate panel and the teammate's name tag (`player_body.tres`). |
| **Tiny5 font family**: 16 static weights and 2 variable fonts | `assets/art/fonts/Tiny5/` (with `OFL.txt`, `README.txt`), about 4.6 MB | No. Nothing uses it yet. |
| **Slot machine, textured, in four models** | `assets/art/props/`: `slot_main.glb`, `slot_lever.glb`, `slot_button_left.glb`, `slot_button_right.glb`. Each has one mesh with the material `economy` and its copy of the same 19 KB texture (`*_sa_texture_economy.png`). | No. `src/economy/weapon_box.tscn` is still built from boxes: `Body`, `ReelPanel`, `Tray`, `Marquee`, `LeverRod`, `LeverKnob`, and the box meshes of `TierButton` and `LineButton`. 9fb5ccf only re-saved that scene, with no change in value. |

The four models, loaded at runtime and looked at on 2026-12-18:
- **`slot_main`**: 1.16 m wide, 2.25 m tall and 0.82 m deep (z −0.47 to +0.35). Its origin is on the floor at the centre, with a red dome on top. The front faces −Z, as the current scene's does, and has, from the top down: a header band at about 1.75–2.2 m, a large dark window at about 0.75–1.7 m, a ledge with a coin slot, and a lower panel. The back is plain.
- **`slot_lever`**: a grey rod with a red ball, 0.7 m tall. Its origin is at the foot of the rod, so it can swing from there.
- **`slot_button_right`** is yellow and **`slot_button_left`** is blue, each 0.33 x 0.13 x 0.06 m with its origin at the centre. "Right" and "left" match the player's view as they face the machine. That is where the gold Tier Luck button (x −0.25) and the cyan Line Luck button (x +0.25) sit today.

What came in by accident:
- **`addons/godotsteam/win64/~libgodotsteam.windows.template_debug.x86_64.dll`** (4.3 MB): the copy Godot makes of a GDExtension DLL while the editor has it open. `.gitignore`'s `*~` does not catch it, because the `~` is at the front.
- **Editor re-saves of 43 data files under `assets/data/`, and of `weapon_box.tscn`**. `docs/art/artist-commit-guide.md` warns about these. Most add `uid`s, reorder their parts, and drop values equal to the script's default, such as `first_wave_delay = 1.5` in `levels.tres` and nine values in `time_zone.tres`. `.scratch/probes/p071_resave.gd` loaded each one from the merge base and from `art` and compared every stored value:
  - **`assets/data/ui/hud.tres` loses `zone_names`** (9fb5ccf). The HUD reads `data.zone_names[zone]` (`hud.gd:454`), so the heart-zone word under the BPM ("FAST", "SLOW"…) fails on an empty list.
  - **The other 42 data files and `weapon_box.tscn` load to the same values.** That includes `player_body.tres`, whose four lists are written as `null`: they still load as before (`jolt_bones` = `spine_b`, `spine_c`). This corrects the earlier draft.
- **`assets/third_party/drillimpact_psx_first_person_arms/arms_01.png.import`**: the editor's "detect 3D" switched the first-person arms' texture from lossless to VRAM-compressed with mipmaps. Abdul's uncommitted work puts the gun textures back to lossless after the same switch happened to them.
- `hud.tscn` also gains an empty `Theme` on the heart's glyph row (`Theme_c0v7j`). It changes nothing.

**`art` moved again on 2026-12-18 (`origin/art` at d0cd76b), while this story was being built.** Abdul asked for it to come in too ("recheck the art… integrate and readjust for that too"). Two more commits by gankdroid:
- 11eb804 "vending, ammo": the **vending machine** (`vending_main.glb`, 0.91 x 1.96 x 0.83 m, front −Z, a tray opening at x ±0.31, y 0.14–0.37) with its front split diagonally into two lit panels, **`vending_coffee.glb`** (the upper-left triangle as the player faces it) and **`vending_cigarette.glb`** (the lower-right one); and the **ammo box** (`ammobox_main.glb`, 0.91 x 0.51 x 0.61 m) with its lid **`ammobox_top.glb`**, whose origin is its hinge on the box's top back edge. Neither is used yet: `vending_machine.tscn` and `ammo_crate.tscn` are still grey boxes.
- d0cd76b "slot material": `slot_main` keeps its shape but gets a new texture and puts the red dome on its own unlit material (`economy_unlit`), and the two luck buttons switch to `economy_unlit`. An unlit material draws no emission, so the buttons' flash (emission energy) no longer shows.
- What came in by accident: `vending_main.glb.import` asks for an external material at an empty path ("Resource file not found: res://" on every import; the model still loads its own). `project.godot`'s shadow lines are the same change as Abdul's uncommitted one, so main's file stays.

**ADR Governing Implementation**: N/A (minimal — no ADRs)
**ADR Decision Summary**: N/A (minimal — no ADRs)
**ADR Version**: N/A (minimal — no ADRs)

**Engine**: Godot 4.7 | **Risk**: HIGH (4.7 timeline row in `docs/engine-reference/godot/VERSION.md`)
**Engine Notes**: none (no ADR engine-compatibility analysis at minimal). The fonts, the four GLBs and their textures are imported by the editor on first open. Open the project once in the editor (or run `--import`) after the merge, before any headless run, so their `.godot/imported` files exist.

**Control Manifest Rules (this layer)**: N/A (minimal — no control manifest)

---

## Acceptance Criteria

*From Abdul's request and the artist's commits 2ceaf1d and 9fb5ccf.*

**The merge**

- [ ] **`origin/art` is merged into main** in one merge commit, after Abdul's uncommitted lighting and texture work is committed or stashed, as Abdul says. Nothing is pushed anywhere without Abdul's say-so.
- [ ] **The artist's intended changes all come in**:
  - the green frame, the white bevel, the new heart icon and pulse strip;
  - both fonts with their licence texts, and the Jersey 10 lines in `hud_theme.tres`;
  - the HUD scene's restyle;
  - the four slot machine models with their textures.
- [ ] **The accidents stay out**:
  - the `~libgodotsteam…dll` is not in the merge, and a `.gitignore` rule (`addons/godotsteam/**/~*`) keeps it out next time;
  - every file under `assets/data/` that `art` changed is main's version after the merge, except `hud_theme.tres` and the new `bar_greens.tres`. That includes `hud.tres`, whose five zone names read as on main, and `viewmodel.tres`, where the conflict goes to main;
  - `weapon_box.tscn` and `arms_01.png.import` are main's version before the slot work below changes the scene.
- [ ] **The project opens in the editor with no import errors** and no missing-resource warnings, and a solo run and an online run start.

**The HUD looks the same everywhere it shows**

- [ ] **The gun slots made at runtime use the artist's green frame**, as their editor preview does. Empty, active and dimmed slots still look different from each other.
- [ ] **The online teammate rows use the green frame too**, so the bar does not mix two looks online.
- [ ] **Jersey 10 text fits wherever `hud_theme.tres` reaches**: the HUD, the upgrade cards, the co-op overlay, the net messages, the teammate panel and the name tags. No label is cut off, overflows its box or wraps where it did not before, at 1280x720 and at 1920x1080. Where one does, its size changes in the scene or the theme, not the font.
- [ ] **The new heart icon and the pulse with its transparent back** read clearly on the green boxes in every heart zone, and the zone word shows under the BPM.

**The slot machine is the artist's**

- [ ] **`slot_main` is the machine's body** in `weapon_box.tscn`, in place of the `Body`, `ReelPanel`, `Tray` and `Marquee` boxes. It stands on the floor, with its front where the old front was, wherever a slot machine is placed (canteen, plaza, carpark). Its footprint does not clip a wall or block a path the old one left open.
- [ ] **`slot_lever` replaces `LeverRod` and `LeverKnob`**, where the lever is now (local +X, which is the player's left as they face the machine).
- [ ] **The two luck buttons use the artist's models**: the yellow `slot_button_right` for Tier Luck and the blue `slot_button_left` for Line Luck.
  - They can still be pressed, with the same prompts and prices.
  - They still flash when a level is bought, and their level pips still show and light.
- [ ] **The reels show in the body's window.** The three reels sit inside the dark front window, not in front of the frame or behind the face, and are readable from where the player stands to use the machine.
- [ ] **The header band carries no machine name** *(changed 2026-12-18 at Abdul's request; it showed "SLOT MACHINE")*. The pull's word (PLAIN, PAIR, LINE, or OVERDOSE on a jackpot) and the gun counter sit in the middle of the band, and OVERDOSE at its jackpot size stays inside the band's frame. The band still glows brighter with each luck level bought.
- [ ] **The rest still works with the new shape**:
  - the chance column and the won gun rise above the new, taller top (2.25 m, was about 1.94 m);
  - the light still lights the front;
  - the interact prompt and its range are unchanged;
  - the online pull (`SlotSync`) plays the same on both machines.
- [ ] **Its collision and nav carve match the new body**: the player and enemies stop at it, and enemies path around it as before.
- [ ] **No leftover placeholders**: no box mesh, gold or cyan material, or default-white surface of the old machine shows.
- [ ] **The luck buttons still flash on the artist's unlit material** (d0cd76b): a bought level brightens the button's own colours, and it falls back to rest.

**The vending machine and the ammo crate are the artist's** *(added 2026-12-18 at Abdul's request, from 11eb804)*

- [ ] **`vending_main` is the vending machine's body** in `vending_machine.tscn`, in place of the `Mesh`, `LitFront` and `Tray` boxes, in canteen, plaza and carpark.
- [ ] **The two front panels are the buttons**: `vending_coffee` is the coffee button and `vending_cigarette` the cigarette button. Aiming at a panel targets its button and shows its prompt and price; a buy presses the panel in.
- [ ] **A bought item drops into the tray opening** and rests on its floor, showing the coffee or cigarette pickup model the enemies drop, with its texture.
- [ ] **`ammobox_main` is the crate's body and `ammobox_top` its lid**, hinged at the back edge, opening and shutting on a buy as before.
- [ ] **Collision and nav carve match the new bodies**; the levels place both scenes as before, with no change to a level file.
- [ ] **No leftover placeholders**: no box mesh or flat placeholder colour of the old vending machine or crate shows.
- [ ] **`vending_main.glb.import` imports with no error.**

**Credits**

- [ ] **`assets/credits.md` lists Jersey 10 and Tiny5** under Fonts, with their licence (SIL Open Font License 1.1). The `OFL.txt` of each ships with the game, as Liberation Sans's does.
- [ ] **gankdroid is credited for their new work.** The `art/ui/hud/` row (today TakeMeGH's) adds gankdroid for the green frame, the white bevel, and the redrawn heart icon and pulse strip. The `art/props/` row adds the slot machine, the vending machine and the ammo box.

**After the merge**

- [ ] **The artist's next work starts from the merged files**: main is merged back into `art`, and the artist pulls it before opening the editor again. Pushing `art` is Abdul's call.
- [ ] **`docs/art/artist-commit-guide.md` gains two lines** under "Do not commit these":
  - files whose name starts with `~` (locked copies the editor makes);
  - `.import` files of textures they did not add (the editor's "detect 3D" rewrites them).
- [ ] **Regressions pass**: the online probes of stories 049–054, the p069 zone probe and the p070 debug panel probe, run after the merge.

---

## Implementation Notes

- **Leave the accidents out in the merge itself**, so main's history never holds the bad files:
  1. `git merge --no-commit origin/art`.
  2. Resolve `viewmodel.tres` to main's version.
  3. `git restore --source=HEAD --staged --worktree` the other re-saved data files, `weapon_box.tscn` and `arms_01.png.import`.
  4. `git rm --cached` the `~` DLL, and delete it.
  5. Check `git diff --cached --stat`, then commit.

  Keep main's uncommitted work out of that commit. Do the slot and HUD work after it, in its own commits, so the merge commit is only the artist's work.
- **Two files must not be restored**: `hud_theme.tres` is the artist's real change, and `bar_greens.tres` is new. `.scratch/probes/p071_resave.gd` and the copies in `.scratch/art071/` show which re-saves changed values; rerun it if `art` moves again.
- **The gun slots and teammate rows**: change `gun_slot.tscn`'s and `teammate_item.tscn`'s `style` to `bar_greens.tres`. If the slot's active and dimmed states need their own tints, use new styles made from it instead; check how `GunSlot` tints its style. Then remove the `style` overrides on the three placeholder slots in `hud.tscn`, since the instance gives them the same look. Keep `slot.tres` and `box.tres` only if something else uses them (`grep -rn "slot.tres\|box.tres"`).
- **The empty `Theme_c0v7j`** on the heart's glyph row can go during the merge. It does nothing.
- **The slot machine scene** (`weapon_box.tscn`). Every node a script finds must stay: `Light`, `Reels`, `Column`, `marquee_label`, `CycleSlot`, `TierButton`, `LineButton` and `NavCarve`.
  - Instance `slot_main.glb` as `Body`, and remove `ReelPanel`, `Tray` and `Marquee`. Move `Marquee/Title`, the `marquee_label`, onto the header band, and repoint the export.
  - *(Changed 2026-12-18 at Abdul's request.)* The machine's name is dropped from the band: `MarqueeLabel` is removed, and `WeaponBox.marquee_label` becomes `marquee_glow`, the glow panel itself, which `SlotCues` still steps with the luck levels. The pull's word and the counter (`slot_cues.tres` `label_position`) move up from y 1.64 to the band's middle, 1.745.
  - Instance `slot_lever.glb` in place of `LeverRod` and `LeverKnob`, at the lever's foot on the cabinet's side.
  - Inside `TierButton` and `LineButton`, instance the button models in place of the `Mesh` boxes.
  - Fit `CollisionShape3D` and `NavCarve` to the body: 1.16 x 2.25 x 0.82 m, centred 0.06 m toward −Z. Remove the sub-resources no node uses any more (`BodyMesh_1`, `PanelMesh_1`, `TrayMesh_1`, `MarqueeMesh_1`, `Rod_1`, `Knob_1`, `BtnMesh_1`, the gold and cyan materials, and any others left unused).
- **The button flash and pips**: `slot_upgrade_button.gd` `_build_button_material()` copies the surface *override* material of a direct `MeshInstance3D` child and flashes its emission. A GLB instance has neither: its mesh sits one level down and carries its own material. Without a change, the flash silently does nothing. Find the mesh inside the instance and make a per-machine copy of its material with emission, keeping the texture, so the flash still shows on the textured button. Keep the pips' placement and size readable against the new 0.33 m-wide button.
- **The reels**: move them with the data, not with code. `WeaponBoxData.reel_window_center` (default `(0, 1.05, −0.352)`), `reel_cell_size`, `reel_plate_depth` and `reel_icon_depth` go in `assets/data/economy/weapon_box.tres`, set to the body's window. Measure the window from the mesh, not by eye. If the reels cannot fit the window at a readable size, stop and ask the artist, rather than reshaping their model.
- **The rise of the won gun and the column**: check `CycleSlot`'s rest and rise heights and the `Column`'s position against the 2.25 m top. Move them in the scene or the box data.
- **The four textures are one image**, the economy atlas, copied once per model by the importer. Leave them as the artist committed them. Sharing one file is the artist's call, as with the gun textures.
- **Jersey 10 sizes**: a pixel font looks sharp at whole multiples of its design size. Where a label must change size, pick a multiple. Check `HudBanner` (52) and `Label` (20) first.
- **Tiny5** comes in as the artist committed it, though nothing uses it. See Open questions.

---

## Out of Scope

- A swing animation for the lever (it is its own model, so one can be added; see Open questions), and any new slot machine sound or light.
- Using Tiny5 anywhere.
- Changing the HUD's layout, sizes or what it shows. This story only carries the artist's look to the parts their preview did not reach.
- The menus (`menu_theme.tres` keeps Liberation Sans).
- Stories 056–063 and 068: the earlier art merge's open work.

---

## Open questions

- **For the artist**: does the "hud test" commit hold the HUD look they want shipped, or an experiment? This story treats it as the new look.
- **For the artist**: will Tiny5 be used, and where? If not, it can be removed later to save 4.6 MB in the build.
- **For the artist and Abdul**: should the lever swing when a pull starts? The game has never moved it. That would be its own story.

---

## Files

Merge of `origin/art` up to d0cd76b, committed as `a994076` (88 files; the artist's work only):

- `assets/art/fonts/Jersey_10/` and `assets/art/fonts/Tiny5/` (fonts, imports, OFL.txt)
- `assets/art/props/slot_main.glb`, `slot_lever.glb`, `slot_button_left.glb`, `slot_button_right.glb` (with imports and the `economy` textures; slot_main and the buttons as of d0cd76b)
- `assets/art/props/vending_main.glb`, `vending_coffee.glb`, `vending_cigarette.glb`, `ammobox_main.glb`, `ammobox_top.glb` (with imports and the `economy` textures)
- `assets/art/ui/hud/hud_bevel_white.png`, `hud_icon_heart.png`, `hud_pulse_strip.png` (with imports)
- `assets/data/ui/hud_styles/bar_greens.tres`, `assets/data/ui/hud_theme.tres`, `src/ui/hud/hud.tscn`

Follow-up edits, committed as `e27d583` on top of the merge:

- `src/ui/hud/hud.tscn` — stale hud.tres uid dropped, empty theme and three duplicate style overrides removed
- `src/ui/hud/gun_slot.tscn`, `src/ui/hud/teammate_item.tscn` — the green frame (`bar_greens.tres`)
- `assets/data/weapons/gun_slots.tres` — idle fill alpha 0 (uses the frame's own fill)
- `src/weapons/gun_slots_data.gd` — doc comment
- `src/economy/weapon_box.tscn` — the artist's cabinet, lever and buttons; collision, nav carve, marquee glow panel; no machine name on the band
- `src/economy/weapon_box.gd` — `marquee_glow` (the glow panel) in place of `marquee_label`
- `src/economy/slot_cues_data.gd` — `label_position`'s doc comment and default (the band's middle)
- `src/economy/slot_upgrade_button.gd` — the flash on a model's textured material, lit or unlit
- `src/economy/slot_reels.gd`, `src/economy/slot_cues.gd`, `src/economy/weapon_box_data.gd` — the leaned window, the lever's pivot
- `assets/data/economy/weapon_box.tres`, `slot_cues.tres`, `slot_tier_luck.tres`, `slot_line_luck.tres` — window, bulbs, pips, flash, the grade word in the band's middle
- `src/economy/vending_machine.tscn` — the artist's vending machine, its two panels as the buttons, the pickup models in the tray
- `src/economy/ammo_crate.tscn` — the artist's box and lid
- `assets/art/props/vending_main.glb.import` — the empty external-material setting cleared (`_subresources={}`)
- `assets/credits.md`, `docs/art/artist-commit-guide.md`, `.gitignore`
- `.claude/skills/steam-deploy/windows-preset.cfg` — the font licences ship with the build (`include_filter`)
- Not committed: the same one-line `include_filter` edit in `export_presets.cfg`. That file's whole "Windows Steam" preset block is Abdul's uncommitted work, so the line stays in the working tree with it.

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

---

## Test Evidence

**Story Type**: Integration
**Required evidence**: tests waived at `qa.level` minimal (advisory). Retained screenshots in `production/qa/evidence/story-071-merge-art-branch/`:
- the HUD in solo with a gun in each slot, at 1280x720 and at 1920x1080, and in each heart zone with its word;
- the HUD online, with the teammate rows showing;
- the upgrade cards;
- a co-op net message and a teammate's name tag;
- the slot machine in each level, from the front and from the side: at rest, with the reels turning, and with the won gun raised;
- a luck button mid-flash after a level is bought;
- the header band with no name, and each pull word (PLAIN, PAIR, LINE, OVERDOSE) in its middle, from the front and from the player's view (`slot-grade-word-*.png`);
- the vending machine and the crate in each level; a coffee and a cigarette buy (the panel pressed, the item in the tray); the crate's lid open; the player's view with each buy prompt.

Plus a probe (`probe.txt`):
- `hud.tres` loads with its five zone names;
- `p071_resave.gd` rerun after the merge finds no data file different from main's before it, except `hud_theme.tres`;
- `git diff --stat` of main before and after the merge lists only the intended files;
- no label under `hud_theme.tres` is wider or taller than its box (each label's minimum size against its rect, in each of the screens above);
- the reels' cells sit inside the body's window (their corners against the window's bounds, measured from the mesh);
- the player cannot walk into the slot machine, its interact range is as before, and an enemy paths around it;
- the regressions listed above.

**Status**: [ ] Probe log and screenshots retained

---

## Dependencies

- Depends on: story 005 (the status-bar HUD); story 030 (the slot machine); story 033 (the luck buttons); `../multiplayer/story-054-coop-screens.md` (the teammate panel)
- Also touches: stories 056–063 (the earlier art merge), story 038 (the upgrade cards), `../multiplayer/story-052-economy-online.md` (the online slot machine)

---

## Completion Notes
**Completed**: 2026-12-18
**Criteria**: 28/29 passing (1 deferred: main merged back into `art`, which waits on Abdul's merge and push)
**Deviations**:
- ADVISORY: Abdul's lighting and texture work was neither committed nor stashed before the merge, as the first criterion asked. The merge commit `a994076` holds only the artist's 88 files.
- ADVISORY: the one-line `export_presets.cfg` edit is not committed (it sits in Abdul's uncommitted "Windows Steam" preset block); `windows-preset.cfg` carries the same line and is committed.
- ADVISORY: some regression probes have failing checks that are not from this story. Each fails the same in a plain copy of `6796e4e`: p030 105/5, p032 19/8, p061 38/2, p026 71/1, p049 9/2, p053 44/4 and 30/4, p054 95/5 and 37/15.
**Test Evidence**: waived at `qa.level` minimal; retained screenshots, probe logs and `stamp.txt` (31 files, all UNCHANGED) in `production/qa/evidence/story-071-merge-art-branch/`
**Reviewed by**: self, no independent review
**Commits**: `a994076` (the merge), `e27d583` (the follow-up edits); neither is pushed

## Calls beyond the design
- HUD: an idle gun slot has a clear fill (`assets/data/weapons/gun_slots.tres`); HudBanner 52 and Label 20 keep their sizes in Jersey 10 (`assets/data/ui/hud_theme.tres`); the name tag over a teammate stays in Liberation Sans · kept 2026-12-18
- Slot machine: reels leaned 7.42 degrees, cells 0.28 x 0.23 m; the won gun floats 2.7 m up (`assets/data/economy/weapon_box.tres`); buttons half sunk at z -0.4286 and the lever turning about its foot (`src/economy/weapon_box.tscn`); button flash energy 2.5, on the unlit material colour times 3.5; pips 0.062 x 0.042 m, 0.078 m apart (`slot_tier_luck.tres`, `slot_line_luck.tres`); the band keeps its additive glow; the pull word and counter at the band's middle, y 1.745, OVERDOSE at its 1.8 times size (`slot_cues.tres`) · kept 2026-12-18
- Vending machine and crate: the panels are the buttons (coffee upper-left as faced, a 3 cm zone, a buy pushes the panel in 3 cm); tray items are the drop models at 0.75 scale, side-on, coffee on the player's left, with the drops' unlit material; the LitFront glow and the crate's Stripe dropped; the lid hinged at the top back edge, 70 degrees; both nav carves unchanged (`src/economy/vending_machine.tscn`, `src/economy/ammo_crate.tscn`) · kept 2026-12-18
