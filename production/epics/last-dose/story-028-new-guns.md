# Story 028: New guns: revolver, assault rifle, LMG, marksman rifle

> **Epic**: Last Dose
> **Status**: Complete
> **Layer**: N/A (minimal)
> **Type**: Visual/Feel
> **Estimate**: L
> **Manifest Version**: N/A (minimal — no control manifest)
> **Last Updated**: 2026-11-30

## Context

**GDD**: `design/game-brief.md`
**Requirement**: Brief MVP feature 29

**ADR Governing Implementation**: N/A (minimal — no ADRs)
**ADR Decision Summary**: N/A (minimal — no ADRs)
**ADR Version**: N/A (minimal — no ADRs)

**Engine**: Godot 4.7 | **Risk**: HIGH
**Engine Notes**: none (no ADR engine-compatibility analysis at minimal)

**Control Manifest Rules (this layer)**: N/A (minimal — no control manifest)

---

## Acceptance Criteria

*From the brief's MVP list ("New guns…"):*

**Rules**

- [ ] Four new player guns, each with its own gun data. All four are in story 027's box pool, none in the starting loadout and none carried by enemies:
  - **Revolver**: semi-automatic, heavy damage per shot, strong pushback, 6 rounds, slow round-by-round reload.
  - **Assault rifle**: full-automatic, medium damage and fire rate, 30 rounds.
  - **LMG**: full-automatic, a large magazine (100), a very slow reload.
  - **Marksman rifle**: semi-automatic, high damage, slow fire rate, tight spread, a small magazine.
- [ ] Each fills a role the SMG, the shotgun and the others do not; no gun beats every other gun at every range. The completion notes list each gun's shots-to-kill on each enemy type, as a sanity check.
- [ ] Each uses limited spare ammo, refilled by story 025's general ammo pickup and story 026's ammo crate.
- [ ] Hits, kills, pushback, points (story 024) and heart-rate aim effects (spread and tremor) work the same for each.

**Feel**

- [ ] Each gun has its own recoil, camera kick and shake (story 011's feel set), muzzle flash size and shot sound, and each reads as its own gun with eyes closed:
  - Revolver: a big kick and a long tail.
  - Assault rifle: a steady chatter and a light kick.
  - LMG: a heavy, low thump, with a kick that climbs during a burst and settles after it.
  - Marksman rifle: a sharp crack and a strong single kick.
- [ ] Each gun has its own model, viewmodel mount and grip: the arms hold it properly, nothing clips through the near plane, and it sits right through recoil.
- [ ] Each has a reload motion and reload sound parts timed to its reload time; the revolver loads round by round like the shotgun.
- [ ] Each has a short name and a HUD label or icon for story 025's slots and story 027's box, and a rarity class and weight for the box.
- [ ] Every value is in data.

---

## Implementation Notes

- **Models**: the Quaternius Ultimate Gun Pack (CC0) has these four kinds; two of its models are already in `assets/third_party/quaternius_ultimate_gun_pack/`. Downloading the full pack is the person's to do (Claude does not download files without asking). Once it is there, import the four models into that folder and keep its licence entry. Until then, use tinted, rescaled placeholder models; the model criterion stays open until real ones are in.
- **Sounds**: `assets/third_party/free_firearm_sound_library/layers/` has only pistol, shotgun and SMG layers. Build the new shots from those (pitch, layering, tails) until better ones are found, and say so in the completion notes.
- Behaviour is data: `GunData` already covers automatic fire, magazines, spare ammo, spread, pushback and shell-by-shell reloads (`shell_load_time`). Add code only if a gun needs something it lacks.
- Tune in story 001's test range against story 019's enemy kinds.

---

## Out of Scope

- Story 027: the box itself. Story 025: slots and ammo pickup. Giving enemies the new guns.

---

## Files

- `assets/data/weapons/revolver.tres`
- `assets/data/weapons/assault_rifle.tres`
- `assets/data/weapons/lmg.tres`
- `assets/data/weapons/marksman_rifle.tres`
- `assets/data/weapons/gun_feel.tres`
- `assets/data/viewmodel/viewmodel.tres`
- `assets/data/audio/audio_config.tres`
- `assets/data/economy/weapon_box.tres`
- `assets/third_party/quaternius_ultimate_gun_pack/Revolver_3.fbx`
- `assets/third_party/quaternius_ultimate_gun_pack/AssaultRifle2_1.fbx`
- `assets/third_party/quaternius_ultimate_gun_pack/Bullpup_2.fbx`
- `assets/third_party/quaternius_ultimate_gun_pack/SniperRifle_4.fbx`
- `assets/credits.md`
- `src/editor/linear_albedo_post_import.gd`
- `assets/art/materials/gun_revolver.tres`
- `assets/art/materials/gun_assault_rifle.tres`
- `assets/art/materials/gun_lmg.tres`
- `assets/art/materials/gun_marksman.tres`
- `src/audio/gun_audio_data.gd`
- `src/audio/sfx_player.gd`
- `src/player/test_range.gd`
- `src/player/test_range_gun_revolver.tscn`
- `src/player/test_range_gun_assault_rifle.tscn`
- `src/player/test_range_gun_lmg.tscn`
- `src/player/test_range_gun_marksman.tscn`
- `src/player/test_range_gun_lmg_firing.tscn`
- `src/player/test_range_gun_slots.tscn`

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

---

## Test Evidence

**Story Type**: Visual/Feel
**Required evidence**: a retained screenshot of each new gun held in first person and one mid-recoil, in `production/qa/evidence/story-028-new-guns/`, plus sign-off in `production/qa/evidence/story-028-new-guns-evidence.md`.

**Status**: [x] Created — `production/qa/evidence/story-028-new-guns-evidence.md` (6 screenshots re-captured with the Quaternius models, probe 41/41, stamp; both sign-off rows ticked 2026-11-30)

---

## Dependencies

- Depends on: `story-011-shooting-feel.md`, `story-012-audio.md`, `story-025-three-gun-slots.md` (same folder)
- Unlocks: the full pool of `story-027-weapon-box.md` (same folder)

## Calls beyond the design

- The four guns: revolver, assault rifle, LMG, marksman rifle · chosen 2026-11-29 (story creation)
- Player-only: enemies keep their pistol, shotgun and SMG · chosen 2026-11-29 (story creation)
- Revolver: damage 40, 2.5 shots/s, semi-auto, spread 1°, range 80, pushback 3, 6 rounds, spare 30 (max 60), 0.55 s per round (3.3 s full) (`assets/data/weapons/revolver.tres`) · kept 2026-11-30
- Assault rifle: damage 20, 8.5/s, auto, spread 1.2°, pushback 1.2, 30 rounds, spare 90 (max 180), reload 2.2 s (`assault_rifle.tres`) · kept 2026-11-30
- LMG: damage 14, 11/s, auto, spread 3°, pushback 1.4, 100 rounds, spare 200 (max 300), reload 5.5 s; its kick climbs during a burst through the existing accumulator (`lmg.tres`, `gun_feel.tres`) · kept 2026-11-30
- Marksman rifle: damage 80, 1.2/s, semi-auto, spread 0.25° (so heart-rate spread applies), range 300, pushback 2.5, 5 rounds, spare 25 (max 40), reload 2.6 s (`marksman_rifle.tres`) · kept 2026-11-30
- Shots to kill at close range (melee / pistol / shotgun / SMG gunman / boss with armour): revolver 2/1/2/1/23, rifle 3/2/3/2/45, LMG 4/3/4/3/65, marksman 1/1/1/1/12; for reference the shotgun 1/1/1/1/8, SMG 5/3/5/3/75, pistol 2/2/2/2/36 (`production/qa/evidence/story-028-new-guns/probe.txt`) · measured 2026-11-30
- Box pool weights and rarity: revolver 2.5 and rifle 2.5 (rarity 0), LMG 1.0 and marksman 1.2 (rarity 1), next to the SMG 3 and shotgun 2 (`assets/data/economy/weapon_box.tres`) · kept 2026-11-30
- Models: Quaternius Ultimate Gun Pack `Revolver_3`, `AssaultRifle2_1` (M4), `Bullpup_2` for the LMG (the pack has no LMG) and `SniperRifle_4`, in first person and in the box (`assets/third_party/quaternius_ultimate_gun_pack/`, `viewmodel.tres`, `weapon_box.tres`); they replace the tinted enemy-gun placeholders · kept 2026-11-30
- Model fit: each grip sits where the reference gun's grip sits (revolver on the pistol's, rifle and LMG on the SMG's, marksman's stock wrist on the shotgun's), scales 0.17 / 0.16 / 0.15 / 0.13, muzzle offsets at each model's tip (`viewmodel.tres`, `gun_feel.tres`) · kept 2026-11-30
- The pack's material colours are converted from linear to sRGB at import (`src/editor/linear_albedo_post_import.gd`, set on the four `.fbx.import` files), so the guns show the pack's greys and browns instead of near black · kept 2026-11-30
- Sound recipes from the existing takes: revolver = pistol at 0.7 pitch + shotgun tail + thump; rifle = SMG at 0.85 + short SMG tail; LMG = SMG at 0.55 + pistol tail at 0.6 + thump; marksman = shotgun close at 1.35 + pistol tail at 0.8; reload parts reuse existing clips (the revolver reload ends with the shotgun pump motion and a slide rack, both placeholders) (`audio_config.tres`) · kept 2026-11-30

## Completion Notes

- **Completed**: 2026-11-30.
- **Criteria**: 9/9 passing.
  - **Rules (1-4)**: covered by `.scratch/probes/p028.gd` (41/41).
  - **Labels and data (8, 9)**: seen in screenshots 01-06 and in the data files.
  - **Model, mount and grip (6)**: seen in screenshots 01-06 (re-captured with the Quaternius models), and the person tried the guns in the game.
  - **Feel, sound and reload (5, 7)**: signed off by the person. Feel, sound and grip were approved on the placeholders; the real models were approved after trying them ("commit it and close it").
- **Deviations** (advisory):
  - **The LMG is a bullpup**: `Bullpup_2` stands in, because the Quaternius pack has no LMG.
  - **Guns scaled up to the hand**: the pack's grips are short for the arms' hand. The revolver is about 1.5x the pistol's length, and the rifles' stocks run off the lower right of the screen.
  - **Reload not refitted**: the free hand's reload keys and the magazine/shell props are not refitted to the new models.
  - **Placeholder sounds**: the sounds are pitch and layer variants of the existing takes.
  - **Unused tints**: the old tint materials `assets/art/materials/gun_*.tres` are unused (not deleted).
  - **Editor script in the export**: the import script `src/editor/linear_albedo_post_import.gd` is packed into the web export. It is only referenced from `.import` metadata and never loaded in game.
- **Test Evidence**:
  - Tests waived at qa.level minimal.
  - `production/qa/evidence/story-028-new-guns-evidence.md`: screenshots 01-06, probe.txt 41/41, stamp.txt (26 files), both sign-off rows ticked.
  - Regressions after the swap: p025 41/41, p027 47/49 (the two known navmesh failures on top of the box).
- **Run result**: OBSERVED in `production/qa/evidence/story-028-new-guns/` 01-06:
  - each new gun in hand at the same angle and framing as the pistol, SMG and shotgun;
  - the LMG's muzzle flash at the tip mid-burst;
  - the slot row with the new names.

  The weapon box with each new model was checked in captures that were not kept. The game launches clean, and the web build was uploaded to itch (build #2548208).
- **Reviewed by**: self, no independent review (solo mode; QL-TEST-COVERAGE and LP-CODE-REVIEW skipped).
- **Committed**: yes, on the person's "commit it".
