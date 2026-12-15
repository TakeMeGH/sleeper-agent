# Story 059: Grenade launcher and its grenade: the artist's models

> **Epic**: Last Dose
> **Status**: In Progress
> **Layer**: N/A (minimal)
> **Type**: Visual/Feel
> **Estimate**: M
> **Manifest Version**: N/A (minimal — no control manifest)
> **Last Updated**: 2026-12-15

## Context

**GDD**: `design/game-brief.md`
**Requirement**: Brief MVP features 36 (the grenade launcher; its grenades arc and explode) and 33 (Overdose glow).

**Why**: The art branch (merged 0b83a64) brings the artist's launcher and grenade, replacing the Poly Pizza model that story 035 used.

**What is known:**
- `Grenade_Launcher.glb` (0.75 m long) and `Grenade_Launcher_grenade.glb` (about 6 cm) are one mesh each, with the artist's texture. `Grenade Launcher.png` beside them is the artist's UV layout sheet, not a texture (story 063 moves it).
- Today the launcher is `assets/third_party/quaternius_poly_pizza/Grenade_Launcher.glb`, with four matte materials swapped in at import (`assets/art/weapons/grenade_launcher/{body,chambers,dark,wood}.tres`). It has its own reload keys (`Key_gl_*`) and a reload lean (`reload_pose_*`).
- Today's grenade in flight is built from primitives in `src/weapons/grenade.tscn` (a shell, nose and band, a blink light, a trail and a launch puff).
- Story 035 left two things open: the drum does not swing open (one mesh), and the feel sign-off.

**ADR Governing Implementation**: N/A (minimal — no ADRs)
**ADR Decision Summary**: N/A (minimal — no ADRs)
**ADR Version**: N/A (minimal — no ADRs)

**Engine**: Godot 4.7 | **Risk**: HIGH (4.7 timeline row in `docs/engine-reference/godot/VERSION.md`)
**Engine Notes**: none (no ADR engine-compatibility analysis at minimal).

**Control Manifest Rules (this layer)**: N/A (minimal — no control manifest)

---

## Acceptance Criteria

*From the brief's features 36 and 33, following story 056's steps:*

- [ ] **The launcher in the hands is the artist's model**, with its texture. The four matte materials are no longer swapped in.
- [ ] **It sits where the old launcher sat**: the same size, place and angle on screen, the right hand around the grip, and nothing clipping the camera at +20° field of view.
- [ ] **Its reload lines up**: the `Key_gl_*` keys and the reload lean meet the new drum and grip, start to finish. The drum still doesn't swing open (one mesh); the completion notes say whether the artist will split it.
- [ ] **The grenade in flight is the artist's grenade.** `grenade.tscn`'s body shows `Grenade_Launcher_grenade.glb` instead of the primitive shell, nose and band. Its blink light, trail and launch puff still work, and its size matches the launcher's bore.
- [ ] **The arc and the blast are unchanged**: the same flight, impact, blast and self-blast heart effect (story 035), and blasts still shove props (story 036).
- [ ] **An Overdosed launcher still glows** and pulses with the heart (story 032).
- [ ] **Evidence and sign-off.** Before and after screenshots (idle, mid-reload, a grenade in flight, Overdosed) in `production/qa/evidence/story-059-grenade-launcher-artist-models/`. Abdul's feel sign-off.

---

## Implementation Notes

- Tune in `src/player/test_range_gun_grenade_launcher.tscn` and `..._reload.tscn`. The flight captures `src/run/game_grenade_flying.tscn` and `game_grenade_arc.tscn` show the grenade in the air.
- `grenade.tscn` is scene-first: instance the GLB under `Body` and keep the node paths the script uses (`body`, `blink_light`, `trail`, `launch_puff`).

---

## Out of Scope

- The slot machine's launcher (story 060).
- A drum that swings open: it needs the artist to split the mesh.
- Retiring the Poly Pizza model and its four materials (story 063).

---

## Files

- `assets/data/viewmodel/viewmodel.tres`: `Gun_grenade_launcher` uses `Grenade_Launcher.glb` (ext `20_gl_glb`; the Poly Pizza `q_gl` line removed, so no viewmodel gun uses a third-party model), fix (0, 180, 0), rotation (0, 12, 0) kept, scale 0.5, offset (0.064, -0.008, 0.073); keys `Key_gl_r1`, `r5`, `r6`, `f1`, `f2`, `f3` moved by (+0.02, +0.02, +0.04); `reload_pose_*` unchanged
- `src/weapons/grenade.tscn`: `Body/Shell`, `Body/Nose`, `Body/Band` and their six sub_resources replaced by `Body/Model`, an instance of `Grenade_Launcher_grenade.glb` (ext `3_grenade_glb`), rotation (-1.5708, 0, 0), scale 0.5; `BlinkLight`, `Trail`, `LaunchPuff` and the node paths unchanged
- New capture scenes: `src/player/test_range_grenade_launcher_{reload,fire,hr190}.tscn`, `src/run/game_grenade_close.tscn`, `src/run/grenade_closeup_capture.tscn`
- Not changed: `gun_feel.tres` (flash 0.8 cm off, inside the 1 cm line), the Poly Pizza launcher, its `.import` and its four matte materials (story 063 retires them)
- Evidence: `production/qa/evidence/story-059-grenade-launcher-artist-models/` (40 shots, odd = before, even = after; `stamp.txt`), `production/qa/evidence/story-059-grenade-launcher-artist-models-evidence.md`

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
- Also touches: stories 035 (grenade launcher), 036 (blasts shove props), 032 (Overdose)
