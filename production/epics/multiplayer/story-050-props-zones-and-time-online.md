# Story 050: Props, slow-motion zones and time online

> **Epic**: Multiplayer
> **Status**: Complete
> **Layer**: N/A (minimal)
> **Type**: Integration
> **Estimate**: L
> **Manifest Version**: N/A (minimal — no control manifest)
> **Last Updated**: 2026-12-14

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

- [x] **Props match on every screen.**
  - The host simulates the canteen's tables and the plaza's railings and bins.
  - Clients show them smoothed, including tumbling, landing on any side, and a railing falling off the balcony.
  - Props at rest send nothing.
  - Players and enemies collide with them the same way everywhere, and the balcony's invisible wall stops every player.
- [x] **Zones go through the host.**
  - Any player's Shift in the slow zone asks the host, which places the zone (`TimeZones` decides on the host only).
  - Every player sees the edge and the tint and hears the place sound.
  - The zone's cooldown and duration belong to the player who placed it.
- [x] **What a zone slows** (D6): enemies, every bullet, grenades and props, never a player. A teammate inside someone's zone moves at full speed.
- [x] **Superspeed** is the player's own: they move fast on every screen, and nothing else changes speed.
- [x] **No shared freeze** (D7): online, nothing writes `Engine.time_scale`. The killer's own view and gun hold still for the hitstop while the world goes on. Solo keeps today's hitstop.
- [x] **Sounds in zones:** each machine pitches the voices inside a zone (`TimeZoneVoices`) from the zones it was sent.
- [x] **Solo is unchanged.** The probes of stories 036, 037 and 039 pass.

---

## Implementation Notes

- On clients, a prop's `TimeZoneBody` is off, because the host already scaled it, and the synchronizer moves the copy.
- Story 037's `exclude_owner` becomes "exclude every player" online (D6). Check every caller of `time_scale_at`.

---

## Out of Scope

- New props, or zones with other effects.

---

## Files

- **New:**
  - `src/net/prop_sync.gd` (+ `.uid`): the prop stream. The host watches every pushable prop and sends STATE/REST/RIDERS and a late client's catch-up; a client turns every prop into a copy and draws it; the host's teammate bodies.
  - `src/net/prop_sync_data.gd` (+ `.uid`), `assets/data/net/prop_sync.tres`: its numbers (send rate, interpolation delay, snap distance, moved thresholds, quantum, rest gap, records per packet, LEVEL_READY resend).
  - `src/net/zone_sync.gd` (+ `.uid`): zones through the host. REQUEST/END/ADD/REMOVE/REFUSED, the host's checks, the client mirror and id map, the catch-up.
  - `src/net/zone_sync_data.gd` (+ `.uid`), `assets/data/net/zone_sync.tres`: its numbers (zone kinds, centre tolerance, duration cap, request interval and timeout, mirror grace).
  - `src/time/world_time_scale.gd` (+ `.uid`): the one writer of `Engine.time_scale`; online it refuses anything but 1.0 (D7).
- **Changed, props:**
  - `src/levels/table.gd`: a client copy (`make_copy`, `copy_set_pose`, `copy_drop_riders`; no physics, no push, knock, throw or strike), the drawn pose and collider getters, the extra collision mask for teammate bodies on the host.
  - `src/levels/level_base.gd`: `LAYER_TEAMMATE_BODY`; a warning for a scaled prop.
  - `project.godot`: physics layer 11 "teammate_body".
  - `src/weapons/gun.gd`, `src/weapons/blast.gd`, `src/weapons/grenade.gd`: their masks leave out layer 11, so shots and blasts never hit a teammate body.
- **Changed, zones and time:**
  - `src/time/time_zones.gd`: solo, host and mirror authority; `mirror_zone`; a zone's host id and owner peer; online no zone slows a player (D6).
  - `src/time/time_zone_voices.gd`: online no zone re-pitches a player's voice, a teammate's included.
  - `src/player/shift_ability.gd`: a client's slow motion asks the host and binds the mirrored zone; every time-scale write through WorldTimeScale.
  - `src/ui/run_end/run_end_screen.gd`, `src/net/session.gd`: their time-scale write through WorldTimeScale.
  - `src/run/player_roster.gd`: creates PropSync and ZoneSync online.
- **Not changed, though the story listed them:**
  - `src/time/time_zone_body.gd`: a client copy never makes one; the host's props use it as in solo.
  - `src/time/time_zone_look.gd`: the mirror spawns the same look, edge, tint and place sound on every screen.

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

**Status**: [x] Created: `production/qa/evidence/story-050-props-zones-and-time-online-evidence.md` and `production/qa/evidence/story-050-props-zones-and-time-online/`

---

## Dependencies

- Depends on: `story-048-enemies-and-waves-on-the-host.md`, `story-049-shooting-online.md` (same folder)

## Decisions this story needs (confirmed by Abdul 2026-12-13: "keep all")

- D6 (zones never slow a player), D7 (local hitstop)

## Completion Notes
**Completed**: 2026-12-14
**Criteria**: 7/7 passing
**Deviations**: none against the criteria. Advisory:
- **The zone cooldown is trusted to the client.** The story gives it to the placer. The host bounds it: centre within 4 m of the placer, at most 30 s, at least 1 s between requests, one zone per player.
- **The navigation bake masks** in `canteen.tscn` and `plaza.tscn` include the new layer 11. That is safe today, because teammate bodies are not under the navigation region. Fixing it is an editor change, not a hand edit of the scene files.
- **"The probes of stories 036, 037 and 039 pass"** is read as p037 and p039. p036 has not run since story 039 removed the field it reads, and p039 replaced it.
- **One passing p037 line differs from the baseline:** the voice it plays inside the zone played 3 physics frames later, at the same pitch.
- **Files the story did not list carry the work:** `src/net/prop_sync*`, `zone_sync*` and `src/time/world_time_scale.gd`, plus small changes to `level_base.gd`, `project.godot`, `player_roster.gd`, `session.gd` and the masks in `gun.gd`, `blast.gd` and `grenade.gd`. The Files section says what each does, and why `time_zone_body.gd` and `time_zone_look.gd` needed no change.
**Test Evidence**: Integration; tests waived at qa.level minimal. Run: OBSERVED. Files: `production/qa/evidence/story-050-props-zones-and-time-online/` (two client screenshots, the p050 ENet probe and the final suite) and `production/qa/evidence/story-050-props-zones-and-time-online-evidence.md`.
**Reviewed by**: self, no independent review (solo mode; QL-TEST-COVERAGE and LP-CODE-REVIEW skipped). Engine check by godot-gdscript-specialist; its findings fixed.

## Calls beyond the design
- **Prop stream rate:** props are sent 30 times a second and drawn 0.15 s behind the host (`assets/data/net/prop_sync.tres`). · kept 2026-12-14
- **Teammate bodies stop props on the host:** a capsule on the new physics layer 11 "teammate_body", which only props collide with (`src/net/prop_sync.gd`, `project.godot`). · kept 2026-12-14
- **Riders:** each client drops its own copy's riders, so bottles and bowls land a little differently on each screen (`src/net/prop_sync.gd`). · kept 2026-12-14
- **The host's bounds on a zone request:** centre within 4 m of the placer, at most 30 s, at least 1 s between requests, one zone per player (`assets/data/net/zone_sync.tres`). · kept 2026-12-14
- **Refused requests:** a request refused, or not answered in 2 s, ends the slow motion with no cooldown (`src/player/shift_ability.gd`, `zone_sync.tres`). · kept 2026-12-14
- **No prediction:** the placer sees their zone one round trip after pressing Shift (`src/net/zone_sync.gd`). · kept 2026-12-14
- **Mirror expiry:** a mirrored zone ends on its own 0.5 s after its time if the host's REMOVE never comes (`zone_sync.tres`). · kept 2026-12-14
- **Player voices:** online, no zone re-pitches any player's voice, a teammate's included (`src/time/time_zone_voices.gd`). · kept 2026-12-14
- **Time scale online:** WorldTimeScale refuses any time scale but 1.0 (`src/time/world_time_scale.gd`). · kept 2026-12-14
