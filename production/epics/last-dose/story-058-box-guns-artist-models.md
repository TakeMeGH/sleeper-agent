# Story 058: Revolver, assault rifle, LMG and marksman rifle: the artist's models in first person

> **Epic**: Last Dose
> **Status**: In Progress
> **Layer**: N/A (minimal)
> **Type**: Visual/Feel
> **Estimate**: L
> **Manifest Version**: N/A (minimal — no control manifest)
> **Last Updated**: 2026-12-15

## Context

**GDD**: `design/game-brief.md`
**Requirement**: Brief MVP features 29 (four new guns, each with its own model and reload) and 33 (Overdose glow).

**Why**: The art branch (merged 0b83a64) replaces the four free Quaternius models that story 028 used.

**What is known:**
- The new models, one mesh each, at true size: `Revolver.glb` (0.20 m), `Assault_Rifle.glb` (0.80 m), `Machine_gun.glb` (0.98 m) for the LMG, and `Marksman.glb` (0.95 m) for the marksman rifle.
- Today the four use `assets/third_party/quaternius_ultimate_gun_pack/` (`Revolver_3`, `AssaultRifle2_1`, `Bullpup_2`, `SniperRifle_4`) at `model_scale = 0.16`, with `linear_albedo_post_import.gd` fixing their colours.
- Each has its own test range scene: `src/player/test_range_gun_{revolver,assault_rifle,lmg,lmg_firing,marksman}.tscn`.

**ADR Governing Implementation**: N/A (minimal — no ADRs)
**ADR Decision Summary**: N/A (minimal — no ADRs)
**ADR Version**: N/A (minimal — no ADRs)

**Engine**: Godot 4.7 | **Risk**: HIGH (4.7 timeline row in `docs/engine-reference/godot/VERSION.md`)
**Engine Notes**: none (no ADR engine-compatibility analysis at minimal).

**Control Manifest Rules (this layer)**: N/A (minimal — no control manifest)

---

## Acceptance Criteria

*From the brief's features 29 and 33, following story 056's steps:*

- [ ] **All four guns in the hands are the artist's models**, with their own textures and no material override. `Machine_gun.glb` is the LMG and `Marksman.glb` the marksman rifle. No viewmodel entry uses a Quaternius model any more.
- [ ] **Each sits where its old model sat**: the same size, place and angle on screen, the right hand around the grip, and nothing clipping the camera at +20° field of view. The long guns don't cover more of the screen than the old ones did.
- [ ] **Each reload lines up with its new model**: the magazine stand-in, or the revolver's cylinder reload, and the left hand's keys meet the new parts, start to finish.
- [ ] **Firing still feels the same**: each gun's own kick and recoil, sway, and the muzzle flash and bullets from the new muzzles.
- [ ] **An Overdosed gun still glows** and pulses with the heart on each new model (story 032).
- [ ] **Each gun still reads as itself at a glance**, and a player can tell the four apart in the hands.
- [ ] **Evidence and sign-off.** Before and after screenshots of each gun (idle, mid-reload, firing, Overdosed), taken in its test range scene, in `production/qa/evidence/story-058-box-guns-artist-models/`. Abdul's feel sign-off.

---

## Implementation Notes

- Follow the steps in story 056's completion notes. Retune each test range scene's camera framing if the new size moves the gun out of shot.
- Retire nothing here: the weapon box still shows the Quaternius models until story 060, and story 063 retires them.

---

## Out of Scope

- The slot machine's offered guns and reel icons (story 060).
- Removing the Quaternius pack and `linear_albedo_post_import.gd` (story 063).

---

## Files

- `assets/data/viewmodel/viewmodel.tres`: `Gun_revolver` (`Revolver.glb`, ext `16_revolver_glb`, scale 1.4, offset (0, 0.0122, -0.03)), `Gun_assault_rifle` (`Assault_Rifle.glb`, `17_ar_glb`, 1.03, (0, -0.008, -0.02)), `Gun_lmg` (`Machine_gun.glb`, `18_lmg_glb`, 0.65, (0, 0.0323, -0.0126)), `Gun_marksman_rifle` (`Marksman.glb`, `19_marksman_glb`, 0.85, (0, -0.037, 0.0208)); all `model_fix_degrees` (0, 180, 0), `model_rotation_degrees` (0, 0, 0); the `q_rev`, `q_ar`, `q_lmg`, `q_mk` ext lines removed. Keys moved: `REV_33` z 0.014 to 0.001; `LMG_20`-`LMG_22` z 0.198 to -0.016
- `assets/data/weapons/gun_feel.tres`: `muzzle_offset.z` revolver -0.31 to -0.238, LMG -0.393 to -0.427
- New capture scenes: `src/player/test_range_{revolver,assault_rifle,lmg,marksman}_{reload,fire,hr190}.tscn`, `src/run/game_overdose_{revolver,assault_rifle,lmg,marksman}.tscn`
- Not changed: the four `.glb.import` files (no colour fix)
- Evidence: `production/qa/evidence/story-058-box-guns-artist-models/` (82 shots, odd = before, even = after, 81-82 contact sheets; `stamp.txt`), `production/qa/evidence/story-058-box-guns-artist-models-evidence.md`

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

---

## Test Evidence

**Story Type**: Visual/Feel
**Required evidence**: tests waived at `qa.level` minimal. Required: the retained screenshots above and Abdul's sign-off.

**Status**: [ ] Not yet created

---

## Dependencies

- Depends on: `story-056-pistol-artist-model.md` (same folder)
- Also touches: stories 028 (new guns), 032 (Overdose), 041 (sway)
