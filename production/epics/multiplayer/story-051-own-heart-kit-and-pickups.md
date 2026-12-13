# Story 051: Each player's own heart, substances, abilities and pickups

> **Epic**: Multiplayer
> **Status**: Blocked
> **Layer**: N/A (minimal)
> **Type**: Integration
> **Estimate**: L
> **Manifest Version**: N/A (minimal — no control manifest)
> **Last Updated**: 2026-12-13

BLOCKED: waiting on decisions D4 and D5 in `production/epics/multiplayer/EPIC.md`.

## Context

**GDD**: `design/game-brief.md`
**Requirement**: Brief MVP feature 43 "Online co-op" ("Each player has their own heart, substances, guns and points"); multiplayer epic item 8.

**Why**: The heart is the game. Each player steers their own heart, and teammates need to see how close each other is to the edge.

**ADR Governing Implementation**: N/A (minimal — no ADRs)
**ADR Decision Summary**: N/A (minimal — no ADRs)
**ADR Version**: N/A (minimal — no ADRs)

**Engine**: Godot 4.7 | **Risk**: HIGH (4.7 timeline row in `docs/engine-reference/godot/VERSION.md`)
**Engine Notes**: none beyond `docs/engine-reference/godot/modules/networking.md` (RPC reliability: pickups and heart failures are reliable).

**Control Manifest Rules (this layer)**: N/A (minimal — no control manifest)

---

## Acceptance Criteria

- [ ] **Per player.** Everything below belongs to one player, runs on that player's own machine as in solo, and starts as a solo run starts:
  - the heart rate, its zone and the danger countdown;
  - passing out and heart attack;
  - coffee and cigarette counts and consuming;
  - Shift and its cooldown, superspeed and the dive;
  - the gun slots, ammo, reloads and Overdose.
- [ ] **Hits come from the host.** An enemy hit (story 049) lowers the heart rate of the player it hit, and only theirs.
- [ ] **Teammates see each other's state.** Each player's heart rate, zone, substance counts and gun in hand reach the others for the teammate panel (story 054) and the body (story 047), at a rate in data.
- [ ] **A failing heart reports to the host.** Passing out or a heart attack tells the host, which starts that player's down state (story 053, D4). In solo it ends the run as today.
- [ ] **Pickups** (D5): the host decides each pickup.
  - A substance drop goes to the first player who touches it, and disappears for everyone.
  - Max Ammo fills every player's guns, with the banner and sting on every screen.
- [ ] **Upgrades are personal.** An upgrade card (story 038) changes only the player who picked it.
- [ ] **Solo is unchanged.** The heart, substances, Shift, dive and drop probes pass.

---

## Implementation Notes

- The heart runs on its owner's machine, since its inputs (holding Q and E) are local. The host sends hits and receives failures and the state the teammate panel needs. Cheating does not matter between friends in co-op.
- `drop_pickup.gd` looks up "the player" today. It becomes an `Area3D` on the host that asks which player entered.

---

## Out of Scope

- Down, revive and spectating (story 053).
- The teammate panel's look (story 054).

---

## Files

- `src/heart/heart_rate.gd`, `src/dosing/*`, `src/player/shift_ability.gd`, `dive_state.gd`
- `src/ai/drop_pickup.gd`, `drop_roller.gd`, `src/upgrades/*`
- New: `src/net/player_state_sync.gd` (+ `.uid`)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

---

## Test Evidence

**Story Type**: Integration
**Required evidence**: tests waived at `qa.level` minimal (advisory). Required, in `production/qa/evidence/story-051-own-heart-kit-and-pickups/`:
- a retained screenshot from each of two players with different heart rates and zones;
- a probe log over ENet:
  - a hit lowering only the hit player's heart;
  - a pickup taken once;
  - Max Ammo filling both;
  - a failure reported to the host;
- the solo regression probes.

**Status**: [ ] Not yet created

---

## Dependencies

- Depends on: `story-047-players-in-the-world.md`, `story-049-shooting-online.md` (same folder)

## Decisions this story needs

- D4 (a failing heart puts a player down), D5 (pickups and Max Ammo)
