# Story 060: Guns in the world: the slot machine, the tossed gun and the enemies' guns

> **Epic**: Last Dose
> **Status**: In Progress
> **Layer**: N/A (minimal)
> **Type**: Visual/Feel
> **Estimate**: M
> **Manifest Version**: N/A (minimal — no control manifest)
> **Last Updated**: 2026-12-15

## Context

**GDD**: `design/game-brief.md`
**Requirement**: Brief MVP features 20 (human enemy models with weapon props), 26 (a replaced gun is tossed away) and 31 (the slot machine's gun icons and offered gun).

**Why**: Stories 056-059 put the artist's guns in the hands. The same guns also show in the world, still as the old models.

**What is known:**
- The slot machine shows each gun as `world_model` in `assets/data/economy/weapon_box.tres`. Its reel icons are rendered from that model (`slot_reels.gd`, `_icon_cache`). Today the models are `enemy_smg.fbx`, `enemy_shotgun.fbx`, the four Quaternius FBXs and the Poly Pizza launcher.
- A tossed gun copies the viewmodel's gun model (`gun_toss.gd`: `viewmodel.get_gun_model`), so it follows stories 056-059 without changes here. This story only checks it.
- Ranged enemies hold `prop_scene` from `assets/data/enemies/ranged_{pistol,smg,shotgun}.tres` (`enemy_*.fbx`, with `prop_*` and `hand_*` placement). The boss holds `enemy_smg.fbx` from `assets/data/enemies/visual_boss.tres`.
- The melee enemy's bat (`enemy_kayu.fbx`) has no new model and stays.

**ADR Governing Implementation**: N/A (minimal — no ADRs)
**ADR Decision Summary**: N/A (minimal — no ADRs)
**ADR Version**: N/A (minimal — no ADRs)

**Engine**: Godot 4.7 | **Risk**: HIGH (4.7 timeline row in `docs/engine-reference/godot/VERSION.md`)
**Engine Notes**: none (no ADR engine-compatibility analysis at minimal).

**Control Manifest Rules (this layer)**: N/A (minimal — no control manifest)

---

## Acceptance Criteria

*From the brief's features 20, 26 and 31:*

- [ ] **The slot machine offers the artist's guns.** For all seven box guns (SMG, shotgun, revolver, assault rifle, LMG, marksman rifle, grenade launcher), the offered gun is the artist's model, at a size that fits the machine, with its texture.
- [ ] **The reel icons show the artist's guns**, and every gun can still be told apart at a glance on the reels, in each tier colour.
- [ ] **A tossed gun is the artist's model**, at true size, tumbling and landing like before (stories 025 and 039).
- [ ] **Ranged enemies hold the artist's guns.** Pistol, SMG and shotgun enemies hold `Pistol.glb`, `SMG.glb` and `Shotgun.glb`, fitted in the hand through their idle, run, aim and attack animations: no gun floating off the hand or through the body.
- [ ] **The boss holds the artist's SMG**, fitted the same way.
- [ ] **Enemy muzzle flashes and bullets start at the new muzzles** (story 042).
- [ ] **Evidence and sign-off.** Screenshots in `production/qa/evidence/story-060-guns-in-the-world-artist-models/`:
  - the slot machine offering each gun, or one contact sheet;
  - the reels mid-spin;
  - a tossed gun on the floor;
  - an enemy of each gun type aiming;
  - the boss.

  Abdul's sign-off.

---

## Implementation Notes

- The slot machine captures (`src/run/game_box_*.tscn`, `box_capture.gd`) show the offer and the reels. The enemy captures from story 020 show enemies aiming.
- Enemy guns are scaled to the enemy body, not to the first-person view: retune `prop_position`, `prop_scale`, `hand_position` and `hand_rotation_degrees` per gun.

---

## Out of Scope

- The guns in the hands (stories 056-059).
- The melee enemy's bat.
- Retiring the old models (story 063).

---

## Files

- `assets/data/economy/weapon_box.tres`: all seven `world_model` entries point at the artist's GLBs (ext `a_smg`, `a_sg`, `a_rev`, `a_ar`, `a_lmg`, `a_mk`, `a_gl`); the old ext lines (`11_msmg`, `12_msg`, `13_bot`, `q_*`, `m_gl`) and the SMG/shotgun `world_material` removed; SMG (0, 0, -40) and launcher (0, 180, 0) `world_rotation_degrees` dropped; `world_length` 0.65 kept
- New wrapper scenes (GLB + `muzzle_tip`, placed in the old FBX's palm frame): `src/weapons/held/enemy_pistol.tscn`, `enemy_smg.tscn`, `enemy_shotgun.tscn`
- New material: `assets/art/materials/enemy_guns_a.tres` (the artist's shared gun texture)
- `assets/data/enemies/ranged_{pistol,smg,shotgun}.tres`: `prop_scene` to the wrappers, `hand_scale = 1.0`
- `assets/data/enemies/visual_ranged.tres`: `prop_material` to `enemy_guns_a.tres`
- `assets/data/enemies/visual_boss.tres`: `held_prop_scene` to `enemy_smg.tscn`, `prop_material` to `enemy_guns_a.tres`, unused ext lines removed, `held_prop_scale = 1.0`
- New capture scenes: `src/run/game_enemy_gun_{pistol,smg,shotgun,boss}.tscn`
- Not changed: `gun_toss.gd` (the tossed gun follows the hand model), the melee bat
- Evidence: `production/qa/evidence/story-060-guns-in-the-world-artist-models/` (01-05, 07-10, 12; `stamp.txt`), `production/qa/evidence/story-060-guns-in-the-world-artist-models-evidence.md`

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

---

## Test Evidence

**Story Type**: Visual/Feel
**Required evidence**: tests waived at `qa.level` minimal. Required: the retained screenshots above and Abdul's sign-off.

**Status**: [ ] Not yet created

---

## Dependencies

- Depends on: `story-056-pistol-artist-model.md` (the import and colour check). The tossed-gun check needs stories 057-059 done first.
- Also touches: stories 019 (ranged gun variants), 020 (enemy models), 025 (gun slots), 030-031 (slot machine)
