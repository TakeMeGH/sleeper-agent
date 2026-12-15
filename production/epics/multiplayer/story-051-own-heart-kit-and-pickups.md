# Story 051: Each player's own heart, substances, abilities and pickups

> **Epic**: Multiplayer
> **Status**: Complete
> **Layer**: N/A (minimal)
> **Type**: Integration
> **Estimate**: L
> **Manifest Version**: N/A (minimal — no control manifest)
> **Last Updated**: 2026-12-14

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

- [x] **Per player.** Everything below belongs to one player, runs on that player's own machine as in solo, and starts as a solo run starts:
  - the heart rate, its zone and the danger countdown;
  - passing out and heart attack;
  - coffee and cigarette counts and consuming;
  - Shift and its cooldown, superspeed and the dive;
  - the gun slots, ammo, reloads and Overdose.
- [x] **Hits come from the host.** An enemy hit (story 049) lowers the heart rate of the player it hit, and only theirs.
- [x] **Teammates see each other's state.** Each player's heart rate, zone, substance counts and gun in hand reach the others for the teammate panel (story 054) and the body (story 047), at a rate in data.
- [x] **A failing heart reports to the host.** Passing out or a heart attack tells the host, which starts that player's down state (story 053, D4). In solo it ends the run as today.
- [x] **Pickups** (D5): the host decides each pickup.
  - A substance drop goes to the first player who touches it, and disappears for everyone.
  - Max Ammo fills every player's guns, with the banner and sting on every screen.
- [x] **Upgrades are personal.** An upgrade card (story 038) changes only the player who picked it.
- [x] **Solo is unchanged.** The heart, substances, Shift, dive and drop probes pass.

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

- **New:**
  - `src/net/player_state_sync.gd` (+ `.uid`): each player's state to the others. STATE at 10 Hz and reliable on a zone or danger change; FAILED from the client; the host forwards, records failures (`player_heart_failed`, `get_failures`, `clear_failure` for story 053) and takes a failure from STATE when FAILED never came; a failed player's input locked.
  - `src/net/player_state_sync_data.gd` (+ `.uid`), `assets/data/net/player_state_sync.tres`: its numbers (send rate, reliable merge, sequence reset, substance kinds, the input lock on failure, the debug delay).
  - `src/net/pickup_sync.gd` (+ `.uid`): pickups decided on the host. SPAWN/REMOVE/GIVE/ANSWER/CARRY, the host's distance test against every player, held offers and their timeout, the client copies, Max Ammo on every machine, the late catch-up, no double grant.
  - `src/net/pickup_sync_data.gd` (+ `.uid`), `assets/data/net/pickup_sync.tres`: its numbers (offer timeout, retry, copy grace, teammate take sound, pickup kinds; points at `assets/data/drops/drops.tres`).
- **Changed:**
  - `src/heart/heart_rate.gd`: `signal failed(reason)` before `run_ended`; `ends_run_on_failure` (false online, so a failure does not end the run); `get_failure_reason`, `get_countdown_reason`.
  - `src/ai/drop_pickup.gd`: net fields (id, decided on the host, client copy, expiry held); `spawn_copy`; static `add_kind_to`, `play_pickup_sound_on`, `show_max_ammo_banner_on` so a machine can apply a take without a pickup node; solo runs the same code with the net fields off.
  - `src/ai/enemy_base.gd`: `_spawn_drops` online allows ammo when any player carries a non-pistol gun and hands each drop to PickupSync.
  - `src/run/player_roster.gd`: creates PlayerStateSync and PickupSync online.
  - `src/net/zone_sync.gd` (story 050's): the host refuses a teammate's Shift only when the run has ended, not when the host's own heart has.
- **Not changed, though the story listed them:** `src/dosing/*`, `src/player/shift_ability.gd`, `dive_state.gd`, `drop_roller.gd`, `src/upgrades/*`. They already run on their own player's machine; the state stream reads them.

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

**Status**: [x] Created: `production/qa/evidence/story-051-own-heart-kit-and-pickups-evidence.md` and `production/qa/evidence/story-051-own-heart-kit-and-pickups/`

---

## Dependencies

- Depends on: `story-047-players-in-the-world.md`, `story-049-shooting-online.md` (same folder)

## Decisions this story needs (confirmed by Abdul 2026-12-13: "keep all")

- D4 (a failing heart puts a player down), D5 (pickups and Max Ammo)

## Completion Notes
**Completed**: 2026-12-14
**Criteria**: 7/7 passing
**Deviations**: none against the criteria. Advisory:
- **Until story 053, a failed player stays frozen online:** heart stopped, input locked. If every player fails, the run never ends. Enemies still target a frozen player, and effects that listen to `run_ended` keep their last state on that machine. Story 053 hooks `player_heart_failed` and `failed`.
- **The implementation note's `Area3D` on the host became a distance test** with solo's pickup cylinder, against the host's player and every teammate's drawn body. A teammate has no physics body on the host for an Area3D to see.
- **The solo probes the criterion names (p002, p003, p006, p007, p008, p034) were lost with earlier sessions.** `p051r` stands in for them, with 69 checks written from their logs, and matches a baseline taken on the code before 051 line for line.
- **Story 047's `r` drop timing** failed 2 checks in the final suite (8.00 and 8.02 s against 8.0 s). It sits at 7.4-8.0 s on every run since story 049, and 049 left drop detection open (skipped: scope_changes). Story 051 does not touch the Session or the transport.
- **One p037 line and the p042 frame-time line differ from their baselines.** Both are passing checks: one physics frame later at the same pitch, and avg 2.28 → 2.38 ms.
- **Reloads and Overdose** run on each player's own machine with the solo code. Over ENet only the gun in hand, the ammo and the Overdose flag are checked.
- **Files the story listed but did not need:** `src/dosing/*`, `shift_ability.gd`, `dive_state.gd`, `drop_roller.gd`, `src/upgrades/*`. The work went into new `player_state_sync*` and `pickup_sync*` files, plus `heart_rate.gd`, `drop_pickup.gd`, `enemy_base.gd`, `player_roster.gd` and story 050's `zone_sync.gd`. The Files section says what each does.
**Test Evidence**: Integration; tests waived at qa.level minimal. Run: OBSERVED. Files: `production/qa/evidence/story-051-own-heart-kit-and-pickups/` (two screenshots, one from each player in one session; the p051 ENet probe; the p051r solo stand-in and its baseline; the final suite) and `production/qa/evidence/story-051-own-heart-kit-and-pickups-evidence.md`.
**Reviewed by**: self, no independent review (solo mode; QL-TEST-COVERAGE and LP-CODE-REVIEW skipped). Engine check by godot-gdscript-specialist; its 2 bugs and the cheap risks fixed.

## Calls beyond the design
- **State rate:** each player's state goes out 10 times a second, and reliably at once on a zone or danger change, at 290 B/s per player (`assets/data/net/player_state_sync.tres`). · kept 2026-12-14
- **A failure online:** the heart stops, input locks and the mouse is released. `run_ended` is not emitted online, and the run end screen does not show (`src/heart/heart_rate.gd`, `src/net/player_state_sync.gd`). · kept 2026-12-14
- **A failure in STATE counts:** the host records a failure that arrives only in STATE. After `clear_failure`, it ignores a stale one until a clean STATE arrives (`src/net/player_state_sync.gd`). · kept 2026-12-14
- **Zone requests after the host's own failure:** the host refuses a teammate's Shift only when the run has ended (`src/net/zone_sync.gd`, story 050's file). · kept 2026-12-14
- **Pickup decision:** a distance test with solo's cylinder on the host, and the nearest player inside takes the pickup (`src/net/pickup_sync.gd`). · kept 2026-12-14
- **Held offers:** a pickup is held for the teammate offered it until they answer, or for 2 s. A late TAKEN counts as the take, and a repeated GIVE adds nothing (`assets/data/net/pickup_sync.tres`). · kept 2026-12-14
- **Ammo drops online:** allowed while any player carries a non-pistol gun (`src/ai/enemy_base.gd`). · kept 2026-12-14
- **A teammate's take** plays its sound in 3D at the pickup on the other machines (`pickup_sync.tres`, `teammate_take_sound_positional`). · kept 2026-12-14
- **Max Ammo and a full taker:** a taker whose guns are all full answers FULL, so the case stays on the ground even if a teammate is empty. That is solo's rule, per taker (`src/net/pickup_sync.gd`). · kept 2026-12-14
- **Max Ammo and a failed player:** a player whose heart has failed gets no fill, though the banner and sting still play (`src/net/pickup_sync.gd`). · kept 2026-12-14
