# Story 057: SMG and shotgun: the artist's models in first person

> **Epic**: Last Dose
> **Status**: In Progress
> **Layer**: N/A (minimal)
> **Type**: Visual/Feel
> **Estimate**: M
> **Manifest Version**: N/A (minimal — no control manifest)
> **Last Updated**: 2026-12-15

## Context

**GDD**: `design/game-brief.md`
**Requirement**: Brief MVP features 1 (the SMG and shotgun), 12 (first-person arms with a reload animation) and 33 (Overdose: a glow that pulses with the heart).

**Why**: The second step of the art branch's guns (merged 0b83a64), after the pistol set the steps (story 056).

**What is known:**
- `SMG.glb` (0.21 m long) and `Shotgun.glb` (0.84 m) are one mesh each, at true size, with the artist's textures.
- Today they use `enemy_smg.fbx` and `enemy_shotgun.fbx` with the `bot.tres` override (`Gun_smg`, `Gun_shotgun` in `viewmodel.tres`).
- The shotgun reloads shell by shell (`shell_reload`, `shell_*`, `shell_cycle_seconds`) and pumps.

**ADR Governing Implementation**: N/A (minimal — no ADRs)
**ADR Decision Summary**: N/A (minimal — no ADRs)
**ADR Version**: N/A (minimal — no ADRs)

**Engine**: Godot 4.7 | **Risk**: HIGH (4.7 timeline row in `docs/engine-reference/godot/VERSION.md`)
**Engine Notes**: none (no ADR engine-compatibility analysis at minimal).

**Control Manifest Rules (this layer)**: N/A (minimal — no control manifest)

---

## Acceptance Criteria

*From the brief's features 1, 12 and 33, following story 056's steps:*

- [ ] **Both guns in the hands are the artist's models**, with their own textures and no `bot.tres` override. Their colours match the artist's files.
- [ ] **Each sits where its old model sat**: the same size, place and angle on screen, the right hand around the grip, and nothing clipping the camera at +20° field of view.
- [ ] **The SMG's reload lines up**: the magazine stand-in and the left hand's keys meet the new magazine well, start to finish.
- [ ] **The shotgun's shell reload lines up**: each shell goes into the new loading port, and the pump moves where the new model's pump is.
- [ ] **Firing still feels the same**: the SMG's full-auto kick, the shotgun's big kick, sway, and the muzzle flash and bullets from the new muzzles.
- [ ] **An Overdosed SMG and shotgun still glow** and pulse with the heart on the new models (story 032).
- [ ] **Evidence and sign-off.** Before and after screenshots of each gun (idle, mid-reload, firing, Overdosed) in `production/qa/evidence/story-057-smg-and-shotgun-artist-models/`. Abdul's feel sign-off.

---

## Implementation Notes

- Follow the steps in story 056's completion notes.
- Use `src/player/test_range_gun_slots.tscn`, or in a run press 9 (`cheat_add_points`) and roll the slot machine until each gun lands.

---

## Out of Scope

- The enemies' SMG and shotgun and the slot machine's offered guns (story 060).
- The HUD gun icons.

---

## Files

- `assets/data/viewmodel/viewmodel.tres`: `Gun_smg` uses `SMG.glb` (ext `11_smg_glb`), scale 1.6, offset (0, -0.017, -0.003); `Gun_shotgun` uses `Shotgun.glb` (ext `12_shotgun_glb`), scale 0.74, offset (0, -0.003, -0.009); both `model_fix_degrees` (0, 180, 0), `model_rotation_degrees` (0, 0, 0), no `model_material`. The `bot.tres` ext line is removed (nothing uses it now). Reload keys moved: SMG `Key_20`-`Key_22` position.z -0.077 to -0.022; shotgun `Key_33` to (-0.025, -0.097, -0.045)
- New capture scenes: `src/player/test_range_{smg,shotgun}_{reload,fire,hr190}.tscn`, `src/player/game_{smg,shotgun}_bullets.tscn`, `src/run/game_overdose_shotgun.tscn`
- Not changed: `assets/data/weapons/gun_feel.tres` (the flash sits on both new muzzles), both `.glb.import` files (no colour fix)
- Evidence: `production/qa/evidence/story-057-smg-and-shotgun-artist-models/` (46 shots, odd = before, even = after; `iterations/`; `stamp.txt`), `production/qa/evidence/story-057-smg-and-shotgun-artist-models-evidence.md`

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
- Also touches: stories 001 (weapons), 011 (shooting feel), 032 (Overdose), 041 (sway)
