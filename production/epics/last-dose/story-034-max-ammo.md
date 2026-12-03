# Story 034: Max Ammo: a rare power-up replaces enemy ammo drops

> **Epic**: Last Dose
> **Status**: Complete
> **Layer**: N/A (minimal)
> **Type**: Integration
> **Estimate**: M
> **Manifest Version**: N/A (minimal — no control manifest)
> **Last Updated**: 2026-12-04

## Context

**GDD**: `design/game-brief.md`
**Requirement**: Brief MVP feature 35
*(Changes feature 26 / story 025's general ammo pickup. Reference: the Max Ammo power-up of Call of Duty: Zombies. Behaviour to match in spirit; the look and sounds are Last Dose's own.)*

**ADR Governing Implementation**: N/A (minimal — no ADRs)
**ADR Decision Summary**: N/A (minimal — no ADRs)
**ADR Version**: N/A (minimal — no ADRs)

**Engine**: Godot 4.7 | **Risk**: HIGH
**Engine Notes**: none (no ADR engine-compatibility analysis at minimal)

**Control Manifest Rules (this layer)**: N/A (minimal — no control manifest)

---

## Acceptance Criteria

*From the brief's MVP list ("Max Ammo…"):*

**Rules**

- [ ] Enemies no longer drop story 025's general ammo pickup: no enemy drops it, and neither do the boss's guaranteed drops. Coffee and cigarette drops are unchanged.
- [ ] Instead, a killed enemy may drop a **Max Ammo** power-up. Values in data:
  - a 2 % chance per kill;
  - at most one per wave;
  - the boss always drops one, which does not count toward the wave's one;
  - none while the player carries only the pistol (as story 025's rule).
- [ ] Collecting it fills every carried non-pistol gun's spare to its max, including story 030's and story 032's boosted max. Magazines are left as they are.
- [ ] It is collected by walking over it, like the other drops. Enemies ignore it.
- [ ] If nobody collects it, it lies for 20 s, blinks for the last 5 s, then vanishes. These times are in data and run on world time.
- [ ] The drop roll uses the enemy's injected random source, so with a fixed seed the same kills drop it.
- [ ] Story 023's tutorial text changes:
  - the pickup hint describes Max Ammo ("MAX AMMO fills every gun you carry");
  - the empty-gun hint points to the ammo crate and the slot machine as the ways to get ammo;
  - a first-seen hint fires the first time a Max Ammo is on the ground.

**Feel**

- [ ] **Unmistakable on the ground.**
  - A glowing ammo case, bigger than the dose drops, that spins and bobs.
  - A coloured light and a soft positional hum.
  - A thin light pillar above it so it can be spotted across the level.
  - It looks nothing like the dose drops.
- [ ] **Collecting it.**
  - A big "MAX AMMO" banner centred on screen.
  - An announcement-style sting, louder and longer than any other pickup.
  - Story 025's "+N" on each slot it filled, with the active gun's spare count rolling up.
- [ ] **Expiry.** The blink speeds up in its last seconds, and it vanishes with a fizzle and a puff.
- [ ] Every value is in data: chance, cap, boss rule, lifetime, blink, look, light, banner and sounds.

---

## Implementation Notes

- **Dropping it.**
  - `DropRoller.roll_drops` stops adding `&"ammo"`.
  - A new kind, `&"max_ammo"`, has its own chance and a guaranteed flag on `EnemyData`.
  - Keep the rolls as plain values so a probe can fix them, as today.
  - Zero the old `ammo_drop_chance` and `guaranteed_ammo` in every enemy `.tres` rather than deleting the fields, so the legacy test scenes still load.
- The per-wave cap is wave state, not enemy state: the wave spawner (or `RunState`) tracks whether this wave has dropped one, and the drop code asks it.
- `WeaponHolder` gets a `fill_all_spare()` next to `add_general_ammo()`, which uses each gun's (boosted) max spare and emits the same signals so story 025's "+N" feedback plays.
- The pickup reuses `DropPickup` (spawn, collect and blink already exist). Give it its own model, light and lifetime in `drops.tres`.
- With enemy ammo gone, ammo comes only from the ammo crate (story 026), the slot machine (story 030) and Max Ammo. Note the crate's 500 price as a playtest watch item; do not retune it in this story.
- Synthesize the hum, sting and fizzle into `assets/audio/sfx/synth/`.

---

## Out of Scope

- Other CoD-style power-ups (insta-kill, double points, nuke). A later story if wanted.
- Changing the ammo crate's price or rules.
- Coffee and cigarette drops.

---

## Files

- `src/ai/drop_roller.gd` (`MAX_AMMO_KIND`; the general `&"ammo"` drop is gone; the per-wave cap and the boss rule)
- `src/ai/drop_pickup.gd` (Max Ammo: case, spin and bob, light, hum, pillar, blink speed-up, collect fills every spare, banner, sting, fizzle and puff on expiry)
- `src/ai/drop_data.gd` (Max Ammo lifetime, blink, look, light, pillar, hum, banner, sounds, puff)
- `src/ai/enemy_data.gd` (`max_ammo_drop_chance`, `guaranteed_max_ammo`)
- `src/ai/enemy_base.gd` (asks the wave spawner, found by group `&"wave_spawner"`, whether this wave may drop one)
- `src/waves/wave_spawner.gd` (`can_drop_max_ammo`, `note_max_ammo_dropped`, reset per wave)
- `src/weapons/weapon_holder.gd` (`fill_all_spare()`, with story 025's "+N" signals)
- `src/tutorial/tutorial_host.gd` (the pickup moment fires on a Max Ammo collect; the first-seen moment)
- `assets/data/drops/drops.tres`
- `assets/data/enemies/melee.tres`, `ranged.tres`, `ranged_pistol.tres`, `ranged_shotgun.tres`, `ranged_smg.tres`, `boss.tres` (old ammo drop zeroed; Max Ammo 2 %; the boss's guaranteed one)
- `assets/data/tutorial/tutorial.tres` (pickup, empty-gun and first-seen hints)
- `assets/audio/sfx/synth/sfx_max_ammo_hum.wav`, `sfx_max_ammo_sting.wav`, `sfx_max_ammo_fizzle.wav` (new placeholders, `.scratch/gen_max_ammo_sounds.py`)
- `src/run/max_ammo_capture.gd`, `src/run/game_max_ammo_{ground,collected,blink,puff}.tscn` (new capture driver and scenes)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

---

## Test Evidence

**Story Type**: Integration
**Required evidence**: tests are waived at `qa.level` minimal (advisory). The power-up, its pickup and its expiry are player-observable, so retained screenshots are still required in `production/qa/evidence/story-034-max-ammo/`: the Max Ammo on the ground with its pillar, the "MAX AMMO" banner with the "+N" on the slots, and the blink before it vanishes.

**Status**: [x] Screenshots created (`production/qa/evidence/story-034-max-ammo/`: 01-on-ground, 02-collected, 03-blink, 04-puff); probe `probe.txt` (p034 44/44); stamp `stamp.txt` (24 files)

---

## Dependencies

- Depends on: `story-025-three-gun-slots.md`, `story-026-buy-stations.md`, `story-030-slot-machine.md` (boosted max spare) (same folder)
- Unlocks: None

## Calls beyond the design

- Enemy ammo drops removed; a rare Max Ammo power-up takes their place · chosen by the user 2026-12-03
- 2 % per kill, at most one per wave, the boss always drops one; none while only the pistol is carried · chosen 2026-12-03 (story creation), tune in playtest
- Fills spare only; magazines are untouched (as in CoD) · chosen 2026-12-03 (story creation)
- Lies for 20 s and blinks for the last 5 s · chosen 2026-12-03 (story creation)
- Watch item: with enemy ammo gone, check in playtest that the ammo crate at 500 keeps the guns fed
- The boss's guaranteed Max Ammo is also held back while only the pistol is carried: "none while the player carries only the pistol" read as covering every Max Ammo (`drop_roller.gd`) · kept 2026-12-04
- The tutorial "pickup" moment now fires only on a Max Ammo collect, because its text describes Max Ammo; a coffee pickup no longer triggers it (`tutorial_host.gd`) · kept 2026-12-04
- A Max Ammo walked over with every spare already full is not collected and stays until it expires, like the other drops when full (`drop_pickup.gd` `collect`) · kept 2026-12-04
- The wave's one Max Ammo resets when the next wave starts, so a straggler's drop after that counts toward the new wave (`wave_spawner.gd`) · kept 2026-12-04
- The case: a dark blue-grey box 0.7 × 0.4 × 0.45 m with a cyan lid, a glowing stripe and "MAX" on its face; it spins at 140°/s and bobs 0.2 m (`drops.tres`) · kept 2026-12-04
- The light and pillar: a cyan omni light, energy 3, range 7 m; a pillar 14 m tall, radius 0.07 m, at 50 % alpha; the hum at 0.35, heard to 25 m · kept 2026-12-04
- The collect: "MAX AMMO" in cyan with a dark outline, 14 % of screen height, punching ×1.6 over 0.18 s, held 1.8 s and fading over 0.5 s; the sting at full volume · kept 2026-12-04
- The expiry: the blink speeds up from 3 to 14 Hz over its last 5 s; the fizzle at 0.7; the puff is 32 cyan particles over 0.7 s, speed 3, size 0.35, growing then shrinking (`drops.tres`) · kept 2026-12-04
- The three placeholder sounds, made by `.scratch/gen_max_ammo_sounds.py` · kept 2026-12-04

## Completion Notes

- **Completed**: 2026-12-04, by `/build-all-stories 30-34` (autonomous; decisions in `production/session-logs/decision-log.md`).
- **Criteria**: 11/11 passing or deferred.
  - **Rules (1-7)**: covered by `.scratch/probes/p034.gd`, 44/44 (`production/qa/evidence/story-034-max-ammo/probe.txt`). It checks:
    - no enemy rolls the old ammo drop, and the dose drops are unchanged;
    - the 2 % edge, the wave's one, the boss's guaranteed one outside the wave's count, and none on pistol only;
    - the same seed gives the same drops over 200 kills;
    - the fill reaches the boosted max (360 for a LINE SMG), leaves magazines and the pistol alone, and emits "+N" once per filled slot;
    - the 20 s life, the blink from 15 s and the expiry.
  - The engine check confirmed: the clock is the scaled physics delta and stops when the tree is paused; nothing in `src/ai` reads the Max Ammo group, so enemies ignore it; the three tutorial texts are in `tutorial.tres`.
  - **Seen on screen**:
    - `01-on-ground.png`: the case, the cyan pillar and the lit floor, with a coffee drop beside it (small at that range).
    - `02-collected.png`: "MAX AMMO" across the screen, "+175" and "+43" over slots 2 and 3, the SMG spare rolling up.
    - `03-blink.png`: the case in its blink window. A still cannot show the blink rate.
    - `04-puff.png`: the cyan puff where the case was, with the pillar and light gone.
  - **Deferred, needs a playtest**: the hum, sting and fizzle by ear; the spin, bob and blink speed-up in motion; walking over it in play.
- **Deviations** (advisory):
  - Planned `src/ui/hud/hud.gd` was not changed: the "+N" uses story 025's existing signals.
  - Probe `p025.gd`'s two enemy-ammo-drop asserts were updated to the new rule.
  - The puff reads as a cyan cloud but is modest in size at 6 m; `max_ammo_puff_size` and `max_ammo_puff_speed` are the knobs.
  - The engine check's advisory: `drop_rng.randomize()` in `enemy_base.gd` `_ready` overwrites an RNG injected before `add_child` (the older `aim_rng` line does the same; the probes inject after).
  - Ammo now comes only from the ammo crate, the slot machine and Max Ammo; the crate's 500 price is a playtest watch item, not retuned here.
  - `p026` is 70/72 on the two canteen hold checks, as before this run.
- **Fix rounds**: 1. The vanish puff was a faint white half-dome. It is now cyan, and every puff, pillar and mark value moved into `drops.tres`. p034 44 and p025 41 after the fix.
- **Test Evidence**: tests waived at qa.level minimal; screenshots, the probe and the stamp are in `production/qa/evidence/story-034-max-ammo/`.
- **Reviewed by**: self, no independent review (solo mode; QL-TEST-COVERAGE and LP-CODE-REVIEW skipped). The engine check was by godot-gdscript-specialist.
