# Story 063: Retire the old gun models and tidy the art files

> **Epic**: Last Dose
> **Status**: In Progress
> **Layer**: N/A (minimal)
> **Type**: Config/Data
> **Estimate**: S
> **Manifest Version**: N/A (minimal — no control manifest)
> **Last Updated**: 2026-12-15

## Context

**GDD**: `design/game-brief.md`
**Requirement**: No brief feature; housekeeping after stories 056-060 and the art branch merge (0b83a64).

**Why**: Once the artist's guns are in, the old models are dead weight in the build. The merge also brought in two working files that are not game assets.

**What is known (2026-12-15):**
- **Old models, still used until stories 056-060 land:**
  - `assets/art/weapons/enemy_{pistol,smg,shotgun}.fbx`;
  - `assets/third_party/quaternius_ultimate_gun_pack/` (`Revolver_3`, `AssaultRifle2_1`, `Bullpup_2`, `SniperRifle_4`, with `src/editor/linear_albedo_post_import.gd` as their import script);
  - `assets/third_party/quaternius_poly_pizza/Grenade_Launcher.glb` and `assets/art/weapons/grenade_launcher/*.tres`.

  `enemy_kayu.fbx`, the melee enemy's bat, stays.
- **The UV sheet:** `assets/art/weapons/Grenade Launcher.png` is the artist's UV layout sheet.
- **`src/run/art_test_UI.tscn`** is the artist's copy of `game.tscn` from before stories 035-043. It falls further behind with every change to the game scene.
- **The re-saved data files:** the merge had 16 data files the artist's editor re-saved without meaning to. Some lists were written as `null`, which would have emptied them; main's versions were kept.
- **Credits:** `assets/credits.md` lists the third-party packs.

**ADR Governing Implementation**: N/A (minimal — no ADRs)
**ADR Decision Summary**: N/A (minimal — no ADRs)
**ADR Version**: N/A (minimal — no ADRs)

**Engine**: Godot 4.7 | **Risk**: HIGH (4.7 timeline row in `docs/engine-reference/godot/VERSION.md`)
**Engine Notes**: none (no ADR engine-compatibility analysis at minimal).

**Control Manifest Rules (this layer)**: N/A (minimal — no control manifest)

---

## Acceptance Criteria

*Housekeeping after stories 056-060:*

- [ ] **Nothing uses the old gun models**: a search of `src/` and `assets/data/` finds no reference to them. They move to `.scratch/retired/` with their `.import` files, as story 035 did. The same goes for `linear_albedo_post_import.gd` (with its `.uid`) and the launcher's four matte materials, if nothing else uses them.
- [ ] **`assets/credits.md` is right**: packs no longer shipped are dropped or marked retired, and the artist's guns and carpark are credited as Abdul wants.
- [ ] **The UV sheet is out of the game files**: `Grenade Launcher.png` moves to where the artist keeps source files, or to `.scratch/`, and the build no longer imports it.
- [ ] **`art_test_UI.tscn` can't fall behind**: deleted, or rebuilt as a scene inherited from `game.tscn`, as the artist prefers.
- [ ] **The artist has a one-page note** on what to commit: their art, levels and import files. It covers not committing `assets/data/` files the editor re-saved, and checking `git status` before a commit. It is linked from the epic.
- [ ] **The build still loads clean**: a headless import and a load of every scene show no missing-resource errors. The smoke check passes, and the web export is smaller by the retired files.

---

## Implementation Notes

- Run this after stories 056-060, or the game loses models it still uses.
- Moving a file outside the editor: move its `.import` and `.uid` with it (`.claude/rules/scene-files.md`).

---

## Out of Scope

- New art, or changes to how any gun looks.

---

## Files

- Checked, not moved: no game file uses the old models (`grep` of `src/`, `assets/data/`, `assets/art/`); only their own `.import` files name `linear_albedo_post_import.gd`. The move to `.scratch/retired/` waits on Abdul (it removes files from the project)
- `assets/credits.md`: gankdroid's row names the carpark, the eight guns and the grenade; the Quaternius and Poly Pizza rows say they are no longer used and stay until retired
- New: `docs/art/artist-commit-guide.md`, linked from `production/epics/last-dose/EPIC.md`
- Not done (waiting on Abdul or the artist): moving `assets/art/weapons/Grenade Launcher.png`, deleting or rebuilding `src/run/art_test_UI.tscn`
- Smoke check: `production/qa/smoke-2026-12-15.md`

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

---

## Test Evidence

**Story Type**: Config/Data
**Required evidence**: smoke check pass (`production/qa/smoke-[date].md`), advisory.

**Status**: [ ] Not yet created

---

## Dependencies

- Depends on: `story-056-pistol-artist-model.md`, `story-057-smg-and-shotgun-artist-models.md`, `story-058-box-guns-artist-models.md`, `story-059-grenade-launcher-artist-models.md`, `story-060-guns-in-the-world-artist-models.md` (same folder)
