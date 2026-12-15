# Story 056: Pistol: the artist's model in first person

> **Epic**: Last Dose
> **Status**: In Progress
> **Layer**: N/A (minimal)
> **Type**: Visual/Feel
> **Estimate**: M
> **Manifest Version**: N/A (minimal — no control manifest)
> **Last Updated**: 2026-12-15

## Context

**GDD**: `design/game-brief.md`
**Requirement**: Brief MVP features 1 (the guns; the pistol from the start) and 12 (first-person arms with a reload animation).

**Why**: The artist delivered eight gun models on the `art` branch (merged into main as 0b83a64, 2026-12-15). Nothing uses them yet. The pistol goes first: it is in the hands most of the run, and it sets the steps for stories 057-059.

**What is known:**
- `assets/art/weapons/Pistol.glb` is one mesh with the artist's texture (`Pistol_sa_texture_pistol.png`), modelled at true size: 0.16 m long.
- Today the pistol in the hands is `assets/art/weapons/enemy_pistol.fbx` at `model_scale = 1.45` with the grey `bot.tres` override (`Gun_pistol` in `assets/data/viewmodel/viewmodel.tres`). Every placement value there was tuned for that model.
- The GLB imports have no import script (`import_script/path=""`); the Quaternius FBXs needed `linear_albedo_post_import.gd` to stop rendering near black.

**ADR Governing Implementation**: N/A (minimal — no ADRs)
**ADR Decision Summary**: N/A (minimal — no ADRs)
**ADR Version**: N/A (minimal — no ADRs)

**Engine**: Godot 4.7 | **Risk**: HIGH (4.7 timeline row in `docs/engine-reference/godot/VERSION.md`)
**Engine Notes**: none (no ADR engine-compatibility analysis at minimal).

**Control Manifest Rules (this layer)**: N/A (minimal — no control manifest)

---

## Acceptance Criteria

*From the brief's features 1 and 12, and the art branch delivery:*

- [ ] **The pistol in the hands is the artist's model.** `Gun_pistol.model` is `Pistol.glb`, and the `bot.tres` override is gone, so the artist's texture shows. Its colours match the artist's file, not darker or washed out. The completion notes say whether the GLB needed an import fix.
- [ ] **It sits where the old pistol sat.** On screen it has the same size, place and angle as before. The right hand closes around the grip, with no fingers through the frame. Nothing clips the camera at the normal field of view or at the widest heart-rate view (+20°, story 014).
- [ ] **The reload lines up.** The magazine stand-in leaves and enters the new magazine well. The left hand's reload keys and finish keys meet the gun where the new model has its parts. Start to finish, the reload reads like before.
- [ ] **Firing still feels the same.** Kick, recoil, raise and lower, and sway (story 041) are unchanged in feel. The muzzle flash and the bullets (story 042) start at the new model's muzzle.
- [ ] **The rest of the first person still works.** Consuming coffee and cigarettes in the left hand, the dive, slow motion and the death collapse with the gun drop (story 018) all look right with the new pistol.
- [ ] **The steps for the next guns are written down.** The completion notes list the values that changed, in the order they were tuned, and what to check, so stories 057-059 repeat it.
- [ ] **Evidence and sign-off.** Before and after screenshots in `production/qa/evidence/story-056-pistol-artist-model/`: idle, mid-reload, firing and at +20° field of view. Abdul's feel sign-off.

---

## Implementation Notes

- Tune in the editor: `src/player/test_range.tscn` with the pistol drawn. The values are in `ViewmodelGunData`: `model_*`, `hold_position`, `grip_*`, `magazine_*`, `reload_keys` and `finish_keys`.
- True size means `model_scale` near 1.0, not 1.45. Fix the model's axes with `model_fix_degrees` first, then place it.
- If the colours are off, check the GLB's material before adding an import script.

---

## Out of Scope

- The pistol enemies' gun and the slot machine (story 060).
- The HUD gun icon (`assets/art/ui/hud/hud_icon_pistol.png`). It is 2D art the artist has not redrawn.
- A separate magazine mesh: the model is one mesh, so the magazine stays a stand-in.

---

## Files

- `assets/data/viewmodel/viewmodel.tres`: `Gun_pistol` uses `Pistol.glb` (new ext_resource `10_pistol_glb`; the `enemy_pistol.fbx` line removed), no `bot.tres` override; `model_fix_degrees` (0, 180, 0), `model_rotation_degrees` (0, 0, 0), `model_scale` 1.4, `model_offset` (0, -0.0088, -0.009)
- New capture scenes: `src/player/test_range_pistol_fire.tscn`, `src/player/test_range_pistol_dive.tscn`, `src/player/test_range_pistol_reload.tscn`, `src/player/game_pistol_bullets.tscn`
- Not changed: `assets/art/weapons/Pistol.glb.import` (no colour fix needed), `gun_feel.tres` (the pistol's `muzzle_offset` still fits)
- Evidence: `production/qa/evidence/story-056-pistol-artist-model/` (34 shots, odd = before, even = after; `iterations/`; `stamp.txt`), `production/qa/evidence/story-056-pistol-artist-model-evidence.md`

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

---

## Test Evidence

**Story Type**: Visual/Feel
**Required evidence**: tests waived at `qa.level` minimal. Required: the retained before and after screenshots above and Abdul's sign-off.

**Status**: [ ] Not yet created

---

## Dependencies

- Depends on: none (the art branch is merged, 0b83a64)
- Unlocks: `story-057-smg-and-shotgun-artist-models.md`, `story-058-box-guns-artist-models.md`, `story-059-grenade-launcher-artist-models.md`, `story-060-guns-in-the-world-artist-models.md`
- Also touches: stories 004 (viewmodel), 011 (shooting feel), 018 (death drop), 041 (sway), 042 (bullets)
