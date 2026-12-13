# Story 052: The economy online: points, buy stations, slot machine, doors and cards

> **Epic**: Multiplayer
> **Status**: Blocked
> **Layer**: N/A (minimal)
> **Type**: Integration
> **Estimate**: L
> **Manifest Version**: N/A (minimal — no control manifest)
> **Last Updated**: 2026-12-13

BLOCKED: waiting on decisions D5, D8 and D10 in `production/epics/multiplayer/EPIC.md`.

## Context

**GDD**: `design/game-brief.md`
**Requirement**: Brief MVP feature 43 "Online co-op"; multiplayer epic item 9.

**Why**: Points, buying and the slot machine are the run's choices (stories 024-034). In co-op, each player must spend their own points, and shared things (doors, the machine) must not be bought twice. Today the upgrade cards (story 038) pause the whole tree, which cannot happen for one player online.

**ADR Governing Implementation**: N/A (minimal — no ADRs)
**ADR Decision Summary**: N/A (minimal — no ADRs)
**ADR Version**: N/A (minimal — no ADRs)

**Engine**: Godot 4.7 | **Risk**: HIGH (4.7 timeline row in `docs/engine-reference/godot/VERSION.md`)
**Engine Notes**: The server-validated request pattern in `docs/engine-reference/godot/modules/networking.md` is how every buy is checked.

**Control Manifest Rules (this layer)**: N/A (minimal — no control manifest)

---

## Acceptance Criteria

- [ ] **Points per player** (D5).
  - Hits and kills pay the shooter, with the shooter's own heart bonus (×1.5, ×2).
  - Each player starts with 500, and their HUD shows their own balance with the roll, pops and cash sound.
- [ ] **Buying is checked by the host.**
  - Holding F at the ammo crate or the vending machine asks the host. The host checks the buyer's points, takes them, and gives the buyer the ammo or substances.
  - Everyone hears the buy, and the refuse feedback plays only for the buyer.
- [ ] **The slot machine is one player at a time** (D10).
  - A second player trying it sees "in use".
  - Everyone sees the lever, the reels, the count, the lines and the win, and hears its sounds.
  - The gun goes to the player who pulled.
  - Tier Luck and Line Luck are bought for the machine and help every player.
- [ ] **Doors are shared** (D5): one player pays, and the door opens for everyone, with its new spawn points. Two players buying at once pay once.
- [ ] **Upgrade cards online** (D8).
  - Each player gets their own three cards when a wave is cleared, and the game does not pause.
  - The next wave waits until every player has picked, or until the timer (data, 20 s) picks at random for anyone left.
  - Each screen shows who is still choosing.
  - Solo keeps today's pause.
- [ ] **Solo is unchanged.** The probes of stories 024-034 and 038 pass.

---

## Implementation Notes

- `points_earner.gd`, `buy_station.gd`, `vending_machine.gd`, `weapon_box.gd`/the slot machine, `buy_door.gd` and `upgrade_offer.gd` each split into a request (the buyer's machine) and a decision (the host).
- `upgrade_offer.gd` pauses the tree today (`_paused_tree.paused = true`). Online it shows the cards over a running game and blocks only the chooser's input.

---

## Out of Scope

- Sharing or giving points to a teammate.
- New items to buy.

---

## Files

- `src/economy/*` (points, buy stations, slot machine, cues), `src/levels/buy_door.gd`, `door_area.gd`
- `src/ui/upgrade_cards/upgrade_offer.gd`, `src/upgrades/*`, `src/waves/*` (waiting for picks)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

---

## Test Evidence

**Story Type**: Integration
**Required evidence**: tests waived at `qa.level` minimal (advisory). Required, in `production/qa/evidence/story-052-economy-online/`:
- retained screenshots from a client: a teammate at the slot machine with the reels spinning; the cards open with "waiting for 1 player";
- a probe log over ENet:
  - points paid to the right player;
  - a double door buy paid once;
  - the slot machine refused while in use;
  - the wave waiting for picks and the timer;
- the solo regression probes.

**Status**: [ ] Not yet created

---

## Dependencies

- Depends on: `story-049-shooting-online.md`, `story-051-own-heart-kit-and-pickups.md` (same folder)

## Decisions this story needs

- D5 (points per player, shared doors), D8 (cards without a pause), D10 (one player at the slot machine)
