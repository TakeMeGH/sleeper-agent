# Story 049: Shooting online: bullets, grenades and hits run by the host

> **Epic**: Multiplayer
> **Status**: Complete
> **Layer**: N/A (minimal)
> **Type**: Integration
> **Estimate**: L
> **Manifest Version**: N/A (minimal — no control manifest)
> **Last Updated**: 2026-12-13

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

- [x] **The host runs every bullet, grenade and blast.**
  - A player's shot asks the host to fire it, with the gun, start and direction.
  - The shooter sees their own muzzle flash, recoil, sound and bullet at once, with no wait for the host.
  - The host's bullet is the one that hits. When the two disagree, the host wins without a visible snap.
- [x] **Hits count once, for the shooter.**
  - The host applies damage, armour, pierce and pushback.
  - The shooter gets the hit and kill feedback, the "+N" points and the hitstop (local, D7).
  - Every player sees the blood, sparks and bullet holes at the same spot.
- [x] **Enemy bullets hit the player in their path.** The host runs them.
  - A player who is hit gets the heart-rate drop, the hit arc and the hit sound on their own screen only.
  - Teammates see that player flinch.
- [x] **Grenades and blasts.**
  - Everyone sees the arc, the trail, the blast and the scorch.
  - The shake is scaled by each player's own distance from the blast.
  - A blast lowers only its own shooter's heart rate (D12).
- [x] **No friendly fire** (D12): a player's bullets pass through teammates.
- [x] **Teammates' shots are heard** in 3D with their gun's own sound.
- [x] **A light fire-rate check:** the host refuses shots faster than the gun can fire, or from a gun the player does not hold.
- [x] **Shooting feels immediate** at 100 ms of added lag: a still enemy is hit where the crosshair is.
- [x] **Solo is unchanged.** Story 042's and 035's probes pass.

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

- **New:**
  - `src/net/shot_sync.gd`: the shot stream. Requests, the host's checks, SHOT/END/IMPACT/RESULT/LANDED/REFUSED/STRUCK, grenades (GRENADE/BLAST/BLAST_RESULT), handovers, teammates' shots heard.
  - `src/net/shot_sync_data.gd`, `assets/data/net/shot_sync.tres`: its numbers (rate tolerance, burst, origin offset, clamps, teammate capsule, timeouts, blast hit cap).
- **Changed, weapons:**
  - `src/weapons/bullets.gd`: drawn bullets, the teammate test for enemy bullets, net signals, `predict_player_shots`.
  - `src/weapons/gun.gd`: `bullet_mask()`, the grenade launch hook.
  - `src/weapons/grenade.gd`: drawn grenades, `spare` (D12), `target_hit`, `finish_drawn` / `finish_drawn_at` / `cancel_drawn`.
  - `src/weapons/weapon_holder.gd`: `predict_grenades`, `grenade_observer`.
- **Changed, players:**
  - `src/run/player_roster.gd`: creates ShotSync online; counts hits taken.
  - `src/player/player_snapshot.gd`: version 2, a hit counter byte for the flinch.
  - `src/player/remote_player.gd`: `hits_taken`, `shot_heard`, `hear_shot`.
  - `src/player/player_body.gd`, `player_body_data.gd`, `assets/data/net/player_body.tres`: the flinch, and the 4-voice shot pool.
  - `src/player/shift_ability.gd`: `local_hitstop`, `get_view_time_scale()` (D7).
  - `src/player/player_time.gd`: the live multiplier is the view's hitstop scale.
- **Changed, enemies:** `src/net/enemy_sync.gd`: a group, `find_enemy`, `net_id_of`, so ShotSync can name an enemy on the wire.
- **Changed, the session (the final suite's fix, story 045's files):** `src/net/session_transport.gd`, `src/net/session_data.gd`, `assets/data/net/session.tres`: ENet's throttle on unreliable packets never falls (`throttle_configure`), so the enemy and player streams are not dropped when the round trip moves.
- **Not changed, though the story listed them:**
  - `blast.gd`, `explosion.gd`: the shake already uses the local player's own distance.
  - `impact_effects.gd`: ShotSync calls it with the host's points.
  - `src/ai/enemy_base.gd`: enemy shots run through `bullets.gd`'s teammate test on the host.
  - `src/ui/hud/hit_arcs.gd`: a STRUCK reaches it through the player's own `hit_taken`.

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

**Status**: [x] Created: `production/qa/evidence/story-049-shooting-online-evidence.md`, with the three client screenshots, the p049 logs (230 / 0) and the solo regressions in `production/qa/evidence/story-049-shooting-online/`

---

## Dependencies

- Depends on: `story-047-players-in-the-world.md`, `story-048-enemies-and-waves-on-the-host.md` (same folder); `../last-dose/story-042-projectile-bullets.md`

## Decisions this story needs (confirmed by Abdul 2026-12-13: "keep all")

- D7 (local hitstop), D12 (no friendly fire)

## Completion Notes
**Completed**: 2026-12-13 (closed by `/build-all-stories 44-55`)
**Criteria**: 9/9 passing.
**What it is**:
- **One stream for shots.** `src/net/shot_sync.gd` sends raw packets, all reliable on channel 0, with every number in `assets/data/net/shot_sync.tres`. It exists online only, so solo takes today's path.
- **The client's own shot.** It plays at once as a drawn bullet: flash, recoil, sound and streak. The client asks the host with the gun, the start and the directions. The host fires that same shot, and the drawn copy is bound to the host's bullet at the echo, so there is no snap.
- **The host decides hits.** It applies damage, armour, pierce and pushback. Its RESULT is the shooter's `Gun.shot_hit`, so `gun_feel`, points, sounds and the overdose feel need no change. Its IMPACT draws the blood and marks at the same point on every other screen.
- **Enemy bullets** run on the host only and are tested against a 0.35 × 1.8 m teammate capsule. A hit goes as STRUCK to that player's machine, where its own `take_hit` runs. Teammates see a flinch through a hit counter in the player snapshot (version 2).
- **Grenades** are drawn at once and bound to the host's at the echo. The host's BLAST ends every copy at its centre, and each machine shakes by its own distance. The shooter gets a BLAST_RESULT with one shot id.
- **D12.** Bullets and blasts pass through teammates, and a blast lowers only its own shooter's heart rate.
- **D7.** Online, a kill's hitstop slows only the killer's view, gun and movement, through `PlayerTime`. `Engine.time_scale` is never touched online, and solo still freezes the engine.
- **Teammates' shots** are heard on a 4-voice 3D pool on their body, with the gun's own shot sound.
- **The host's checks:** a token bucket per gun (rate × 1.25, burst 3), the gun held and in hand, the start within 4 m, damage and pierce clamped, and non-finite numbers refused. A lost loadout is sent again.
**Deviations**: advisory only.
- **Files the story did not list.** `src/net/shot_sync*`, the player stream files and `enemy_sync.gd` carry the work.
  - `session_transport.gd`, `session_data.gd` and `session.tres` (story 045's) got the ENet throttle fix below.
  - `blast.gd`, `explosion.gd`, `impact_effects.gd`, `enemy_base.gd` and `hit_arcs.gd`, which the story lists, needed no change. The Files section says why.
- **The ENet throttle, found by the final suite.** Story 048's `hc` probe failed 2 of 4 runs on 049's code: the client got only 63-81% of the enemy records.
  - **Cause:** network-programmer measured it. ENet lowered its throttle to 2/32 for 11 s when the round trip rose from 17 to 24 ms at wave 2, and dropped the unreliable packets before sending them. The shot stream sent nothing reliable in that window.
  - **Fix:** the throttle now never falls (`throttle_configure`, numbers in `session.tres`).
  - **After it:** `hc` passed 5 of 5, and 3563 of 3564 records arrived in the final suite.
- **Story 047's probe was updated (a probe change).** It counted `ShotSync` as a teammate and the shot voices as stray sound. It now counts `get_remote_players()`, allows the `Shot3D` voices, and checks for exactly one `ShotSync` online.
**Test Evidence**: Integration; tests waived at qa.level minimal. Run: OBSERVED. Files: `production/qa/evidence/story-049-shooting-online/` and `production/qa/evidence/story-049-shooting-online-evidence.md`.
- **Screenshots from a client:** all three seen.
  - `01-own-shot-hits-enemy.png`: the client's own hit, with "+10".
  - `02-teammate-bullet-in-flight.png`: the host firing, with its streak.
  - `03-grenade-blast.png`: the host's blast, with the room lit orange.
- **p049 over ENet, final code (230 / 0):**
  - solo 6, shots 38, enemyfire 21, ff 19, cheat 23, lag 27, blast 46, feel 50.
  - Hit point at 100 ms of added lag each way: 14 of 14 hits, mean and max 0.0000 m.
  - Handovers: 0.000001 m or less.
  - Shot stream: 1256 B/s while firing a pistol.
- **Other probes:**
  - Story 048: 172 / 0.
  - Story 047: t 57, solo 21, r 88.
  - Story 045: 149 / 0.
- **Solo:**
  - p042 and p035r match the baseline line by line; p042 differs only in its frame-time measurement.
  - Regressions: 037 32/0; 039 65/0 (+2 not run, as before); 040 24/0; 043 68/0.
- **Run checks:** parse 20/20, import 0 errors, headless main and `game.tscn` 0 script errors.
- **Stamp:** 22 files, all UNCHANGED at stamping.
**Fix rounds**: 2, both in dev-story.
1. **From the engine check** (nothing blocking, 4 should-fix):
   - NaN requests refused;
   - a lost loadout sent again;
   - no Dictionary per bullet step;
   - a hitstop check that can fail;
   - 7 nits.
2. **From the final suite:**
   - the p047 probe update;
   - the ENet throttle fix.
**Reviewed by**: self, no independent review (solo mode). The engine check was by godot-gdscript-specialist and found nothing blocking.
- NOT SOURCEABLE, but run on 4.7.2 by the probes:
  - `send_bytes` / `peer_packet`;
  - the `PackedByteArray` encode/decode methods;
  - `Geometry3D.get_closest_point_to_segment`;
  - `CONNECT_ONE_SHOT`;
  - `is_finite`;
  - `ENetPacketPeer.throttle_configure` / `get_statistic`.
**Known limits**:
- **Thrown bodies.** A blast's thrown bodies fly on the host only; a client's corpse falls where it died. Skipped: scope_changes, listed for Abdul.
- **Props.** Pushable props are not online yet (story 050).
- **Drop detection takes 5-10 s, not 5 s.** ENet checks its timeout only when a resend is due, and the gaps between resends double. Measured 7.45-8.9 s on this code, so p047 `r` fails its 8.0 s limit in 3 of 4 runs. A drop timer in `Session` (story 045's design) would fix it. Skipped: scope_changes, listed for Abdul.
- **A decor door with no collider.** The canteen's decor door `canteen_door_enemy_b_7/door_b` lets bullets through.
- **Piercing shots.** The shooter's own streak of a piercing shot ends at the first enemy. The host's bullet pierces, and the second hit comes from its RESULT and IMPACT.
- **The kill push.** A bullet kill's corpse push shows on the shooter's screen only.
- **Hit timing.** STRUCK lands on arrival, while story 048's melee HIT lands when the swing is drawn.
- **Lag compensation.** None for moving enemies; out of scope, and story 055 measures it.
**Sign-off**: none needed (Integration).

## Calls beyond the design
- Each call is kept and logged on 2026-12-13 in `production/session-logs/decision-log.md`.
- **The stream:**
  - raw packets, all reliable on channel 0;
  - the client fires its own start and directions as a drawn bullet, bound at the echo (`src/net/shot_sync.gd`).
- **The host's checks** (`assets/data/net/shot_sync.tres`):
  - rate × 1.25 with a burst of 3;
  - the start within 4 m;
  - damage clamped × 6 and pierce clamped to 4;
  - a 0.35 × 1.8 m teammate capsule.
- **Flinch:** a hit counter byte in the player snapshot, version 1 → 2, so a version 1 snapshot is dropped (`src/player/player_snapshot.gd`).
- **Grenades:**
  - the drawn grenade holds at first contact until the host's blast;
  - radius and tint are derived, not sent;
  - BLAST_RESULT goes to the shooter and IMPACT to the others, capped at 32 hits;
  - REQUEST is reused for the launcher.
- **Blast damage:** the shooter's own blast damage is worked out on its own machine.
- **D7 online:**
  - movement pauses with the view;
  - mouse look and the HUD stay on real time;
  - the heart rate keeps running (`src/player/shift_ability.gd`, `player_time.gd`).
- **Teammates' shots:**
  - heard from SHOT and GRENADE events, once per accepted shot;
  - a 4-voice pool at head height;
  - only the main shot clip;
  - 0 dB offset, unit size 8, max distance 80 (`assets/data/net/player_body.tres`).
- **ENet throttle:** never falls (deceleration 0); interval 5000 ms and rise 2 as ENet's defaults (`assets/data/net/session.tres`).
