# Story 049: Shooting online: bullets, grenades and hits run by the host

> **Epic**: Multiplayer
> **Status**: Blocked
> **Layer**: N/A (minimal)
> **Type**: Integration
> **Estimate**: L
> **Manifest Version**: N/A (minimal — no control manifest)
> **Last Updated**: 2026-12-13

BLOCKED: waiting on decisions D7 and D12 in `production/epics/multiplayer/EPIC.md`, and on story 042 (projectile bullets) being built.

## Context

**GDD**: `design/game-brief.md`
**Requirement**: Brief MVP feature 43 "Online co-op"; multiplayer epic item 6.

**Why**: A hit must count once, for the right player, and look the same on every screen. Story 042 puts every bullet in one `Bullets` node so that the host can own them.

**ADR Governing Implementation**: N/A (minimal — no ADRs)
**ADR Decision Summary**: N/A (minimal — no ADRs)
**ADR Version**: N/A (minimal — no ADRs)

**Engine**: Godot 4.7 | **Risk**: HIGH (4.7 timeline row in `docs/engine-reference/godot/VERSION.md`)
**Engine Notes**: The server-authoritative RPC pattern ("any_peer" request, validated on the server, then broadcast) is in `docs/engine-reference/godot/modules/networking.md`. Use "reliable" for hits and "unreliable" only for cosmetic streams.

**Control Manifest Rules (this layer)**: N/A (minimal — no control manifest)

---

## Acceptance Criteria

- [ ] **The host runs every bullet, grenade and blast.**
  - A player's shot asks the host to fire it, with the gun, start and direction.
  - The shooter sees their own muzzle flash, recoil, sound and bullet at once, with no wait for the host.
  - The host's bullet is the one that hits. When the two disagree, the host wins without a visible snap.
- [ ] **Hits count once, for the shooter.**
  - The host applies damage, armour, pierce and pushback.
  - The shooter gets the hit and kill feedback, the "+N" points and the hitstop (local, D7).
  - Every player sees the blood, sparks and bullet holes at the same spot.
- [ ] **Enemy bullets hit the player in their path.** The host runs them.
  - A player who is hit gets the heart-rate drop, the hit arc and the hit sound on their own screen only.
  - Teammates see that player flinch.
- [ ] **Grenades and blasts.**
  - Everyone sees the arc, the trail, the blast and the scorch.
  - The shake is scaled by each player's own distance from the blast.
  - A blast lowers only its own shooter's heart rate (D12).
- [ ] **No friendly fire** (D12): a player's bullets pass through teammates.
- [ ] **Teammates' shots are heard** in 3D with their gun's own sound.
- [ ] **A light fire-rate check:** the host refuses shots faster than the gun can fire, or from a gun the player does not hold.
- [ ] **Shooting feels immediate** at 100 ms of added lag: a still enemy is hit where the crosshair is.
- [ ] **Solo is unchanged.** Story 042's and 035's probes pass.

---

## Implementation Notes

- The shooter's bullet is drawn locally until the host's copy reaches the client; then the local one hands over to it.
- `Gun.shot_hit` on the shooter's machine comes from the host's result, so the systems listening to it (`gun_feel`, `points_earner`, `sfx_player`, `overdose_feel`) need no change. They hear the hit a round trip later.

---

## Out of Scope

- Lag compensation (rewinding enemies to where the shooter saw them); measure first, in story 055.
- Anti-cheat beyond the fire-rate check (co-op with friends).

---

## Files

- `src/weapons/bullets.gd` (story 042), `gun.gd`, `weapon_holder.gd`, `grenade.gd`, `blast.gd`, `explosion.gd`, `impact_effects.gd`
- `src/ai/enemy_base.gd` (enemy shots on the host)
- `src/ui/hud/hit_arcs.gd` (hits from the host)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

---

## Test Evidence

**Story Type**: Integration
**Required evidence**: tests waived at `qa.level` minimal (advisory). Required, in `production/qa/evidence/story-049-shooting-online/`:
- retained screenshots from a client: their own shot hitting an enemy; a teammate's bullet in flight; a grenade blast;
- a probe log over ENet:
  - hits counted once;
  - points to the right player;
  - no friendly fire;
  - the hit point error at 100 ms of added lag;
- the solo regression probes.

**Status**: [ ] Not yet created

---

## Dependencies

- Depends on: `story-047-players-in-the-world.md`, `story-048-enemies-and-waves-on-the-host.md` (same folder); `../last-dose/story-042-projectile-bullets.md`

## Decisions this story needs

- D7 (local hitstop), D12 (no friendly fire)
