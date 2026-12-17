# Story 066: Buyable gates: the artist's gate as an area door

> **Epic**: Last Dose
> **Status**: Complete
> **Layer**: N/A (minimal)
> **Type**: Integration
> **Estimate**: L
> **Manifest Version**: N/A (minimal — no control manifest)
> **Last Updated**: 2026-12-15

## Context

**GDD**: `design/game-brief.md`
**Requirement**: Brief MVP feature 30 (doors to new areas: gates or debris bought with points; an opened area opens with weight). Build order step 11: "Playtest the gate prices".

**Why**: Today's buy door (story 029, `BuyDoor`) is a barred gate that its `DoorArea` builds itself, inside a small room. The carpark's area doors are the artist's own gates (A–C, each with a red light, `docs/art/carpark-placement.md`). They need to be bought and opened the same way.

**What is known (2026-12-15):**
- `BuyDoor` already has the price, the hold-F buy, the opening with weight (rise, rattle, dust, shake, sting), the run-state key and the `opened` signals that rebake the navmesh.
- It builds its own bars. It can't wrap a model someone else made.
- Gate B's boom (1.33 m) and gate A's truck are the parts that block today.

**ADR Governing Implementation**: N/A (minimal — no ADRs)
**ADR Decision Summary**: N/A (minimal — no ADRs)
**ADR Version**: N/A (minimal — no ADRs)

**Engine**: Godot 4.7 | **Risk**: HIGH (4.7 timeline row in `docs/engine-reference/godot/VERSION.md`)
**Engine Notes**: none (no ADR engine-compatibility analysis at minimal).

**Control Manifest Rules (this layer)**: N/A (minimal — no control manifest)

---

## Acceptance Criteria

*From the brief's feature 30:*

- [ ] **Any gate model can be a buyable gate.** A gate node wraps the artist's model, names which part moves and how (lifts, rolls up, slides, or simply goes), and names the area it opens (story 065).
- [ ] **Closed, it blocks and reads as buyable.** It stops the player, enemies and shots. Its price shows when the player looks at it, and its light is red.
- [ ] **Hold F to buy**, with the buy, refuse and spend feedback of the other stations, at a price that is data per gate.
- [ ] **It opens with weight:**
  - the moving part moves;
  - dust, a heavy positional sound, a camera shake for a player nearby, and a sting;
  - the light turns from red to green, or goes off.
- [ ] **Open, it lets everyone through.** The blocking collider goes at the passable point. Enemies path through it within a few seconds (navmesh rebake or link). Its area's spawn points switch on.
- [ ] **The state lives in the run.** It stays open for the run, and a restart closes it again.
- [ ] **Story 029's rooms are unchanged.** `DoorArea` and its built-in bars still work in the canteen and plaza.
- [ ] **Evidence.** Screenshots of a gate closed with its price, mid-opening and open with an enemy coming through, plus a probe of buy, refuse, open and restart.

---

## Implementation Notes

- Split `BuyDoor` into the buy-and-open logic and the bars look, so the same logic drives both the bars and an artist's model. Avoid a second buy-door class.
- If a gate model has no separate moving part, it can simply hide its blocking part as it opens. The artist's commit guide says how to export a moving part.

---

## Out of Scope

- Which carpark gate opens which area, and their prices (story 068).
- Debris barriers: the same node can handle them later.

---

## Files

- `src/levels/buy_door.gd`: the buy-and-open logic with five look hooks and `_make_passable`; story 029's bars are the default look
- `src/levels/buy_gate.gd` (new, `BuyGate extends BuyDoor`) and `src/levels/buy_gate.tscn` (new): wraps an artist's gate model; moves a part by offset or rotation, or plays the model's own open animation in step; light red to green
- `src/levels/buy_door_data.gd`: `open_light_color`; `assets/data/levels/buy_gate.tres` (new): "SECURITY GATE", 1000 points
- `src/levels/level_base.gd`: `request_navigation_rebake()` made public
- `src/levels/test_areas.tscn`: Gate12 (the boom, rotation) and Gate23 (gate C, two leaves, its animation) with red lights and booth colliders
- `src/run/gate_capture.gd` (new) and `src/run/game_gate_closed.tscn`, `game_gate_opening.tscn`, `game_gate_open_enemy.tscn` (new): captures
- Probe: `.scratch/probes/p066.gd`
- Evidence: `production/qa/evidence/story-066-buyable-gates/`

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

---

## Test Evidence

**Story Type**: Integration
**Required evidence**: tests waived at `qa.level` minimal (advisory). Required: the probe log and the retained screenshots above, in `production/qa/evidence/story-066-buyable-gates/`.

**Status**: [x] Probe logs and screenshots retained (tests waived at qa.level minimal)

---

## Dependencies

- Depends on: `story-065-areas-switch-on-spawn-points.md` (same folder)
- Also touches: stories 026-029 (buy stations, doors), 018 (fades)

## Completion Notes
**Completed**: 2026-12-15
**Criteria**: 8/8 passing
**Deviations**: advisory:
- A gate with a wrong animation name, or a model with no AnimationPlayer, fails with an engine error instead of a clear message (engine check). Story 067's level check is to name it.
- Screenshots 01 and 02 were taken before gate 2-3 became the two-leaf gate C. They show gate 1-2 (the boom) correctly, with the old boom small in the far doorway.
- The gate model has no collider of its own: the blocking box does the blocking. In the carpark the `gates` node is in `generated_collision`; where the gates sit there is story 068's call.
- Looking at a gate also triggers the tutorial's door moment (`TutorialHost` checks `is BuyDoor`).

**Fix rounds**: 1. A gate can play the model's own open animation in step with the opening, for gates whose parts move apart (carpark gates C and D).

**Test Evidence**: waived at qa.level minimal. Retained in `production/qa/evidence/story-066-buyable-gates/`:
- `p066-gates.log` (19/19): the closed gate blocks walking, paths and shots; refuse at 999 points, buy at 1000; the area opens 2 frames after the passable point; the nav rebake takes 3.4 ms on the test map; the enemy reaches the player in 4.0 s; the light goes red to green; restore and restart work; the two leaves reach ±2.7 m.
- `p066-canteen.log` (3/3).
- Screenshots 01-03.

**Reviewed by**: self, no independent review

## Calls beyond the design
- `BuyGate` is a thin subclass of `BuyDoor`. `BuyDoor` keeps all the logic, and its look is five hooks; story 029's bars are the default (`src/levels/buy_door.gd`, `src/levels/buy_gate.gd`) · kept 2026-12-15
- How a gate moves:
  - an offset or a rotation of one part, or the model's own animation (`open_animation`);
  - "simply goes" is the part vanishing at the passable point.

  (`src/levels/buy_gate.gd`) · kept 2026-12-15
- The gate light turns green when bought rather than going off (`open_light_color` in `BuyDoorData`) · kept 2026-12-15
- A gate is "SECURITY GATE", 1000 points, with the door's timings, sounds and shake (`assets/data/levels/buy_gate.tres`) · kept 2026-12-15
- A bought gate's area opens only after the navigation rebake lands, so new enemies can path out at once (`src/levels/buy_gate.gd`) · kept 2026-12-15
- No sideways rattle while a gate plays its animation (`src/levels/buy_gate.gd`) · kept 2026-12-15
