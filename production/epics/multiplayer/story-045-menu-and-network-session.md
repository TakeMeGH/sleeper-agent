# Story 045: Main menu and the network session: solo, host and join, over ENet first

> **Epic**: Multiplayer
> **Status**: Blocked
> **Layer**: N/A (minimal)
> **Type**: Integration
> **Estimate**: L
> **Manifest Version**: N/A (minimal — no control manifest)
> **Last Updated**: 2026-12-13

BLOCKED: waiting on decisions D1, D2 and D3 in `production/epics/multiplayer/EPIC.md`.

## Context

**GDD**: `design/game-brief.md`
**Requirement**: Brief MVP feature 43 "Online co-op"; multiplayer epic item 2.

**Why**: Today `run/main_scene` is `res://src/run/game.tscn`, so the game starts straight into a run with no menu. Players need a way to host and join, and every later story needs a session to build on.

**ADR Governing Implementation**: N/A (minimal — no ADRs)
**ADR Decision Summary**: N/A (minimal — no ADRs)
**ADR Version**: N/A (minimal — no ADRs)

**Engine**: Godot 4.7 | **Risk**: HIGH (4.7 timeline row in `docs/engine-reference/godot/VERSION.md`)
**Engine Notes**: `docs/engine-reference/godot/modules/networking.md` covers `ENetMultiplayerPeer`, `SceneMultiplayer`, `@rpc` and `peer_connected`/`peer_disconnected`, with no networking changes listed for 4.5-4.7. Steam's transport is story 046's (see story 044).

**Control Manifest Rules (this layer)**: N/A (minimal — no control manifest)

---

## Acceptance Criteria

- [ ] **A main menu** is the main scene: Solo, Host, Join and Quit. Its layout is a `.tscn` Abdul can edit in the editor; the script only wires it.
  - **Solo** starts today's run.
  - **Host** opens a session and waits for players.
  - **Join** connects to one. For now that is an address field (ENet); Steam invites are story 046.
- [ ] **One session node** owns the connection and the player list: each player's id, name and colour slot (1-4).
  - The rest of the game asks it who is playing and whether this machine is the host. Nothing else creates or reads a network peer.
  - The transport can be swapped: ENet now, Steam in story 046, with no change to game code.
- [ ] **Starting a run together.** The host starts the run. Every player loads the same level, and the first wave's countdown starts only once all have loaded; a player still loading shows as "loading" to the others.
- [ ] **Solo is a session with no peers** and runs the same game code. Solo plays exactly as today: the pause during the upgrade cards and the run end, the hitstop, the tutorial. The latest regression probes still pass.
- [ ] **Joins and leaves** (D2, D3):
  - joining is refused once a run has started, or when 4 players are in, with a message;
  - a player who leaves mid-run, or whose connection drops, is removed and the run goes on;
  - if the host leaves or the connection to the host is lost, each other player sees a message and returns to the menu.
- [ ] **Two copies on one PC** can host and join over ENet on localhost. Every later story is tested this way, in the cloud (headless and with xvfb) and on Abdul's PC.
- [ ] Every value is in data: the port, the player cap, the connect and drop timeouts.

---

## Implementation Notes

- **The session** is an autoload (`src/net/session.gd`). It keeps a `MultiplayerPeer`: ENet now and Steam later. Solo uses no network peer, and game code asks the session whether this machine decides (`is_authority()`), which is true in solo. So solo runs as a host with no peers. How Godot's default offline peer answers `multiplayer.is_server()` is not in `networking.md`: check the 4.7 class reference before relying on it, or keep the answer inside the session node.
- **Changing the main scene** changes how every capture scene and probe starts the game. Captures that load `game.tscn` directly must keep working, so the game scene must still run on its own, as solo.
- **The menu** follows `.claude/skills/ui-scene-first/SKILL.md`.

---

## Out of Scope

- Steam lobbies and invites (story 046).
- Anything inside the run: players, enemies, shooting (stories 047-053).
- Joining a run already under way (D2, later).

---

## Files

- New: `src/ui/main_menu/main_menu.tscn`, `main_menu.gd`; `src/net/session.gd`, `session_data.gd` (+ `.uid`); `assets/data/net/session.tres`
- `project.godot` (main scene, autoload)
- `src/run/game.tscn` or its run driver (waiting for every player before wave 1)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

---

## Test Evidence

**Story Type**: Integration
**Required evidence**: tests waived at `qa.level` minimal (advisory). Required, in `production/qa/evidence/story-045-menu-and-network-session/`:
- a retained screenshot of the menu;
- the host's screen with a second player joined;
- a probe log of two copies over ENet: join, start, both loaded, a client leaving, the host leaving, a refused join;
- the solo regression probes.

**Status**: [ ] Not yet created

---

## Dependencies

- Depends on: nothing in this epic (ENet needs no Steam).
- Blocks: stories 046-055.

## Decisions this story needs

- D1 (one player hosts), D2 (join only in the lobby), D3 (the host leaving ends the run)
