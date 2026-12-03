# Story 031: Slot machine feel and sound: the pull, the spin, the count and the lines

> **Epic**: Last Dose
> **Status**: In Progress
> **Layer**: N/A (minimal)
> **Type**: Visual/Feel
> **Estimate**: L
> **Manifest Version**: N/A (minimal — no control manifest)
> **Last Updated**: 2026-12-04

## Context

**GDD**: `design/game-brief.md`
**Requirement**: Brief MVP feature 32
*(Reference: the build-up of a real fruit machine: lever, reel stops, near-miss tease, light chase. The look and sounds are Last Dose's own.)*

**ADR Governing Implementation**: N/A (minimal — no ADRs)
**ADR Decision Summary**: N/A (minimal — no ADRs)
**ADR Version**: N/A (minimal — no ADRs)

**Engine**: Godot 4.7 | **Risk**: HIGH
**Engine Notes**: none (no ADR engine-compatibility analysis at minimal)

**Control Manifest Rules (this layer)**: N/A (minimal — no control manifest)

---

## Acceptance Criteria

*From the brief's MVP list ("Slot machine feel…"):*

- [ ] **The pull.** Holding F pulls the lever down against resistance (it follows the hold's progress) and lets it snap back at the buy, with a heavy ratchet and story 024's cash sound and roll-down.
- [ ] **The spin.**
  - The cabinet's bulbs chase around the frame, and the reels blur.
  - A soft tick plays for each icon that passes the middle row, so the sound slows as the reels slow.
  - A spin loop runs underneath.
- [ ] **The stops.**
  - The reels stop one at a time, left to right. Each stop overshoots a little and settles, with a clunk pitched higher than the one before.
  - When the first two reels already make a pair, the stop's clunk is brighter.
- [ ] **The tease.**
  - When the last reel can still complete a line, it spins longer and slows on its own.
  - The bulbs drop to a slow red pulse in time with a heartbeat thump, and the view gets a light vignette.
  - A miss lets the tension go with a soft release; a hit snaps straight into the pattern cue.
- [ ] **The count cue.**
  - Once every reel has stopped, a highlight steps through the 9 cells, reading order, one cell per step.
  - Each winner icon it reaches lights up in the winner's tier colour with a tick that rises in pitch, and a counter on the cabinet climbs ("SMG ×1", "×2", …). Every other icon dims.
  - The count ends on the final number, held for a beat.
- [ ] **The pattern cue.**
  - Each counted line, one after another, draws as a glowing bar through its three or two cells (a pair lights only its two). Its cells pulse, and a chime plays that is higher for each line.
  - Then the grade word pops on the cabinet ("PAIR", "LINE") with a punchy sting and a small camera shake.
  - With no pattern, the cabinet shows "PLAIN", a dull clunk plays and the bulbs dim for a moment, so a plain pull reads as plain at once.
- [ ] **The landing.**
  - The won gun rises in its tier colour, and the light column turns that colour for the offer.
  - The tier sting gets bigger with the tier: T1 a short chime, T5 a long stinger with a burst of light from the cabinet.
  - Winning a carried gun plays an "upgrade" variant: the HUD slot flashes and its grade pips fill one by one.
- [ ] **The near miss.** When a higher-tier icon sits one cell short of beating the winner, it flickers once during the count, a deliberate "so close" beat.
- [ ] **The sound mix.**
  - Every slot sound is positional on the SFX bus through story 012's setup, and the machine's sounds duck the idle loop while it plays.
  - All sounds follow world time: in slow motion they slow and drop in pitch, and story 013's muffle applies.
- [ ] **Timing and data.**
  - The spin, stops, tease, count and pattern cues fit within the 4 s pull plus at most 2 s before the offer starts, so a plain pull is never slower than story 027's roll by more than 1 s.
  - Every value is in data: timings, easing, colours, shake, bulb patterns and sounds.

---

## Implementation Notes

- Drive every cue from the outcome story 030 decided (`slot_pull.gd`): the grid, the winner, its count, the counted lines and the grade. The feel layer only plays it back and never changes the result.
- Run the cue sequence on world time, the way story 027's roll does (the scaled `_process` delta). Pausing the tree pauses it.
- The count and line highlights work best as emissive overlays on the reel cells, with the line bars as a separate mesh or decal on the reel window. Pool the overlays; never create them per pull.
- The heartbeat thump in the tease can reuse story 012's heart sound, pitched down, if it reads right; otherwise synthesize one.
- Camera shake goes through `gun_feel.gd` `add_external_shake` on its own channel, as story 029's doors do.
- The vignette in the tease must not fight story 014's heart-rate vignette. Blend over it, or skip the tease vignette while the heart vignette is strong.
- No slot sounds exist yet. Synthesize placeholders into `assets/audio/sfx/synth/`, as stories 026 and 027 did.

---

## Out of Scope

- Story 030: the rules, tiers, grades and boosts.
- Story 032: the jackpot fanfare and the Overdose look.
- Story 033: the upgrade buttons' feel.
- Final audio and art (the placeholders stay until an art and audio pass).

---

## Files

- `src/economy/slot_cues.gd` (new: the cue sequencer, sounds, bulbs, count, lines, grade word, tease, lever, landing)
- `src/economy/slot_cues_data.gd` (new)
- `src/economy/slot_tease_vignette.gd` (new)
- `src/economy/slot_tease_vignette.gdshader` (new)
- `src/economy/slot_reels.gd` (rewritten: per-reel stops, overshoot, tease slow-down, cell overlays)
- `src/economy/weapon_box.gd` (cues hook, `upgrade_offered`, offer starts when the cues end, no roll jingle with cues)
- `src/weapons/weapon_holder.gd` (`grade_changed` before `refill()` on an upgrade)
- `src/weapons/gun_slots_data.gd` (upgrade flash and pip step)
- `src/ui/hud/hud.gd` (the upgrade variant: slot flash, pips fill one by one)
- `assets/data/economy/slot_cues.tres` (new)
- `assets/data/economy/weapon_box.tres` (reel stop times 1.4 / 2.0 / 2.6 s)
- `assets/data/weapons/gun_slots.tres`
- `assets/audio/sfx/synth/sfx_slot_*.wav` (16 new placeholders: lever, spin loop, tick, reel stop, tease, release, count, line, grade plain/pair/line, tier 1-5)
- `src/run/slot_capture.gd` (capture driver: cue modes)
- `src/run/game_cue_{lever,spin,tease,count,line,grade,t5}.tscn`, `src/run/game_hud_upgrade.tscn` (new capture scenes)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

---

## Test Evidence

**Story Type**: Visual/Feel
**Required evidence**: retained screenshots in `production/qa/evidence/story-031-slot-machine-feel-and-sound/`, plus sign-off in `production/qa/evidence/story-031-slot-machine-feel-and-sound-evidence.md`. The screenshots cover:
- the lever down;
- mid-spin with the bulbs chasing;
- the tease;
- the count part-way through;
- a line bar drawn;
- the grade word;
- a T5 landing.

Sound and timing are deferred to playtest sign-off.

**Status**: [x] Screenshots created (`production/qa/evidence/story-031-slot-machine-feel-and-sound/`, 01-08); [ ] sign-off waiting in `production/qa/evidence/story-031-slot-machine-feel-and-sound-evidence.md`

---

## Dependencies

- Depends on: `story-030-slot-machine.md` (same folder)
- Unlocks: None

## Calls beyond the design

- Reading the user's "visual cue iterating the slot" as a step-by-step count of the winner's icons across the 9 cells · chosen 2026-12-03 (story creation); confirm in playtest
- The tease uses a heartbeat thump and a red bulb pulse, to tie the machine to the heart theme · chosen 2026-12-03 (story creation)
- Cues may add at most 2 s after the 4 s pull, and a plain pull stays within 1 s of story 027's roll time · chosen 2026-12-03 (story creation), tune in playtest
- The near-miss flicker · chosen 2026-12-03 (story creation), cut if it reads as a cheat
