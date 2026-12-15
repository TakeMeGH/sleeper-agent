# Story 048: Enemies and waves run by the host

> **Epic**: Multiplayer
> **Status**: Ready
> **Layer**: N/A (minimal)
> **Type**: Integration
> **Estimate**: L
> **Manifest Version**: N/A (minimal — no control manifest)
> **Last Updated**: 2026-12-13

## Context

**GDD**: `design/game-brief.md`
**Requirement**: Brief MVP feature 43 "Online co-op"; multiplayer epic item 5.

**Why**: The waves are shared, so one machine must decide them. Today each enemy keeps one `_player` (`EnemyBase`) and aims, chases and swings at it.

**ADR Governing Implementation**: N/A (minimal — no ADRs)
**ADR Decision Summary**: N/A (minimal — no ADRs)
**ADR Version**: N/A (minimal — no ADRs)

**Engine**: Godot 4.7 | **Risk**: HIGH (4.7 timeline row in `docs/engine-reference/godot/VERSION.md`)
**Engine Notes**: `MultiplayerSpawner` and `MultiplayerSynchronizer` per `docs/engine-reference/godot/modules/networking.md`. Navigation runs on the host only.

**Control Manifest Rules (this layer)**: N/A (minimal — no control manifest)

---

## Acceptance Criteria

- [ ] **The host alone decides** enemy AI, navigation, the wave spawner, the enemy doors (story 040), drop rolls, the level exit and the level rotation. Clients run none of it, and no enemy is ever spawned twice.
- [ ] **Every player sees the same enemies**, smoothed:
  - spawns and doors opening;
  - movement and facing, and the walk, run, aim, attack, reload and stagger animations;
  - the boss's armour breaking;
  - the death tip-over, and bodies fading.
- [ ] **Enemies pick a target.** Each enemy targets the nearest living player it can reach, re-checked every few seconds (data). A downed or bled-out player (D4) is never a target.
  - Ranged enemies take firing spots relative to their target.
  - A melee swing hits the player it was aimed at, if they are still in reach.
  - When a target leaves the session, its enemies pick again.
- [ ] **More players, bigger waves** (D9): enemies per wave and boss health grow with the player count, by factors in data.
- [ ] **Bandwidth stays small:** enemy state is sent at a rate in data, and only what changed. Story 055 measures it.
- [ ] **Solo is unchanged.** The waves, doors and enemy probes (stories 008, 019, 021, 040) pass.

---

## Implementation Notes

- `EnemyBase._player` becomes `_target`, chosen by a host-only targeting step. Every read of `_player` (aim, chase, line of fire, `_player_chest()`) goes through it.
- On clients, enemy nodes are puppets: an `EnemyVisual` and a body moved by the synchronizer, with no `_think` and no navigation agent.
- Probes run two copies over ENet: one host, one client.

---

## Out of Scope

- Bullets and damage (story 049); drops being picked up (story 051).

---

## Files

- `src/ai/enemy_base.gd`, `melee_enemy.gd`, `ranged_enemy.gd`, `boss_enemy.gd`, `enemy_visual.gd`, `drop_roller.gd`
- `src/waves/*` (the spawner on the host), `src/levels/spawn_door.gd`, `spawn_doorway.gd`, `level_exit.gd`, `src/run/level_rotation.gd`
- New: `assets/data/net/coop_scaling.tres` and its script

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

---

## Test Evidence

**Story Type**: Integration
**Required evidence**: tests waived at `qa.level` minimal (advisory). Required, in `production/qa/evidence/story-048-enemies-and-waves-on-the-host/`:
- a retained screenshot from a client of a wave in progress;
- a probe log over ENet:
  - the same enemies on host and client, with the position error;
  - targets switching to the nearest player;
  - wave sizes for 1-4 players;
  - no double spawns;
- the solo regression probes.

**Status**: [ ] Not yet created

---

## Dependencies

- Levels (story 062): clients must now load the carpark as the single endless map (`assets/data/levels/levels.tres`, `endless`), not the canteen and plaza; there is no exit and no travel.
- Depends on: `story-047-players-in-the-world.md` (same folder)

## Decisions this story needs (confirmed by Abdul 2026-12-13: "keep all")

- D1 (the host decides), D4 (downed players are not targets), D9 (wave scaling)
