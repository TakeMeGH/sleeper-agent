# Story 053: Down, revive, spectate, run end and level travel

> **Epic**: Multiplayer
> **Status**: Ready
> **Layer**: N/A (minimal)
> **Type**: Integration
> **Estimate**: L
> **Manifest Version**: N/A (minimal — no control manifest)
> **Last Updated**: 2026-12-13

## Context

**GDD**: `design/game-brief.md`
**Requirement**: Brief MVP feature 43 "Online co-op"; multiplayer epic item 10. In solo the run ends when the heart passes out or gives out (the brief's fail state). In co-op one player's failure must not end everyone's run.

**ADR Governing Implementation**: N/A (minimal — no ADRs)
**ADR Decision Summary**: N/A (minimal — no ADRs)
**ADR Version**: N/A (minimal — no ADRs)

**Engine**: Godot 4.7 | **Risk**: HIGH (4.7 timeline row in `docs/engine-reference/godot/VERSION.md`)
**Engine Notes**: none beyond `docs/engine-reference/godot/modules/networking.md`.

**Control Manifest Rules (this layer)**: N/A (minimal — no control manifest)

---

## Acceptance Criteria

- [ ] **Down** (D4). A player whose heart passes out or gives out goes down.
  - Their own view plays the death collapse (story 018) and stays on the floor.
  - They cannot move, shoot or consume.
  - A bleed-out timer (data, 30 s) shows on their screen and on the teammate panel.
  - Teammates see the body lying where it fell, with its name. Enemies ignore it.
- [ ] **Revive.** A teammate holds F beside a downed player for 3 s (data), with a progress ring. Letting go cancels it.
  - The revived player gets up at 80 bpm with their guns, points and substances.
  - A message names who revived whom.
- [ ] **Bleed out and return.** When the timer runs out, the player is out. Their camera follows a living teammate, and a click switches to the next one.
  - When the next wave starts, they return at a start point at 80 bpm, with their guns and points and the run's starting substances.
- [ ] **The run ends when every player is down or out at the same time.**
  - Everyone sees one results screen: time survived, the wave reached, and each player's kills, points and how they went down.
  - The host chooses Restart (everyone restarts) or Menu. Clients see "waiting for the host".
- [ ] **Level travel together.** When the exit opens, travel starts once every living player stands at it, and the screen shows how many are there ("2/3 at the exit").
  - Down or out players come along, and start the next level up, at 80 bpm.
  - Every screen fades together.
- [ ] **The host leaving** (D3) ends the run for everyone with a message, as story 045 does.
- [ ] **Solo is unchanged:** collapse, tip, results and restart as today (story 018's probe passes).

---

## Implementation Notes

- `death_collapse.gd` is the down animation, and it must be able to stand back up. Today it only ends in the tip and the results.
- `run_state` grows a per-player state (playing, down, out) and a shared end.

---

## Out of Scope

- Self-revive items, or revive upgrades on the cards.
- Spectating enemies or a free camera.

---

## Files

- `src/player/death_collapse.gd`, `src/run/run_state.gd` (or its equivalent), `src/run/level_rotation.gd`, `src/levels/level_exit.gd`
- `src/ui/run_end/run_end_screen.gd` and its scene (several players)
- New: `src/player/revive.gd`, `src/player/spectate_camera.gd` (+ `.uid`), `assets/data/net/revive.tres`

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

---

## Test Evidence

**Story Type**: Integration
**Required evidence**: tests waived at `qa.level` minimal (advisory). Required, in `production/qa/evidence/story-053-down-revive-run-end-and-travel/`:
- retained screenshots: a downed teammate with the timer and the revive ring; a spectator view; the shared results screen; the exit counter;
- a probe log over ENet:
  - down, revive, bleed out, return at the next wave;
  - the run ending only when all are down;
  - travel waiting for every living player;
- the solo regression probes.

**Status**: [ ] Not yet created

---

## Dependencies

- Levels (story 062): clients must now load the carpark as the single endless map (`assets/data/levels/levels.tres`, `endless`), not the canteen and plaza; there is no exit and no travel.
- Depends on: `story-051-own-heart-kit-and-pickups.md`, `story-048-enemies-and-waves-on-the-host.md` (same folder)

## Decisions this story needs (confirmed by Abdul 2026-12-13: "keep all")

- D3 (the host leaving), D4 (down, revive, bleed out)
