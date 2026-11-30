# Story 024: Points: earning, the heart bonus and the points feel

> **Epic**: Last Dose
> **Status**: Complete
> **Layer**: N/A (minimal)
> **Type**: Logic
> **Estimate**: L
> **Manifest Version**: N/A (minimal — no control manifest)
> **Last Updated**: 2026-11-29

## Context

**GDD**: `design/game-brief.md`
**Requirement**: Brief MVP feature 25
*(Reference: the points economy of Call of Duty: Zombies, the brief's reference game. Behaviour to match, not a copy.)*

**ADR Governing Implementation**: N/A (minimal — no ADRs)
**ADR Decision Summary**: N/A (minimal — no ADRs)
**ADR Version**: N/A (minimal — no ADRs)

**Engine**: Godot 4.7 | **Risk**: HIGH
**Engine Notes**: none (no ADR engine-compatibility analysis at minimal)

**Control Manifest Rules (this layer)**: N/A (minimal — no control manifest)

---

## Acceptance Criteria

*From the brief's MVP list ("Points…") and its Player goal & fail state ("Nothing carries over between runs"):*

**Rules**

- [ ] A run starts with a set number of points (500). Points carry across levels for the whole run and go back to the start value on restart; nothing is saved.
- [ ] A shot that hits an enemy without killing it pays the hit amount (10). A shotgun blast pays once, however many pellets land. The shot that kills pays that enemy type's kill amount instead (melee 60, ranged 80, boss 400). Hits on the boss's armour count as hits.
- [ ] Heart bonus: each payout is multiplied by the band the heart rate is in at that moment: ×1 at 60–100, ×1.5 at 30–60 and 100–170, ×2 under 30 or over 170 (the danger countdown included). Payouts round to whole points.
- [ ] The wallet never goes below 0, and a spend is all or nothing: it either takes the whole price or takes nothing and reports that it failed. Stories 026, 027 and 029 spend through it.
- [ ] The run counts points earned (not only the balance); the run-end screen shows points earned this run.
- [ ] The first time points are paid, a tutorial hint (story 023's host, one hint at a time) says what points are and that stations, the box and doors take them.

**Feel**

- [ ] The status bar shows the balance. On a gain the number rolls up to the new value over a short time instead of snapping, with a quick punch (scale and bright flash). On a spend it rolls down with a red flash and a "−N" beside it.
- [ ] Each payout pops a "+N" near the crosshair, off the aim point, that rises and fades. Payouts close together merge into one running pop instead of a stream, so SMG fire stays readable. Kill pops are bigger than hit pops.
- [ ] Pops are coloured by the heart bonus: white at ×1, amber at ×1.5, red at ×2, with a "×1.5" or "×2" tag. While a bonus is active, the status bar shows the current multiplier, pulsing on the heartbeat (story 005's pulse), so the player can see that riding the edge pays.
- [ ] A soft tick on hit payouts and a brighter clink on kill payouts play on the SFX bus, quiet under gunfire; merged payouts share one tick, so fast fire does not machine-gun the sound. Every spend plays a cash sound.
- [ ] The roll, the pops and the punch run on real time, so hitstop and slow motion do not stall them.
- [ ] Every number is in data: start points, payouts, bands and multipliers, roll time, punch, pop size, colours, merge window and volumes. Pop labels are pooled, nothing is created per hit.

---

## Implementation Notes

- Pay from the existing hit path: `WeaponHolder.shot_hit` carries `killed` and the collider. Group a shot's rays before paying so a shotgun blast pays once. Read the bpm from `HeartRate`.
- The wallet is a plain, injected object (the run owns it), with signals such as `points_changed(balance, delta)` and `points_spent(amount)`, so the earning rule and the spend rule can be unit-tested without a scene.
- The status bar has five boxes (story 005). Put the balance where it stays readable, either in an existing box or as a narrow sixth one. That is a layout call for dev-story; screenshot it.
- No points sounds exist yet. Synthesize placeholders into `assets/audio/sfx/synth/` (as `sfx_dose_pickup.wav` was) until real ones are found.
- `src/weapons/real_clock.gd` already gives real time.

---

## Out of Scope

- Story 025: gun slots. Story 026: the stations. Story 027: the box. Story 029: doors. Each of those spends points through this story's wallet and plays this story's spend feel.

---

## Files

- `src/economy/points_data.gd`
- `src/economy/points_wallet.gd`
- `src/economy/points_earner.gd`
- `src/ui/hud/points_feel_data.gd`
- `src/ui/hud/points_counter.gd`
- `src/ui/hud/points_pop.gd`
- `src/ui/hud/points_capture.gd`
- `src/ui/hud/hud.gd`
- `src/ui/hud/hud_data.gd`
- `src/run/run_state.gd`
- `src/ui/run_end/run_end_screen.gd`
- `src/ui/run_end/run_end_data.gd`
- `src/audio/sfx_player.gd`
- `src/audio/audio_config.gd`
- `src/tutorial/tutorial_host.gd`
- `assets/data/economy/points.tres`
- `assets/data/ui/points_feel.tres`
- `assets/data/ui/hud.tres`
- `assets/data/audio/audio_config.tres`
- `assets/data/tutorial/tutorial.tres`
- `src/run/game.tscn`
- `src/run/game_points_hud.tscn`
- `src/run/game_points_pops.tscn`
- `src/run/game_points_spend.tscn`
- `src/run/game_points_hint.tscn`
- `src/run/game_points_end.tscn`
- `assets/audio/sfx/synth/sfx_points_tick.wav`
- `assets/audio/sfx/synth/sfx_points_clink.wav`
- `assets/audio/sfx/synth/sfx_points_cash.wav`

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

---

## Test Evidence

**Story Type**: Logic
**Required evidence**: tests waived at `qa.level` minimal (advisory). The counter, pops and multiplier are player-observable, so a retained screenshot in `production/qa/evidence/story-024-points-economy/` is still required.

**Status**: [x] Created — `production/qa/evidence/story-024-points-economy/` (5 screenshots, probe.txt 108/108, stamp.txt); tests waived

---

## Dependencies

- Depends on: `story-002-heart-rate-and-zones.md`, `story-005-status-bar-hud.md`, `story-008-enemies-and-waves.md`, `story-010-run-end-and-restart.md`, `story-023-tutorial.md` (same folder)
- Unlocks: `story-026-buy-stations.md`, `story-027-weapon-box.md`, `story-029-doors-to-new-areas.md` (same folder)

## Completion Notes

- **Completed**: 2026-11-29 (built and closed by `/build-all-stories 24-29`; every ask decided autonomously, see the decision log)
- **Criteria**: 12/12 checked, 6 rules covered by probe and screenshots, 6 feel criteria covered as stills and probe with their motion and sound deferred to playtest:
  - "Carry across levels" is met by structure (the wallet lives in RunState under Game; a level change only swaps LevelHolder). It was not walked through in a probe: DEFERRED to playtest.
  - Roll, punch, pop motion, heartbeat pulse and readability under SMG fire: DEFERRED (a still cannot show motion).
  - The synthesized tick, clink and cash sounds were never listened to (placeholders): DEFERRED.
  - Real time under hitstop and slow motion is probed (independent of `Engine.time_scale`), not seen in play: DEFERRED.
- **Deviations** (advisory):
  - Files outside the planned list: `points_feel_data.gd`, `points_capture.gd` (debug capture driver), `tutorial_host.gd` (to fire the hint) and five capture scenes.
  - `run_end_screen.gd`: the fourth stat row made the panel taller than the view at 720p, so the panel now refits on the CenterContainer's `sort_children` (existing behaviour changed).
  - `points_earner.gd:87` falls back to `80.0` bpm when no heart is wired (unreachable in `game.tscn`).
  - The run-end capture shows "WAVE REACHED 0" next to a session best of wave 7: a capture-driver artifact (totals set directly), not a game bug.
- **Engine check** (godot-specialist): no API problems. One fix round applied:
  - the run-end refit now holds after a resize;
  - the RealClock is reset when pops wake;
  - when the pool is full, the oldest pop is reused;
  - the counter shows 0 with no wallet.

  Still advisory: the counter processes every frame at rest (cheap), and the capture driver has an unchecked `wallet` and reads `screen._panel` (debug only).
- **Test Evidence**:
  - Tests waived at qa.level minimal.
  - Probe `.scratch/probes/p024.gd` → `production/qa/evidence/story-024-points-economy/probe.txt` (passed=108 failed=0).
  - Captures 01-hud-balance, 02-pops-heart-bonus, 03-spend-roll-down, 04-tutorial-hint, 05-run-end-points, plus `stamp.txt`.
- **Run result**: OBSERVED. Shown in the captures:
  - the sixth POINTS box with balance 1075 and a ×1.5 indicator;
  - pops: +10 white, +90 ×1.5 amber, +800 ×2 red;
  - a spend rolling down in red with −350;
  - the points hint boxing the POINTS panel;
  - the run-end screen with POINTS EARNED 2750.

  All are in `production/qa/evidence/story-024-points-economy/`.
- **Reviewed by**: self, no independent review (engine check by godot-specialist)
- **Committed**: no (`--commit` not given)

## Calls beyond the design

- Shotgun blast pays one hit, not one per pellet · chosen 2026-11-29 (story creation)
- Heart bands ×1 / ×1.5 / ×2 at 60–100 / 30–60 and 100–170 / under 30 and over 170 · chosen 2026-11-29 (story creation), tune in playtest
- Band edges: 60 and 100 pay ×1; exactly 30 and 170 pay ×1.5 ("under 30" / "over 170" read strictly) (`assets/data/economy/points.tres`) · kept 2026-11-29
- A shot pays each enemy it killed its kill amount, plus one hit amount if it also hurt an enemy it did not kill; one payout, one pop, one sound per shot; rounding on the shot total (`points_earner.gd`) · kept 2026-11-29
- Target dummies and shots after the run ended pay nothing (`points_earner.gd`) · kept 2026-11-29
- A merged pop takes the highest band in it and turns kill-sized once a kill is in it (`points_pop.gd`) · kept 2026-11-29
- Layout: a sixth narrow POINTS box at the far right (caption, "−N" top-right, 6 glyph cells up to 999999, multiplier line hidden at ×1); box widths now 8.75/9/4.5/9.5/9.25/6.5, so the other boxes are narrower (`assets/data/ui/hud.tres`) · kept 2026-11-29
- Colours: balance gold (1, 0.84, 0.4), white flash on gain, red on spend; pops and indicator white / amber (1, 0.72, 0.15) / red (1, 0.22, 0.18) (`points_feel.tres`) · kept 2026-11-29
- Counter: roll 0.45 s ease-out, punch ×1.3 over 0.25 s, flash 0.35 s, "−N" held 0.8 s and faded over 0.4 s (`points_feel.tres`) · kept 2026-11-29
- Pops: font 40 (hit) / 64 (kill) at 1080 reference, start (150, −70) px from the crosshair with a 36×22 golden-angle scatter, rise 90 px in 0.7 s, linger 0.6 s, fade 0.5 s, merge window 0.4 s, punch ×1.3 over 0.14 s, pool 8 (`points_feel.tres`) · kept 2026-11-29
- Heartbeat pulse of the multiplier: ×1.22 at the top of the beat, curve 3.0, alpha 0.55–1 (`points_feel.tres`) · kept 2026-11-29
- Sounds: synthesized tick (~1.6 kHz, 70 ms), clink (~2.6 and 4 kHz, 0.3 s), cash (thunk plus two bells, 0.6 s); volumes 0.25 / 0.35 / 0.5; sound merge window 0.4 s, separate from the pop window (`assets/data/audio/audio_config.tres`, generator `.scratch/gen_points_sounds.py`) · kept 2026-11-29
- Tutorial hint text "Hits and kills earn points; stations, the weapon box and doors take them", priority 45, 2–5 s; a first payout during the pending shoot hint is held and fired after it (`assets/data/tutorial/tutorial.tres`, `tutorial_host.gd`) · kept 2026-11-29
- The run-end panel refits after every layout (`run_end_screen.gd`) · kept 2026-11-29
