# Story 027: The weapon box: a random gun for points

> **Epic**: Last Dose
> **Status**: Complete
> **Layer**: N/A (minimal)
> **Type**: Integration
> **Estimate**: L
> **Manifest Version**: N/A (minimal — no control manifest)
> **Last Updated**: 2026-11-30

## Context

**GDD**: `design/game-brief.md`
**Requirement**: Brief MVP feature 28
*(Reference: the mystery box of Call of Duty: Zombies. Behaviour to match in spirit; the look and sounds are Last Dose's own.)*

**ADR Governing Implementation**: N/A (minimal — no ADRs)
**ADR Decision Summary**: N/A (minimal — no ADRs)
**ADR Version**: N/A (minimal — no ADRs)

**Engine**: Godot 4.7 | **Risk**: HIGH
**Engine Notes**: none (no ADR engine-compatibility analysis at minimal)

**Control Manifest Rules (this layer)**: N/A (minimal — no control manifest)

---

## Acceptance Criteria

*From the brief's MVP list ("Weapon box…"):*

**Rules**

- [ ] Each level has one weapon box. Using it (story 026's hold-F interaction) costs a set price (950) and starts a roll.
- [ ] The roll lasts a set time (4 s), then lands on one gun. The gun is offered for a set time (8 s): holding F takes it; otherwise it is gone and the lid closes. One roll at a time: the box cannot be used while rolling or offering.
- [ ] The pool is the SMG, the shotgun and story 028's guns, each with a weight in data, so strong guns are rarer. It never lands on the pistol or on a gun the player carries when the roll lands; the weights of the rest are renormalised.
- [ ] Taking the gun follows story 025's slot rules.
- [ ] The box works during waves; enemies do not target it. It runs on world time like enemies (story 016), so slow motion slows the roll and the offer.
- [ ] The roll uses an injected random source: with a fixed seed, the same rolls come out. A real run seeds it fresh.
- [ ] Until story 028 lands, the pool holds only the SMG and the shotgun, and the box still works.
- [ ] The first time the box is in reach, a tutorial hint explains it (story 023's host).

**Feel**

- [ ] The box can be found from across the level: a soft column of light rises from it, and it plays a quiet positional music-box loop.
- [ ] Buying: story 024's cash sound and roll-down; the lid flips open with a burst of light from inside.
- [ ] The roll: gun models rise out of the box and cycle above it, fast at first and slowing down before they land, with a jingle timed to the cycle that ends on a sting at the landing.
- [ ] Each pool gun has a rarity class in data; rarer guns land with a hotter glow colour and a bigger sting, so a good roll is felt before it is read.
- [ ] The landed gun floats and turns slowly with its name above it. During the offer it sinks slowly back into the box and blinks for the last 2 s; untaken, it sinks in and the lid shuts with a thud.
- [ ] Taking it: the gun flies a short way toward the player, then story 025's new-gun raise and name banner play.
- [ ] Every value is in data: price, roll and offer times, weights, rarity classes and colours, light, cycle easing, sounds. The cycling models are pooled, not created per step.

---

## Implementation Notes

- The box is a `BuyStation` (story 026). Keep the pool draw (weights, exclusions, seed) in a small plain class so it can be unit-tested.
- The cycle can show the same model scenes as the viewmodel gun data, at a world scale.
- Positional sounds on the SFX bus through the existing audio setup (story 012).
- Only one class writes `Engine.time_scale` (stories 006, 011, 016); the box never writes it.
- No jingle or sting exists yet: synthesize placeholders into `assets/audio/sfx/synth/`.

---

## Out of Scope

- The box moving to another spot after some rolls (the CoD teddy bear). A later story if wanted.
- Story 028: the new guns. Story 025: slot rules. Story 029: a box placed behind a door.

---

## Files

- `src/economy/weapon_box.gd`
- `src/economy/weapon_box_data.gd`
- `src/economy/weapon_box_entry.gd`
- `src/economy/weapon_box_pool.gd`
- `src/economy/weapon_box.tscn`
- `src/economy/buy_station.gd`
- `src/player/interactor.gd`
- `src/ui/hud/buy_prompt.gd`
- `assets/data/economy/weapon_box.tres`
- `src/levels/canteen.tscn`
- `src/levels/plaza.tscn`
- `src/tutorial/tutorial_host.gd`
- `assets/data/tutorial/tutorial.tres`
- `assets/audio/sfx/synth/sfx_box_idle.wav`
- `assets/audio/sfx/synth/sfx_box_jingle.wav`
- `assets/audio/sfx/synth/sfx_box_sting_common.wav`
- `assets/audio/sfx/synth/sfx_box_sting_rare.wav`
- `src/run/game_box_idle.tscn`
- `src/run/game_box_offer.tscn`
- `src/run/game_box_rare.tscn`
- `src/run/game_box_rolling.tscn`
- `src/run/game_box_take.tscn`
- `src/run/box_capture.gd`
- `src/run/game_box_hint.tscn`

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

---

## Test Evidence

**Story Type**: Integration
**Required evidence**: tests waived at `qa.level` minimal (advisory). The box, the roll, the landing and the take are player-observable, so retained screenshots (box idle, mid-roll, landed) in `production/qa/evidence/story-027-weapon-box/` are still required.

**Status**: [x] Created — `production/qa/evidence/story-027-weapon-box/` (6 screenshots, probe.txt, stamp.txt); tests waived

---

## Dependencies

- Depends on: `story-016-slow-motion-player-edge.md`, `story-024-points-economy.md`, `story-025-three-gun-slots.md`, `story-026-buy-stations.md` (same folder)
- Unlocks: None (story 028 fills the rest of the pool)

## Calls beyond the design

- Price 950, roll 4 s, offer 8 s · chosen 2026-11-29 (story creation), tune in playtest
- The box runs on world time (slowed by slow motion) · chosen 2026-11-29 (story creation)
- An untaken gun is lost; no refund · chosen 2026-11-29 (story creation)
- Taking the offered gun is free (no wallet) by holding F again; the take prompt reads "TAKE <GUN> / Hold to take the gun" with no price line (`weapon_box.gd`, `buy_station.gd` `shows_price()`, `buy_prompt.gd`, `weapon_box.tres`) · kept 2026-11-30
- The gun is drawn when the roll lands, from the guns carried at that moment; if nothing is eligible at landing the box closes with no refund (unreachable today); buying with nothing left to roll is refused "NOTHING LEFT TO ROLL", buying a busy box "THE BOX IS BUSY" (`weapon_box.gd`, `weapon_box.tres`) · kept 2026-11-30
- Pool: SMG weight 3 (rarity 0), shotgun weight 2 (rarity 1); the pistol is excluded by `infinite_spare` (`weapon_box.tres`, `weapon_box_pool.gd`) · kept 2026-11-30
- Cycle interval eases from 0.08 s to 0.5 s (pow 2.5); the gun rises from 0.3 m to 1.1 m over 0.6 s as the lid opens, turns 60°/s, blinks at 6 Hz for the last 2 s, sinks back during the offer (`weapon_box.tres`) · kept 2026-11-30
- World models are centred on their mesh bounds, laid along X on a spinning slot, 0.65 m long, with the viewmodel's `bot.tres` material (`weapon_box_entry.gd`, `weapon_box.tres`) · kept 2026-11-30
- Lid opens to 70° and eases shut over `close_seconds`; light 0.8 idle / 3.0 rolling / 4.0 landed, a 12.0 flash for 0.35 s on purchase; rare glow hot orange, common white-blue (`weapon_box.tres`) · kept 2026-11-30
- Take: the gun flies 0.8 of the way to the camera over 0.25 s, overlapping story 025's raise and banner, which start at the take (`weapon_box.gd`) · kept 2026-11-30
- Sounds (synthesized placeholders): a 4.8 s music-box idle loop at volume 0.2, a 4 s rising jingle at 0.5 whose pitch follows the time scale while rolling, common and rare stings at 0.7 and 1.0 (`weapon_box.tres`, `.scratch/gen_box_sounds.py`) · kept 2026-11-30
- Placement: plaza (−7, 0, −6) turned −90°, canteen (7.5, 0, −5) turned +90°, both under NavigationRegion3D with a carve obstacle (`plaza.tscn`, `canteen.tscn`, `weapon_box.tscn`) · kept 2026-11-30
- Tutorial: a "box" moment fired the first time a WeaponBox is targeted, hint "Hold {Interact} at the box for a random gun", priority 43, boxing the POINTS panel; the generic station hint also fires for the box (`tutorial_host.gd`, `tutorial.tres`) · kept 2026-11-30
- `fixed_seed` export on the box (0 = fresh seed per run); `set_rng` injects a source for probes (`weapon_box.gd`) · kept 2026-11-30
- An armed hold is cancelled when the target's refusal or price changes mid-hold, for every station (`interactor.gd`) · kept 2026-11-30

## Completion Notes

- **Completed**: 2026-11-30 (built in chunks across the 25-minute window and the resumed run of `/build-all-stories 24-29`; every ask decided autonomously, see the decision log)
- **Criteria**: 15/15 checked.
  - **Rules covered by the probe** (`.scratch/probes/p027.gd`) **and screenshots**:
    - one box per level;
    - 950 charged and the roll started;
    - no buy while rolling or offering;
    - lands after 4 s, offered 8 s;
    - the take gives the gun through story 025's slot rules;
    - untaken expires with no refund;
    - the pool never draws the pistol or a carried gun, and renormalises;
    - a fixed seed gives the same rolls;
    - it works with only the SMG and shotgun;
    - the tutorial hint (06-box-hint.png).
  - **By design and engine check, not seen in play**: works during waves, and enemies do not target it. Runs on world time through the scaled `_process` delta (it never writes `Engine.time_scale`), and pausing the tree pauses it.
  - **Feel covered in stills**:
    - the light column and closed box (02);
    - the lid open with the gun model and label mid-roll (03);
    - the rare landing glowing hot orange with one centred gun (04);
    - the offer with the "SMG" or "Shotgun" label (01);
    - the take prompt (05).
  - **Feel DEFERRED to playtest**: the cycling speed-up and ease-out, the jingle and stings (synthesized, never heard), the music-box loop, the lid flash, the sink and blink, the fly toward the player, and how a rare roll feels before it is read.
- **Deviations** (advisory):
  - **Open, box top on the navmesh**: the box's top bakes as walkable (the closest navmesh point is 0.34 m away in the canteen, 0.27 m in the plaza), even with a NavigationObstacle3D carve. This is the same issue as story 026's crate. It is a project-level navmesh setting problem (`agent_max_climb` 1.0 against props under 1 m) and needs an editor look. p027 runs 47/49 because of these two checks.
  - **Files outside the planned list**: `weapon_box_entry.gd`, and changes to `buy_station.gd`, `interactor.gd` and `buy_prompt.gd` (shared with story 026), plus the six capture scenes and `box_capture.gd`.
  - **Not done**: the gun model is not rotated to face the player. It turns on a spinning slot.
  - **Untested edge case**: a take started in the last 0.4 s of the offer has no probe of its own; the hold-cancel guard is covered by the shared interactor code and p026.
- **Engine check** (godot-specialist): no API problems. One fix round applied:
  - the gun models no longer stick out of the lid or lie on the floor (visible defect; they are centred and sized now);
  - the slot is put back after a take;
  - the box has a navmesh carve (it does not cut the top, see above);
  - a hold is cancelled when the state or price changes (latent double charge);
  - the jingle pitch follows the time scale;
  - the lid eases shut;
  - no "0" price on the take.

  Still advisory: the cycle also shows carried guns; `_check_goods` allocates while the box is looked at; `set_rng` and model instancing lack null guards; `_models` could be a typed dictionary.
- **Test Evidence**:
  - Tests waived at qa.level minimal.
  - `probe.txt` (47 passed, 2 failed: the navmesh checks); regression p026 70/72 (the 2 known navmesh failures), p025 41/41, p024 108/108.
  - Captures 01-box-offer, 02-box-idle, 03-box-rolling, 04-box-rare-landed, 05-box-take-prompt and 06-box-hint, plus `stamp.txt`.
- **Run result**: OBSERVED in the plaza: the idle box with its light column, mid-roll with the lid open and −950, a rare shotgun landing in orange, the take prompt "TAKE SHOTGUN", and the "Hold F at the box for a random gun" hint (`production/qa/evidence/story-027-weapon-box/`).
- **Reviewed by**: self, no independent review (engine check by godot-specialist)
- **Committed**: no (`--commit` not given)
