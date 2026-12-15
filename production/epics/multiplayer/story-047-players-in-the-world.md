# Story 047: Players in the world: own view per player, teammates as bodies

> **Epic**: Multiplayer
> **Status**: Ready
> **Layer**: N/A (minimal)
> **Type**: Integration
> **Estimate**: L
> **Manifest Version**: N/A (minimal — no control manifest)
> **Last Updated**: 2026-12-13

## Context

**GDD**: `design/game-brief.md`
**Requirement**: Brief MVP feature 43 "Online co-op"; multiplayer epic item 4.

**Why**: Every player needs their own first-person view, and needs to see the others. Today `src/run/game.tscn` has one `Player`, and the HUD (`StatusBar`), `Crosshair`, `UpgradeOffer` and others are wired to it by node path. `LevelBase.player_start` is one marker.

**ADR Governing Implementation**: N/A (minimal — no ADRs)
**ADR Decision Summary**: N/A (minimal — no ADRs)
**ADR Version**: N/A (minimal — no ADRs)

**Engine**: Godot 4.7 | **Risk**: HIGH (4.7 timeline row in `docs/engine-reference/godot/VERSION.md`)
**Engine Notes**: `MultiplayerSpawner`, `MultiplayerSynchronizer` and `set_multiplayer_authority()` are in `docs/engine-reference/godot/modules/networking.md`. Its "Common Mistakes" list setting authority on spawned nodes. The human rig and its animations come from story 020.

**Control Manifest Rules (this layer)**: N/A (minimal — no control manifest)

---

## Acceptance Criteria

- [ ] **Each player is in the run.** Every player in the session spawns at their own start point. Each level gets 4 start markers, so nobody overlaps.
- [ ] **What stays local.** Each player's camera, viewmodel, HUD, crosshair, screen looks (heart vignette, ability look), heart sound and own footsteps exist only on their own machine. A teammate has none of them there.
- [ ] **Each player moves themselves** (D1). Movement, the dive and aim respond on the player's own machine at once, as in solo.
  - The others receive that player's position, facing, look pitch and state (walking, diving and its phase, consuming, reloading, the gun in hand) at a rate set in data.
  - They show it smoothed (interpolated), with no jitter at 100 ms of added lag.
- [ ] **Teammates have bodies** (D13).
  - The human rig of story 020 with a player skin, tinted per player's colour.
  - Walk and run animations from speed, the body and arms following the look pitch, and the gun in hand as a prop per gun.
  - Poses for the dive and for drinking or smoking, a muzzle flash on their shots, and their footsteps in 3D.
  - Their Steam name (or "Player N" over ENet) above the head, readable across the level and faded behind walls.
- [ ] **Collisions.**
  - Players pass through each other, so nobody blocks a doorway or a stair for a teammate.
  - Every player collides with the world, props and the enemy-door barriers (story 040) as in solo.
- [ ] **A player who leaves** disappears cleanly: no body, no name, no errors.
- [ ] **Solo is unchanged:** one player, wired as today. The latest regression probes pass.

---

## Implementation Notes

- Split the player scene. The local player keeps everything. A `RemotePlayer` scene gets the body, the name and a synchronizer. Systems wired by node path in `game.tscn` (`StatusBar`, `Crosshair`, `UpgradeOffer`, …) are wired to the local player when it spawns, not in the scene file.
- Find every lookup of "the player" (`get_first_node_in_group("player")` in `enemy_base.gd`, `drop_pickup.gd`, `buy_door.gd`, `explosion.gd`, `slot_cues.gd`, …). Each becomes either "the local player" (screens, sound) or "the nearest player" (enemies, story 048).

---

## Out of Scope

- Enemies, shooting, pickups and the economy online (stories 048-052).
- Custom player models or cosmetics.

---

## Files

- `src/player/player.tscn`, `player_controller.gd`; new `src/player/remote_player.tscn`, `remote_player.gd` (+ `.uid`)
- `src/run/game.tscn` (players spawned, local wiring at spawn), `src/run/level_rotation.gd`, `src/levels/level_base.gd` (4 starts), `canteen.tscn`, `plaza.tscn` (markers)
- `src/ai/enemy_visual.gd` or a shared rig scene reused for the body; new `assets/data/net/player_body.tres`

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

---

## Test Evidence

**Story Type**: Integration
**Required evidence**: tests waived at `qa.level` minimal (advisory). Required, in `production/qa/evidence/story-047-players-in-the-world/`:
- retained screenshots from one player's view of a teammate walking, diving and drinking, with the name over their head;
- a probe log over ENet: spawn points, smoothing error at 100 ms of added lag, a leave;
- the solo regression probes.

**Status**: [ ] Not yet created

---

## Dependencies

- Levels (story 062): clients must now load the carpark as the single endless map (`assets/data/levels/levels.tres`, `endless`), not the canteen and plaza; there is no exit and no travel.
- Depends on: `story-045-menu-and-network-session.md` (same folder); `../last-dose/story-020-enemy-models-and-animations.md` (the rig)

## Decisions this story needs (confirmed by Abdul 2026-12-13: "keep all")

- D1 (each player moves themselves; the host decides the rest), D13 (how players look)
