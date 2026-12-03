# Story 033: Slot machine upgrades: Tier Luck and Line Luck

> **Epic**: Last Dose
> **Status**: Complete
> **Layer**: N/A (minimal)
> **Type**: Integration
> **Estimate**: M
> **Manifest Version**: N/A (minimal — no control manifest)
> **Last Updated**: 2026-12-04

## Context

**GDD**: `design/game-brief.md`
**Requirement**: Brief MVP feature 34

**ADR Governing Implementation**: N/A (minimal — no ADRs)
**ADR Decision Summary**: N/A (minimal — no ADRs)
**ADR Version**: N/A (minimal — no ADRs)

**Engine**: Godot 4.7 | **Risk**: HIGH
**Engine Notes**: none (no ADR engine-compatibility analysis at minimal)

**Control Manifest Rules (this layer)**: N/A (minimal — no control manifest)

---

## Acceptance Criteria

*From the brief's MVP list ("Slot machine upgrades…"):*

**Rules**

- [ ] The slot machine cabinet has two upgrade buttons, **Tier Luck** and **Line Luck**. Each is a hold-F buy station (story 026), like the vending machine's buttons. They can be bought while the reels spin; an upgrade applies from the next pull, never the current one.
- [ ] **Tier Luck** has 4 upgrades, levels 0 (start) to 4, priced 1500 / 2500 / 4000 / 6000 in data. Each level sets the tier chances (story 030's tiers), in data:

  | Level | T1 Common | T2 Uncommon | T3 Rare | T4 Epic | T5 Legendary |
  |---|---|---|---|---|---|
  | 0 | 55 % | 30 % | 12 % | 3 % | 0 % |
  | 1 | 35 % | 35 % | 20 % | 8 % | 2 % |
  | 2 | 15 % | 30 % | 30 % | 18 % | 7 % |
  | 3 | 5 % | 15 % | 30 % | 35 % | 15 % |
  | 4 | 0 % | 5 % | 20 % | 40 % | 35 % |

  So a low-level machine can never give Legendary, and the max-level machine never gives Common.
- [ ] **Line Luck** has 3 upgrades, levels 0 (start) to 3, priced 1500 / 2500 / 4000 in data. Each level sets the grade chances (stories 030 and 032), in data:

  | Level | Plain | Pair | Line | Jackpot |
  |---|---|---|---|---|
  | 0 | 50 % | 35 % | 12 % | 3 % |
  | 1 | 42 % | 38 % | 16 % | 4 % |
  | 2 | 34 % | 40 % | 20 % | 6 % |
  | 3 | 26 % | 42 % | 24 % | 8 % |
- [ ] A tier at 0 % is skipped and the rest are renormalised. Each level's row must sum to 100 %, and a row that does not is reported at load.
- [ ] Upgrades belong to the run, not to one machine. They carry across levels, so every level's machine uses them, and they reset on restart, as story 029's doors do.
- [ ] A maxed upgrade is refused with "MAXED". Buying with too few points is refused as for any station (story 026).
- [ ] The buy prompt names the next level and what it changes, for example:
  - "TIER LUCK II · 2500 PTS / Legendary 0 % → 2 %";
  - "LINE LUCK II · 2500 PTS / Line 12 % → 16 %".
- [ ] The first time the buttons are in reach, a tutorial hint explains them (story 023's host): "Upgrade the machine: Tier Luck for better guns, Line Luck for more lines".

**Feel**

- [ ] Each button shows its level as pips on the cabinet: lit pips for levels bought, dim for the rest. Each button has its own colour (Tier Luck gold, Line Luck cyan).
- [ ] Buying an upgrade:
  - story 024's spend feedback plays, the button lights, and the new pip fills with a pop;
  - the cabinet's bulbs flash in the upgrade's colour, a rising power-up chime plays, and "TIER LUCK II" shows on the cabinet for a moment;
  - the cabinet's marquee glows a step brighter for each level bought in total, so a well-upgraded machine looks it from across the level.
- [ ] Every value is in data: levels, prices, both tables, colours, the prompt and hint text, and the sounds.

---

## Implementation Notes

- Keep the upgrade levels in `RunState`, next to the door state (story 029), so they survive level loads and clear on restart. The machine reads them each pull; it does not store them.
- Each button is a `BuyStation` child of the cabinet, as `vending_button.gd` is for the vending machine. Its `_check_goods` refuses MAXED, and its `_deliver` raises the level in `RunState`.
- Both tables go into data as one row per level. `slot_pull.gd` (story 030) reads its chances through the accessor story 030 set up, indexed by the two levels.
- A probe should cover:
  - over many seeded pulls at each level, the measured tier and grade rates match the table;
  - level 0 never lands T5, and level 4 never lands T1.
- Synthesize the power-up chime into `assets/audio/sfx/synth/`.

---

## Out of Scope

- Story 030: the base pull. Story 032: the Overdose grade the jackpot row feeds.
- Upgrades that carry over between runs (the brief rules out anything that lasts past a run).
- Other machine upgrades (a cheaper pull, extra lines).

---

## Files

- `src/economy/slot_upgrade_data.gd` (new: `SlotUpgradeData`, prices, numerals, prompt formats, colour, pips and flash values, `get_problems`)
- `src/economy/slot_upgrade_button.gd` (new: `SlotUpgradeButton` BuyStation: MAXED refusal, prompt preview, `_deliver` raises the run level, pips, pop and button flash)
- `assets/data/economy/slot_tier_luck.tres`, `assets/data/economy/slot_line_luck.tres` (new)
- `assets/data/economy/weapon_box.tres` (tier rows L0-L4, grade rows L0-L3, the two upgrade references)
- `src/run/run_state.gd` (`slot_upgrade_raised`, `get_slot_upgrade_level`, `raise_slot_upgrade`)
- `src/run/level_rotation.gd` (`_wire_boxes`: binds each level's box to the run)
- `src/economy/weapon_box.gd` (`bind_run`, levels read at the buy, upgrade feel and marquee wiring, `_build_column` null guard)
- `src/economy/weapon_box.tscn` (`TierButton`, `LineButton`)
- `src/economy/weapon_box_data.gd` (`tier_upgrade`, `line_upgrade`, `get_problems`, `report_problems`, `POOL_MIN_GUNS`)
- `src/economy/slot_pull.gd` (row-length guard, fallback grid validated)
- `src/economy/slot_cues.gd`, `src/economy/slot_cues_data.gd`, `assets/data/economy/slot_cues.tres` (upgrade text label, bulb flash, chime, marquee energies per level)
- `src/tutorial/tutorial_host.gd`, `assets/data/tutorial/tutorial.tres` (the upgrade hint)
- `src/weapons/weapon_holder.gd` (warns `GunSlotsData.validate()` problems)
- `assets/audio/sfx/synth/sfx_slot_upgrade.wav` (new placeholder chime)
- `src/run/upgrade_capture.gd`, `src/run/game_upgrade_{level0,prompt,after_buy,maxed,hint,marquee_max,marquee_zero}.tscn` (capture driver and scenes)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

---

## Test Evidence

**Story Type**: Integration
**Required evidence**: tests are waived at `qa.level` minimal (advisory). The buttons, their prompts and the pips are player-observable, so retained screenshots are still required in `production/qa/evidence/story-033-slot-machine-luck-upgrades/`: both buttons at level 0, a buy prompt showing the change, the pips after a buy, a MAXED refusal, and the hint. A seeded rate table per level goes in `probe.txt`.

**Status**: [x] Created: screenshots 01-06 (with 06b), `probe.txt` (p033 52/52 with the seeded rate table) in `production/qa/evidence/story-033-slot-machine-luck-upgrades/`; tests waived at qa.level minimal

---

## Dependencies

- Depends on: `story-029-doors-to-new-areas.md` (RunState), `story-030-slot-machine.md` (same folder)
- Unlocks: None

## Calls beyond the design

- Two separate upgrades, Tier Luck and Line Luck, bought at the machine · chosen by the user 2026-12-03
- Five tiers; a low-level machine can't give the top tier, and a high-level one can't give the bottom tier · chosen by the user 2026-12-03
- Tier Luck: 4 upgrades at 1500 / 2500 / 4000 / 6000. Line Luck: 3 upgrades at 1500 / 2500 / 4000. Both tables as above · chosen 2026-12-03 (story creation), tune in playtest
- Upgrades last the run, shared by every level's machine · chosen 2026-12-03 (story creation)
- The prompt names the level being bought, at its own price: the first Tier Luck buy reads "TIER LUCK I · 1500 PTS / Legendary 0 % → 2 %", the second "TIER LUCK II · 2500 PTS / Legendary 2 % → 7 %". The story's examples paired "II · 2500" with the 0 → 1 change, which did not match its price table. Tier Luck shows the Legendary change and Line Luck the Line change; whole percent; numerals I-IV (`slot_tier_luck.tres`, `slot_line_luck.tres`) · kept 2026-12-04
- Maxed: the prompt reads the name alone with "MAXED" and no price; the refusal is the station's UNAVAILABLE with the text "MAXED" (`slot_upgrade_data.gd` `maxed_text`) · kept 2026-12-04
- The buttons: on the front face below the reel window, Line Luck (cyan) on the viewer's left and Tier Luck (gold) on the right; boxes 0.28 × 0.12 × 0.08 with colliders standing 0.09 m proud (`weapon_box.tscn`) · kept 2026-12-04
- The pips: 0.055 × 0.04 × 0.02 m, 0.065 apart, above each button, level 1 on the viewer's left; lit 3.0, dim 0.25; the new pip pops ×2.2 over 0.35 s; the button flashes to 6.0 over 0.7 s (`slot_tier_luck.tres`, `slot_line_luck.tres`) · kept 2026-12-04
- The buy on the cabinet: the bulbs flash 3 times over 0.9 s in the upgrade colour (skipped while a pull runs or a gun is on offer); "TIER LUCK I" on its own label above the marquee for 1.8 s, popping from ×1.6, fading over 0.4 s; the chime at 0.8 on a sting voice (`slot_cues_data.gd`) · kept 2026-12-04
- The marquee energy by total levels bought, 0 to 7: 0.6, 1.0, 1.5, 2.2, 3.0, 4.0, 5.2, 6.5, stepped at once with no ramp (`slot_cues.tres` `marquee_energies`) · kept 2026-12-04
- Validation reports each problem once at load and never crashes (row length, row sum, shape weights, at least 3 eligible guns, rows per level, prices per level); a bad fallback grid is reported and still used (`weapon_box_data.gd`, `slot_pull.gd`) · kept 2026-12-04
- The chime: a rising 300 Hz sweep under a C5-E5-G5-C6 arpeggio, 0.07 s a note, with a held C6 and shimmer, 1.1 s (`.scratch/gen_upgrade_sound.py`) · kept 2026-12-04

## Completion Notes

- **Completed**: 2026-12-04, by `/build-all-stories 30-34` (autonomous; decisions in `production/session-logs/decision-log.md`).
- **Criteria**: 11/11 passing or deferred.
  - **Rules (1-8)**: covered by `.scratch/probes/p033.gd`, 52/52 (`production/qa/evidence/story-033-slot-machine-luck-upgrades/probe.txt`). It checks:
    - the seeded rates at every tier and line level, within ±2.5 points over 8000 pulls a row; level 0 never lands T5, and level 4 never lands T1;
    - the levels survive a level change and reset on a new run;
    - the MAXED and too-few-points refusals;
    - the prompts at level 0, level 1 and max;
    - a buy mid-spin leaves the current result alone;
    - a bad row is reported.
  - **Seen on screen**:
    - `02-buy-prompt.png`: both buttons with their dim pips, and the prompt with the change line.
    - `03-after-buy.png`: "TIER LUCK I" over the marquee, one gold pip lit, points −1500.
    - `04-maxed.png`: "TIER LUCK / MAXED", every pip lit, the bulbs flashing cyan.
    - `05-hint.png`: the upgrade hint.
    - `06-marquee-max.png` against `06b-marquee-level0.png`: the marquee bright at full level, dull at level 0.
  - **Deferred, needs a playtest**: the chime by ear; the pop and flash in motion.
- **Deviations** (advisory):
  - The prompt numbering, as in the calls above.
  - Files outside the planned list: `src/run/level_rotation.gd`, `src/weapons/weapon_holder.gd`, `src/economy/weapon_box_data.gd`, `src/economy/slot_cues*.gd`.
  - The `_build_column` null guard is in `weapon_box.gd`, where that method lives.
  - Probes `p027.gd` (the box's own buttons are not other stations) and `p030.gd` (a level above the last row) were updated to this story's rules.
  - `p026` is 70/72 on the two canteen hold checks. They failed the same way before this run (story 030's notes); the crate is 9 m from the machine.
  - Captures:
    - `03` is caught mid level-load fade (the whole screen is dimmed).
    - The gold bulb flash reads weakly against the gold idle bulbs.
    - At full level, the marquee's "SLOT MACHINE" text washes out from 6 m.
    - The upgrade text sits where an offered gun's label rises; the two were not checked against each other.
  - During a spin, the chime takes a reserved sting voice and may cut a lever, grade or tier sting.
  - The engine check's advisories:
    - a non-animated level redraw leaves a running button flash;
    - a bad row warns twice;
    - a null pull after the spend gives no refund (bad data only, reported at load);
    - `GunSlotsData.validate()` also runs on the default fallback.
  - Story 031's evidence stamp reads CHANGED for the cue files again: this story added the upgrade parts.
- **Fix rounds**: 1. The engine check found that a buy while a gun was on offer froze the upgrade text and delayed the flash; it was fixed, with a null guard on the button flash. p033 52, p031 53, p030 110, p027 51, p032 27 after the fix.
- **Test Evidence**: tests waived at qa.level minimal; screenshots and the probe in `production/qa/evidence/story-033-slot-machine-luck-upgrades/`.
- **Reviewed by**: self, no independent review (solo mode; QL-TEST-COVERAGE and LP-CODE-REVIEW skipped). The engine check was by godot-gdscript-specialist.
