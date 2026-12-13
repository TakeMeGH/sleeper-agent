# Story 038: Upgrade cards between waves: pick one of three

> **Epic**: Last Dose
> **Status**: Complete
> **Layer**: N/A (minimal)
> **Type**: Integration
> **Estimate**: L
> **Manifest Version**: N/A (minimal — no control manifest)
> **Last Updated**: 2026-12-12

## Context

**GDD**: `design/game-brief.md`
**Requirement**: Brief MVP feature 38 (added 2026-12-12). It fits the brief: upgrades last for one run only, and nothing carries over between runs.

**ADR Governing Implementation**: N/A (minimal — no ADRs)
**ADR Decision Summary**: N/A (minimal — no ADRs)
**ADR Version**: N/A (minimal — no ADRs)

**Engine**: Godot 4.7 | **Risk**: HIGH
**Engine Notes**: none (no ADR engine-compatibility analysis at minimal). The game never pauses today (`get_tree().paused` is unused), so the pause and the card screen's process mode are new.

**Control Manifest Rules (this layer)**: N/A (minimal — no control manifest)

---

## Acceptance Criteria

*From the brief's MVP list ("Upgrade cards between waves…"), asked for by Abdul (2026-12-12): "when a wave ends, 3 cards appear and the player picks one; each card is an upgrade for the player".*

**Rules: the offer**

- [ ] **When a wave is cleared, three upgrade cards appear** and the player picks one. This happens after every wave, including a level's last wave, where the pick comes before the exit opens. The usual pause between waves (`delay_between_waves`, 5 s) starts after the pick.
- [ ] **The run holds while the cards are up**: the world, the heart rate and its fall, the danger countdown, run time, pickup lifetimes, cooldowns and slow motion all stop, and continue from where they were after the pick.
  - The mouse is freed to point at the cards.
  - A hold in progress (a coffee, a cigarette, a buy at a station) stops when the cards appear; nothing is lost or spent.
- [ ] **Picking**: click a card, or press 1, 2 or 3. The player must pick one: there is no skip and no reroll. The upgrade applies at once, and play resumes.
- [ ] **What is offered**:
  - three different upgrades, drawn by weight (data) from the pool below;
  - each upgrade has levels and can be taken again up to its maximum level, and a maxed upgrade leaves the pool;
  - with fewer than three left, fewer cards show, and with none left there is no offer;
  - the draw uses a seeded generator per run, so a probe can repeat it.
- [ ] **Each card shows** the upgrade's icon, name, its level after the pick (for example "SLOW BURN II"), and one line saying what changes, with the numbers ("Heart rate falls 2.5 bpm/s instead of 3").
- [ ] **Upgrades last for the run**: they stack with grade and Overdose boosts (stories 030 and 032), carry across levels, and reset on death and restart.
- [ ] **Upgrades never change shared data**: the values in the `.tres` resources stay as they are, and each upgrade is a run-scoped modifier read where the value is used (story 030's rule for grades).

**Rules: the starting pool (14 upgrades, 3 levels each)**

Each one changes a value the game already has in data:

- [ ] **Heart**
  - **Slow Burn**: the heart rate falls 0.5 bpm/s slower per level (`heart_rate.tres` `drop_per_second` 3 → 2.5 → 2 → 1.5).
  - **Thick Skin**: enemy hits lower the heart rate 15 % less per level (`bpm_per_damage` 1.0 → 0.85 → 0.7 → 0.55).
  - **Iron Heart**: the danger countdown lasts 1 s longer per level (`pass_out_seconds` and `heart_attack_seconds` 5 → 6 → 7 → 8).
- [ ] **Substances**
  - **Strong Brew**: coffee raises the heart rate 25 % faster per level (`coffee.tres` `ramp_bpm_per_second`).
  - **Deep Drag**: a cigarette lowers it 25 % faster per level (`cigarette.tres` `ramp_bpm_per_second`).
  - **Deep Pockets**: carry 2 more coffee and 1 more cigarette per level (`max_count` 9 and 5), and get one of each at once.
- [ ] **Abilities and movement**
  - **Long Shift**: slow motion and superspeed last 1.5 s longer per level (`shift_ability.tres` `slow_seconds` 7, `superspeed_seconds` 8).
  - **Quick Recovery**: the Shift cooldown is 1.5 s shorter per level (`cooldown_seconds` 8 → 6.5 → 5 → 3.5).
  - **Rolling Dive**: the dive's cooldown is 0.3 s shorter per level (`dive.tres` `cooldown_seconds` 1.2 → 0.9 → 0.6 → 0.3).
  - **Light Feet**: walking speed +6 % per level (`PlayerController.move_speed` 5).
- [ ] **Guns** (every carried gun, now and later)
  - **Hollow Points**: +10 % damage per level, on top of grade and Overdose boosts (`Gun.get_damage`).
  - **Fast Hands**: reloading (whole and round by round) and switching guns are 15 % faster per level (`reload_time`, `shell_load_time`, the raise time).
  - **Bandolier**: +25 % maximum spare ammo per level for every gun with limited spare, and that much spare added at once (`max_spare`; the pistol's endless spare is unchanged).
- [ ] **Points**
  - **Bounty**: kills pay 20 % more points per level (`points.tres` `kill_*_points`; the heart bonus multiplies on top).

**Feel**

- [ ] **The offer has a moment**: a short beat after the wave-cleared notice, the world dims and the three cards deal in one by one with a soft sting.
- [ ] **Hover and pick**: hovering lifts and lights a card. Picking flips or pulses it with a confirming sound while the other two fall away, then the cards clear and play resumes with no lurch.
- [ ] **Readable**: the cards read at 1280×720; each icon is distinct and its level shows as pips.
- [ ] **Scene-first UI**: the offer and the card are `.tscn` scenes editable in the editor, and the card is its own item scene (the project's `/ui-scene-first` rule).
- [ ] Every value is in data: the pool, weights, maximum levels, each level's effect, the beat before the offer, and the sounds.

---

## Implementation Notes

- **Where the wave ends**: `WaveSpawner._run` awaits `delay_between_waves` after each wave and emits `wave_cleared`. `LevelRotation` opens the exit after `waves_per_visit` (3) waves. The offer needs a gate both wait on: the spawner holds its next wave, and the rotation holds the exit, until the pick is made.
- **The pause**: `get_tree().paused = true`, with the offer's root set to `PROCESS_MODE_ALWAYS`. Check every system that counts real time, such as `RealClock`, the slot machine's cues, tweens set to ignore the time scale and the run clock, so none of them keeps running during the pick.
- **Run upgrades**: one run-scoped node, for example `RunUpgrades`, found by group lookup like `PlayerTime` (no autoload). It holds each upgrade's level and answers multipliers. Each system reads it where the value is used: `heart_rate.gd`, the dosing code, `shift_ability.gd`, `dive_state.gd`, `player_controller.gd`, `gun.gd` (`get_damage`, reload, `get_max_spare`), `viewmodel.gd` (the raise time) and `points_earner.gd`. Clear it on restart with the rest of the run state (`run_state.gd`).
- **Data**: one `UpgradeCardData` resource per upgrade (id, name, icon, the description with a slot for the value, max level, the value per level, weight) in `assets/data/upgrades/`, plus a pool resource listing them.
- **Icons**: there are no card icons yet. Draw simple flat icons in the HUD glyph style (`hud_glyphs.tres`) or reuse existing glyphs, and say which in the completion notes.
- **Multiplayer**: pausing the whole game cannot work when several players share a world, just as global slow motion cannot (story 037). That is for a later multiplayer story.

---

## Out of Scope

- A skip, a reroll or a banished card; buying a reroll with points.
- Rarity tiers on cards (each upgrade has levels instead).
- Upgrades that change the guns' own rules (piercing, explosive rounds), new abilities, or anything that lasts past a run.
- A screen listing every upgrade taken so far, or listing them on the run-end screen.
- A tutorial hint for the cards.
- The other candidates explored, which wait for a later story:
  - **Wider Edges**: the slow and fast zones each grow 5 bpm;
  - **Deeper Slow**: slow motion slows the world further;
  - **Overdrive**: superspeed is faster;
  - **Bigger Mags**: +20 % magazine;
  - **Steady Aim**: less spread and tremor;
  - **Lucky Finds**: more coffee and cigarette drops;
  - **Scavenger**: Max Ammo drops more often;
  - **Discount**: the stations and the slot machine cost less;
  - **Adrenaline Junkie**: bigger heart bonus multipliers.

---

## Files

New:
- `src/upgrades/upgrade_effect.gd`, `src/upgrades/upgrade_card_data.gd`, `src/upgrades/upgrade_pool.gd`, `src/upgrades/run_upgrades.gd` (with their `.uid` files)
- `assets/data/upgrades/*.tres` (the 14 upgrades) and `assets/data/upgrades/upgrade_pool.tres`
- `src/ui/upgrade_cards/upgrade_offer.tscn`, `upgrade_offer.gd`, `upgrade_card.tscn`, `upgrade_card.gd`, `upgrade_pip.tscn`, `upgrade_offer_data.gd` (with their `.uid` files)
- `assets/data/ui/upgrade_offer.tres` (the offer's timings, keys and sounds)
- `assets/ui/upgrade_icons/*.png` (14 icons, with `.import` files)
- `assets/audio/sfx/ui/upgrade_deal.wav`, `upgrade_hover.wav`, `upgrade_pick.wav` (placeholders, with `.import` files)
- Capture driver and scenes: `src/run/upgrade_cards_capture.gd` (and `.uid`), `src/run/game_upgrade_cards_offer.tscn`, `_hover.tscn`, `_level.tscn`, `_pick.tscn`, `_last_wave.tscn`

Changed:
- `src/waves/wave_spawner.gd`, `src/run/level_rotation.gd` (the gate after a wave and before the exit)
- `src/run/game.tscn` (adds `RunUpgrades` and `UpgradeOffer`, wires the gate)
- `src/heart/heart_rate.gd`, `src/dosing/substance_inventory.gd`, `src/economy/vending_button.gd`, `src/player/shift_ability.gd`, `src/player/dive_state.gd`, `src/player/player_controller.gd`
- `src/weapons/gun.gd`, `src/weapons/weapon_holder.gd`, `src/viewmodel/viewmodel.gd`, `src/economy/points_earner.gd`, `src/ui/hud/hud.gd`
- `src/player/interactor.gd` (`cancel_hold()` for the pick)
- Pause gates: `src/ui/hud/hit_arcs.gd`, `src/tutorial/tutorial_host.gd`, `src/audio/footsteps.gd`
- `.godot/global_script_class_cache.cfg` (the new classes, written by the editor import)

Not changed, though listed before the build: `src/run/run_state.gd` and `src/run/run_flow.gd`. The reset on restart comes from `RunUpgrades` living in `game.tscn`, which the restart reloads.

Probes (not game code; `.scratch` is gitignored): `.scratch/probes/p038.gd`, `.scratch/probes/p038b.gd`; the icon and sound generators `.scratch/gen_upgrade_icons.py`, `.scratch/gen_upgrade_sounds.py`

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

---

## Test Evidence

**Story Type**: Integration
**Required evidence**: tests are waived at `qa.level` minimal (advisory). The cards are UI, so retained screenshots are required in `production/qa/evidence/story-038-upgrade-cards-between-waves/`:
- the three cards after a wave;
- a card hovered;
- a card offered at level II or III;
- the moment after a pick (the chosen card, the others falling away);
- the offer after a level's last wave, before the exit opens.

Plus a probe (`probe.txt`) for the rules: the draw (three different upgrades, maxed ones removed, repeatable with the seed), every upgrade's effect at each level, stacking with grades and Overdose, the run held during the pick (heart rate and countdown unchanged), and everything reset on restart. Sign-off on the feel goes in `production/qa/evidence/story-038-upgrade-cards-between-waves-evidence.md`.

**Status**: [x] Created (see Completion Notes)

---

## Dependencies

- Depends on: `story-008-enemies-and-waves.md`, `story-009-levels-and-rotation.md`, `story-010-run-end-and-restart.md` (same folder)
- Also touches: stories 002 (heart rate), 003 (substances), 006 (Shift), 007 (the dive), 024 (points), 025 and 028 (guns), 030 and 032 (grade and Overdose boosts), 023 (tutorial: the safe opening comes before wave 1, so it is unchanged)
- Unlocks: the other upgrade candidates in a later story

## Calls beyond the design

All for Abdul's review.

- Three cards after a wave, pick one, each an upgrade for the player · asked for by Abdul 2026-12-12 (relayed)
- The upgrade list was explored from the game's own data, as Abdul asked: 14 in the starting pool and 9 more candidates · chosen 2026-12-12 (story creation)
- Cards after every cleared wave, including a level's last wave (the pick comes before the exit opens) · chosen 2026-12-12 (story creation)
- The run holds while the cards are up, so the heart rate cannot run out during the pick · chosen 2026-12-12 (story creation)
- The player must pick: no skip and no reroll · chosen 2026-12-12 (story creation)
- Levels instead of rarity: each upgrade goes to level 3, and a maxed one leaves the pool · chosen 2026-12-12 (story creation)
- Starting values, tune in playtest: the per-level values above; every upgrade weighted 1.0; a 0.8 s beat before the offer · chosen 2026-12-12 (story creation)

Made while building, kept by `/build-all-stories 36-38` (autonomous: "Keep it" was taken for each; change any of them in a later story):

- The header reads "CHOOSE ONE", and each card shows its key (1, 2, 3) at the bottom (`assets/data/ui/upgrade_offer.tres` `header_text`; `src/ui/upgrade_cards/upgrade_card.tscn`) · kept 2026-12-12
- Timings: the cards ignore input for 0.35 s after they finish dealing. A pick plays for 0.55 s before play resumes. A hover lifts a card 10 px and scales it to 1.06. The deal gap between cards is 0.12 s (`assets/data/ui/upgrade_offer.tres`) · kept 2026-12-12
- The deal sting, hover tick and pick confirm are placeholder tones made by `.scratch/gen_upgrade_sounds.py`, on the SFX bus (`assets/audio/sfx/ui/upgrade_*.wav`; volumes in `upgrade_offer.tres`) · kept 2026-12-12
- The 14 icons are new flat icons drawn by `.scratch/gen_upgrade_icons.py` in the HUD's outlined style, not reused HUD glyphs (`assets/ui/upgrade_icons/`) · kept 2026-12-12
- Strong Brew and Deep Drag say "25 % faster" instead of numbers, because the coffee and cigarette ramps are curves, not one value (`assets/data/upgrades/strong_brew.tres`, `deep_drag.tres`) · kept 2026-12-12
- Fast Hands: "15 % faster" multiplies a handling rate by 1 + 0.15 per level, and the reload, round-load and raise times are divided by it (level 3: × 0.69). The same reading as Strong Brew's "faster". The substance hand is not changed (`src/weapons/gun.gd`, `src/viewmodel/viewmodel.gd`) · kept 2026-12-12
- Bandolier's spare added at the pick shows the usual ammo-gained notice (`src/weapons/weapon_holder.gd`) · kept 2026-12-12
- Light Feet's +6 % per level scales the base walking speed. The heart rate's speed factor and superspeed multiply on top (`src/player/player_controller.gd`) · kept 2026-12-12
- Bounty's kill points are rounded to the nearest whole point (`src/economy/points_earner.gd`) · kept 2026-12-12
- Cards are 280 × 340 px with a 96 px icon, 28 px apart, and the header sits 22 px above them (`src/ui/upgrade_cards/upgrade_card.tscn`, `upgrade_offer.tscn`) · kept 2026-12-12
- Keys 1-3 pick at once and do not show a hover first · kept 2026-12-12
- A hold at a station or with a substance that finishes during the 0.8 s beat, before the cards open, still completes. A hold still running when the cards open is cancelled with nothing spent (`src/ui/upgrade_cards/upgrade_offer.gd`, `src/player/interactor.gd`) · kept 2026-12-12

## Completion Notes
**Completed**: 2026-12-12 (by `/build-all-stories 36-38`, autonomous; decisions in `production/session-logs/decision-log.md`)
**Criteria**: 17/17 passing (the 2 deferred to playtest were signed off by Abdul on 2026-12-13 after playing)
**Deviations** (advisory):
- Light Feet's walking speed and Fast Hands' gun raise were measured through `RunUpgrades.apply_to`, the call their sites make, not as a speed or a time in play.
- Engine check advisories, not fixed:
  - `RunUpgrades.apply_to` does a group lookup on every call, several times a frame;
  - a second `RunUpgrades` in the tree would take the pick-time grants;
  - audio and screen-effect nodes that run while paused (the heartbeat, music, the slow-motion filter on the SFX bus) were not checked during a pick;
  - `upgrade_offer.gd`'s class doc comment still names a wave-cleared handler that was removed.
- Not changed, though `## Files` listed them before the build: `src/run/run_state.gd`, `src/run/run_flow.gd`. The reset comes from the scene reload on restart (probed).
- Capture scenes from older stories that clear a wave in `game.tscn` now stop at an offer until a pick.
- Every capture run ends with "3 resources still in use at exit" and an ObjectDB leak warning; no source named.
**Test Evidence**: waived at qa.level minimal. Run: OBSERVED, `production/qa/evidence/story-038-upgrade-cards-between-waves/`:
- 10 screenshots;
- `probe.txt`: 84 of 86, 0 fail, 2 not run headless;
- `probe-followup.txt`: 9 of 9 windowed, covering the 2 not run;
- `stamp.txt`.

The feel sign-off in `production/qa/evidence/story-038-upgrade-cards-between-waves-evidence.md` was given by Abdul on 2026-12-13.
**Reviewed by**: self, no independent review (solo mode: QL-TEST-COVERAGE and LP-CODE-REVIEW skipped)
