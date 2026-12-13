# Story 050: Props, slow-motion zones and time online

> **Epic**: Multiplayer
> **Status**: Blocked
> **Layer**: N/A (minimal)
> **Type**: Integration
> **Estimate**: L
> **Manifest Version**: N/A (minimal — no control manifest)
> **Last Updated**: 2026-12-13

BLOCKED: waiting on decisions D6 and D7 in `production/epics/multiplayer/EPIC.md`.

## Context

**GDD**: `design/game-brief.md`
**Requirement**: Brief MVP feature 43 "Online co-op"; multiplayer epic item 7. Feature 39 already planned for it: "One authority decides what is slowed, so a later multiplayer build could hand that to a server."

**Why**: Props tumble with real physics (stories 036 and 039), and the slow-motion zones (story 037) slow parts of the world. Both must match on every screen.
- Today the kill hitstop writes `Engine.time_scale` (`shift_ability.gd`), which would freeze the host's whole world.
- Today `run_end_screen.gd` also writes it.

**ADR Governing Implementation**: N/A (minimal — no ADRs)
**ADR Decision Summary**: N/A (minimal — no ADRs)
**ADR Version**: N/A (minimal — no ADRs)

**Engine**: Godot 4.7 | **Risk**: HIGH (4.7 timeline row in `docs/engine-reference/godot/VERSION.md`)
**Engine Notes**: Jolt bodies run on the host only. On clients they are kinematic copies moved by the synchronizer (`docs/engine-reference/godot/modules/physics.md` for Jolt and `networking.md` for sync).

**Control Manifest Rules (this layer)**: N/A (minimal — no control manifest)

---

## Acceptance Criteria

- [ ] **Props match on every screen.**
  - The host simulates the canteen's tables and the plaza's railings and bins.
  - Clients show them smoothed, including tumbling, landing on any side, and a railing falling off the balcony.
  - Props at rest send nothing.
  - Players and enemies collide with them the same way everywhere, and the balcony's invisible wall stops every player.
- [ ] **Zones go through the host.**
  - Any player's Shift in the slow zone asks the host, which places the zone (`TimeZones` decides on the host only).
  - Every player sees the edge and the tint and hears the place sound.
  - The zone's cooldown and duration belong to the player who placed it.
- [ ] **What a zone slows** (D6): enemies, every bullet, grenades and props, never a player. A teammate inside someone's zone moves at full speed.
- [ ] **Superspeed** is the player's own: they move fast on every screen, and nothing else changes speed.
- [ ] **No shared freeze** (D7): online, nothing writes `Engine.time_scale`. The killer's own view and gun hold still for the hitstop while the world goes on. Solo keeps today's hitstop.
- [ ] **Sounds in zones:** each machine pitches the voices inside a zone (`TimeZoneVoices`) from the zones it was sent.
- [ ] **Solo is unchanged.** The probes of stories 036, 037 and 039 pass.

---

## Implementation Notes

- On clients, a prop's `TimeZoneBody` is off, because the host already scaled it, and the synchronizer moves the copy.
- Story 037's `exclude_owner` becomes "exclude every player" online (D6). Check every caller of `time_scale_at`.

---

## Out of Scope

- New props, or zones with other effects.

---

## Files

- `src/levels/table.gd`, `src/time/time_zones.gd`, `time_zone_body.gd`, `time_zone_voices.gd`, `time_zone_look.gd`
- `src/player/shift_ability.gd` (zones through the host; the local hitstop), `src/ui/run_end/run_end_screen.gd`

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

---

## Test Evidence

**Story Type**: Integration
**Required evidence**: tests waived at `qa.level` minimal (advisory). Required, in `production/qa/evidence/story-050-props-zones-and-time-online/`:
- retained screenshots from a client: a table mid-tumble; a teammate's zone with an enemy slowed inside;
- a probe log over ENet:
  - prop and slowed-enemy position errors between host and client;
  - a teammate inside a zone at full speed;
  - `Engine.time_scale` never written online;
- the solo regression probes.

**Status**: [ ] Not yet created

---

## Dependencies

- Depends on: `story-048-enemies-and-waves-on-the-host.md`, `story-049-shooting-online.md` (same folder)

## Decisions this story needs

- D6 (zones never slow a player), D7 (local hitstop)
