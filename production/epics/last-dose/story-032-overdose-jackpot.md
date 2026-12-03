# Story 032: Overdose: the rare jackpot that upgrades the gun

> **Epic**: Last Dose
> **Status**: Complete
> **Layer**: N/A (minimal)
> **Type**: Integration
> **Estimate**: M
> **Manifest Version**: N/A (minimal — no control manifest)
> **Last Updated**: 2026-12-04

## Context

**GDD**: `design/game-brief.md`
**Requirement**: Brief MVP feature 33
*(Reference: Pack-a-Punch in Call of Duty: Zombies, which gives more damage, a bigger magazine, more ammo, a new name, a new look and a special round. Behaviour to match in spirit; the look, name and sounds are Last Dose's own.)*

**ADR Governing Implementation**: N/A (minimal — no ADRs)
**ADR Decision Summary**: N/A (minimal — no ADRs)
**ADR Version**: N/A (minimal — no ADRs)

**Engine**: Godot 4.7 | **Risk**: HIGH
**Engine Notes**: none (no ADR engine-compatibility analysis at minimal)

**Control Manifest Rules (this layer)**: N/A (minimal — no control manifest)

---

## Acceptance Criteria

*From the brief's MVP list ("Overdose…"):*

**Rules**

- [ ] A **jackpot** is two or more full lines of the winning gun: two rows, a row and a diagonal, both diagonals (an X), or all nine the same. It is the rarest grade: 3 % at level 0 of story 033's Line Luck, in data. It replaces story 030's stand-in, where a jackpot counted as a line.
- [ ] A jackpot gives the won gun the **Overdose** grade, the top grade. It replaces any pair or line boost. Values in data:
  - damage ×2;
  - magazine ×1.5, rounded up;
  - max spare ×2.5;
  - it arrives with a full magazine and full spare.
- [ ] **Piercing.** An Overdosed gun's shots pass through enemies.
  - Each ray or pellet goes on through up to 2 more enemies after the first (in data), dealing ×0.7 damage to each one after the first (in data).
  - It counts each enemy once, however many of its colliders the ray crosses.
  - Walls, props and the boss's armour plates stop it. Armour takes the hit as a normal hit (story 008).
- [ ] An Overdosed gun keeps the grade until it is tossed. Pulling the same carried gun again never lowers it; a later jackpot on it only refills it.
- [ ] A jackpot on a carried gun Overdoses it where it is: no slot changes, it fills up, and the take prompt reads "OVERDOSE <GUN>".
- [ ] The Overdosed gun has a new name, "OVERDOSED <GUN>" (for example "OVERDOSED SMG"). The offer label, story 025's name banner and the HUD slot all use it; the HUD slot may shorten it to a mark beside the short name.
- [ ] The pistol can never be Overdosed (it never shows on the reels).

**Feel**

- [ ] **The jackpot on the cabinet.**
  - Every bulb flashes wildly, and the counted lines trace one after another, faster than story 031's line cue.
  - "OVERDOSE" fills the cabinet, and a jackpot fanfare plays that is longer and bigger than story 031's T5 sting.
  - A burst of light and particles comes from the cabinet, and the camera shakes harder than a line does.
- [ ] **In hand.**
  - The Overdosed gun's viewmodel has a glowing tint in the Overdose colour (its own colour, apart from the five tier colours), and the glow **pulses with the player's heart rate** (story 002).
  - Its shots get a coloured tracer and muzzle flash, and the gunshot gets a lower, heavier layer.
  - A pierced enemy shows a second impact on the far side.
- [ ] Taking it plays the name banner "OVERDOSED SMG" with its own sting, and the HUD slot glows in the Overdose colour.
- [ ] Every value is in data: the jackpot rule, boosts, pierce count and falloff, the name format, colour, pulse, tracer, fanfare and shake.

---

## Implementation Notes

- The jackpot grade and the grid that shows it come from story 030's outcome-first pull (`slot_pull.gd`). Add the grade and its grid rule there: two or more full lines of the winner, and the winner still strictly the most icons (always true here).
- Overdose is one more grade on the `Gun` instance (story 030). It adds a magazine multiplier and a pierce flag on top of the damage and spare multipliers.
- **Piercing in `gun.gd` `_fire_ray`.** After a hit on a damageable body, cast again from just past the hit point along the same direction. Exclude every body already hit by this ray, and stop at the first non-damageable hit or at the pierce cap. Emit `shot_hit` for each hit so story 011's blood and hit feedback and story 024's points work unchanged.
- The heart pulse can read the heart rate the same way story 014's vignette does. Do not add a second heart-rate source.
- The tint is a viewmodel material override (a next-pass or emissive layer) on the gun mesh only, never the arms.
- Synthesize a placeholder fanfare, an Overdose sting and a heavy shot layer into `assets/audio/sfx/synth/`.

---

## Out of Scope

- Story 030: the plain, pair and line grades. Story 031: the base cues. Story 033: Line Luck raising the jackpot chance.
- Per-gun special rounds (for example fire or explosive). Every Overdosed gun pierces.
- Overdosing a gun any way other than the slot machine.

---

## Files

- `src/economy/slot_pull.gd` (jackpot grid: 2+ full winner lines from 11 weighted shapes; `evaluate` uses `jackpot_min_lines`)
- `src/economy/weapon_box_data.gd` (jackpot shapes and weights, `jackpot_min_lines`, `overdose_prompt_format`, `overdosed_name_format`, `get_overdosed_name`, offer label)
- `src/economy/weapon_box.gd` (take prompt "OVERDOSE <GUN>" / "TAKE OVERDOSED <GUN>")
- `src/economy/slot_cues.gd`, `src/economy/slot_cues_data.gd`, `assets/data/economy/slot_cues.tres` (the cabinet jackpot: bulb flash, fast line trace, "OVERDOSE" word, fanfare, burst on every jackpot, pooled particles, harder shake)
- `src/weapons/gun.gd` (`get_magazine_size`, `is_overdosed`, rounding fix D6, piercing loop in `_fire_ray`)
- `src/weapons/gun_slots_data.gd`, `assets/data/weapons/gun_slots.tres` (Overdose multipliers, magazine and pierce arrays, `apply_grade`, `get_gun_name`, `overdose_slot_mark`, `overdose_feel`)
- `src/weapons/weapon_holder.gd` (grade boosts through `apply_grade`, arrives full)
- `src/weapons/overdose_feel.gd`, `src/weapons/overdose_feel_data.gd`, `assets/data/weapons/overdose_feel.tres` (new: the glow, the heart pulse, tracers, muzzle tint, far-side impact)
- `src/weapons/overdose_glow.gdshader` (new: additive rim-and-fill glow overlay)
- `src/weapons/gun_feel.gd` (`flash_tint`)
- `src/player/player.tscn` (the OverdoseFeel node under Head/Camera3D)
- `src/audio/sfx_player.gd` (the heavy shot layer ring, the Overdose sting)
- `src/ui/hud/hud.gd` (Overdosed slot name and glow, the banner in the Overdose colour)
- `assets/audio/sfx/synth/sfx_slot_jackpot.wav`, `sfx_overdose_sting.wav`, `sfx_overdose_shot_layer.wav` (new placeholders)
- `src/run/overdose_capture.gd`, `src/run/game_overdose_{hand,pierce,pierce_side,banner,muzzle}.tscn`, `src/run/game_cue_jackpot{,_burst}.tscn`, `src/run/slot_capture.gd` (capture drivers and scenes)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

---

## Test Evidence

**Story Type**: Integration
**Required evidence**: tests are waived at `qa.level` minimal (advisory). The jackpot, the Overdosed gun and the piercing are player-observable, so retained screenshots are still required in `production/qa/evidence/story-032-overdose-jackpot/`: a jackpot grid with "OVERDOSE", the Overdosed gun in hand with its glow, a shot piercing two enemies, and the "OVERDOSED" banner.

**Status**: [x] Created: screenshots 01-06 (with 03b) and `probe.txt` (p032 27/27) and `regressions.txt` in `production/qa/evidence/story-032-overdose-jackpot/`; tests waived at qa.level minimal

---

## Dependencies

- Depends on: `story-030-slot-machine.md`, `story-031-slot-machine-feel-and-sound.md` (same folder)
- Unlocks: None

## Calls beyond the design

- The Overdose upgrade gets stats, a look and piercing rounds · chosen by the user 2026-12-03
- The name "Overdose" ("OVERDOSED <GUN>") · chosen 2026-12-03 (story creation)
- Jackpot = two or more full lines of the winner · chosen 2026-12-03 (story creation)
- Damage ×2, magazine ×1.5, max spare ×2.5, arrives full; pierce through 2 more enemies at ×0.7 each · chosen 2026-12-03 (story creation), tune in playtest
- The Overdose glow pulses with the heart rate · chosen 2026-12-03 (story creation)
- Jackpot shapes: 11 weighted shapes, so two rows, a row and a diagonal, an X, and all nine each come up 25 % of jackpots (`weapon_box_data.gd` `jackpot_shapes`, `jackpot_shape_weights`) · kept 2026-12-04
- The Overdose grade is `Gun.Grade.JACKPOT` (no enum rename); pierce count is per grade (jackpot 2), falloff ×0.7 flat per enemy after the first (`gun_slots.tres`) · kept 2026-12-04
- Rounding: `ceili(x - 0.0001)` so an exact product stays exact (`gun_slots.tres` `rounding_epsilon`) · kept 2026-12-04
- Piercing stops: an armoured boss takes the normal hit and stops the ray until its armour breaks; a dead body stops it like a wall; the re-cast starts at the hit point with all of that enemy's bodies excluded (`gun.gd` `_fire_ray`) · kept 2026-12-04
- Texts: offer label "<TIER> OVERDOSED <GUN>" with no grade suffix (for example "COMMON OVERDOSED SMG"); prompts "OVERDOSE <GUN>" on a carried gun, "TAKE OVERDOSED <GUN>" on a new one; HUD slot "SMG OD" plus the pips (`weapon_box_data.gd`, `gun_slots.tres` `overdose_slot_mark`) · kept 2026-12-04
- The banner shows when a carried gun is raised to Overdose; a jackpot on an already Overdosed gun shows none (`hud.gd` `_on_grade_changed`) · kept 2026-12-04
- The Overdose colour (1.0, 0.12, 0.38), apart from the five tier colours; the cabinet's "OVERDOSE" uses the same value, set equal in `slot_cues.tres` rather than read from `overdose_feel.tres` · kept 2026-12-04
- The glow: an additive rim-and-fill overlay shader on the gun meshes only (`overdose_glow.gdshader`), energy 0.15 at rest to 1.0 at the beat, fill share 0.3, rim power 2.0, rim strength 2.5; a lub-dub pulse (first beat exp(-7t), a 0.6 second beat at 0.3 of the beat), 30 bpm floor, 70 bpm fallback (`overdose_feel.tres`) · kept 2026-12-04
- Shots: a tracer (1, 0.25, 0.5), 0.03 m wide, up to 60 m, 0.09 s, pool 24, a straight-ahead tracer for a pellet that hit nothing; muzzle flash tint (1, 0.2, 0.45); the heavy layer at 0.85 of the shot's volume, pitch 1.0, 4 voices, not pitched by slow motion (as the existing gun sounds) (`overdose_feel.tres`, `sfx_player.gd`) · kept 2026-12-04
- The far-side impact: a blood hit where the ray leaves the enemy, found by a 1.5 m back-cast, else 0.35 m behind the entry (`overdose_feel.tres`) · kept 2026-12-04
- HUD: the Overdosed slot fill (0.32, 0.04, 0.13), label (1, 0.45, 0.62), glow (1, 0.3, 0.5) pulsing at the heart rate after story 031's flash; the banner (1, 0.2, 0.45); sting volume 0.9 (`overdose_feel.tres`) · kept 2026-12-04
- The cabinet jackpot: bulbs flash at 11 Hz, energy 9, each on its own phase; lines trace every 0.17 s (031: 0.34 s) in the Overdose colour; "OVERDOSE" at ×1.8 size, popping ×2.8 over 0.35 s; a light burst of 24 on every jackpot (T5: 14); 160 particles, 0.035 m, 1.2-3.6 m/s, 1.4 s life, 70° spread; shake strength 1.0 for 0.8 s (line: 0.5 for 0.25 s) (`slot_cues_data.gd`) · kept 2026-12-04
- Placeholder sounds: the fanfare 3.9 s (T5 sting 2.55 s), a rising run into a stacked chord, sub boom and crash, then two stabs (`.scratch/gen_jackpot_sound.py`); the sting 1.2 s, a dark rising chord into a sub hit and bell shimmer; the shot layer 0.38 s, a falling sub thump and low body (`.scratch/gen_overdose_sounds.py`) · kept 2026-12-04

## Completion Notes

- **Completed**: 2026-12-04, by `/build-all-stories 30-34` (autonomous; decisions in `production/session-logs/decision-log.md`).
- **Criteria**: 11/11 passing or deferred.
  - **Rules (1-7)**: covered by `.scratch/probes/p032.gd` (27/27, `production/qa/evidence/story-032-overdose-jackpot/probe.txt`): jackpot rate and all four shapes over 20000 seeded pulls, Overdose stats, the grade kept, the prompt and names, the pistol never on the reels, piercing (3 enemies, ×0.7, cap, wall, armour, shotgun pellets).
  - **Seen on screen**:
    - `01-jackpot-overdose.png`: "OVERDOSE" across the cabinet, the X lit, particles.
    - `06-jackpot-burst.png`: the burst and particles, the "COMMON OVERDOSED SMG" offer.
    - `02-overdosed-in-hand.png`: the glowing SMG, with its detail visible, and the HUD slot "2 SMG OD **".
    - `03b-pierce-side.png`: the tracer through two enemies, with blood on each and on the far side of the first.
    - `04-banner.png`: the "OVERDOSED SMG" banner.
  - **Deferred, needs a playtest**: the fanfare, sting and heavy shot layer by ear; the shake; the glow's pulse in motion; the bulbs' wild flash (not clearly visible in 01 or 06).
  - **Untested (advisory at qa.level minimal)**: the muzzle flash tint. No still shows it (05 shows only the tracer). The shader check traced it in code and says it will show.
- **Deviations** (advisory):
  - Depends on story 031, which is still In Progress, waiting on its Visual/Feel sign-off.
  - Files outside the planned list: `src/player/player.tscn`, `src/audio/sfx_player.gd`, `src/weapons/gun_slots_data.gd`, `src/economy/weapon_box_data.gd`, the new `overdose_*` files.
  - The engine check's conditional items, none true with today's data:
    - a zero-spread multi-pellet gun would merge its pellets' tracers;
    - the far-side probe uses the dead enemy's collision layer (0 right after a kill), so it falls back to the 0.35 m point;
    - a freed glow model only if the viewmodel is ever rebuilt;
    - no heavy layer for a gun without `GunAudioData`;
    - a jackpot with only one other eligible gun cannot build a valid grid. The pool needs 3+ guns; story 033 adds the validation.
  - The engine check's advisories:
    - a corpse stops a pierce;
    - mid-line tab runs in `gun.gd:279`, `weapon_box_data.gd:199` and `gun_feel.gd:129`;
    - the viewmodel glow runs on scaled time while the HUD glow runs on real time;
    - a one-frame muzzle tint lag on a switch;
    - per-shot dictionary allocations;
    - grade rows longer than 4 are not validated (story 033);
    - flesh and kill sounds are capped per shot;
    - a one-time shader compile on the first glow and the first jackpot burst (prewarm);
    - particles end without a fade;
    - the muzzle flash may draw dimmer than its colour for every gun (not new).
  - Story 031's evidence stamp now reads CHANGED for `slot_cues.gd`, `slot_cues_data.gd`, `slot_cues.tres` and `slot_capture.gd`: this story added the jackpot parts. 031's non-jackpot cues are unchanged, and p031 passes 53/53.
  - Probe `p031.gd`'s grade-word check now expects "OVERDOSE" on a jackpot. `p030.gd`'s six stand-in checks were updated to the new rules, 110/110.
- **Regressions**: p024 108, p025 41, p026 72/72, p027 51, p028 41, p030 110, p031 53 (`production/qa/evidence/story-032-overdose-jackpot/regressions.txt`).
- **Test Evidence**: tests waived at qa.level minimal; screenshots and probes in `production/qa/evidence/story-032-overdose-jackpot/`.
- **Reviewed by**: self, no independent review (solo mode; QL-TEST-COVERAGE and LP-CODE-REVIEW skipped). The engine checks were by godot-gdscript-specialist and godot-shader-specialist.
