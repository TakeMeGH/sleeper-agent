# Story 045: Main menu and the network session: solo, host and join, over ENet first

> **Epic**: Multiplayer
> **Status**: Complete
> **Layer**: N/A (minimal)
> **Type**: Integration
> **Estimate**: L
> **Manifest Version**: N/A (minimal — no control manifest)
> **Last Updated**: 2026-12-13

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

- [x] **A main menu** is the main scene: Solo, Host, Join and Quit. Its layout is a `.tscn` Abdul can edit in the editor; the script only wires it.
  - **Solo** starts today's run.
  - **Host** opens a session and waits for players.
  - **Join** connects to one. For now that is an address field (ENet); Steam invites are story 046.
- [x] **One session node** owns the connection and the player list: each player's id, name and colour slot (1-4).
  - The rest of the game asks it who is playing and whether this machine is the host. Nothing else creates or reads a network peer.
  - The transport can be swapped: ENet now, Steam in story 046, with no change to game code.
- [x] **Starting a run together.** The host starts the run. Every player loads the same level, and the first wave's countdown starts only once all have loaded; a player still loading shows as "loading" to the others.
- [x] **Solo is a session with no peers** and runs the same game code. Solo plays exactly as today: the pause during the upgrade cards and the run end, the hitstop, the tutorial. The latest regression probes still pass.
- [x] **Joins and leaves** (D2, D3):
  - joining is refused once a run has started, or when 4 players are in, with a message;
  - a player who leaves mid-run, or whose connection drops, is removed and the run goes on;
  - if the host leaves or the connection to the host is lost, each other player sees a message and returns to the menu.
- [x] **Two copies on one PC** can host and join over ENet on localhost. Every later story is tested this way, in the cloud (headless and with xvfb) and on Abdul's PC.
- [x] Every value is in data: the port, the player cap, the connect and drop timeouts.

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

- New: `src/ui/main_menu/main_menu.tscn`, `main_menu.gd` (+ `.uid`): the main scene: Solo, Host a game, address and port, Join, Quit; the lobby page (four player rows, Start for the host only, Leave) and the message line
- New: `src/ui/main_menu/lobby_player_row.tscn`, `.gd` (+ `.uid`): one row of the player list (colour, slot, name, status), used by the lobby and the waiting panel
- New: `src/ui/main_menu/waiting_overlay.tscn`, `.gd` (+ `.uid`): "WAITING FOR PLAYERS" over the run while a player is still loading
- New: `src/ui/main_menu/menu_capture.gd` (+ `.uid`), `src/run/game_menu_lobby.tscn`, `src/run/game_menu_waiting.tscn`: capture scenes for the evidence (not used by the game)
- New: `src/net/session.gd` (+ `.uid`): the `Session` autoload (class `SessionService`): the connection, the player list, host, join, start, loaded, leave
- New: `src/net/session_data.gd` (+ `.uid`), `assets/data/net/session.tres`: port, player cap, timeouts, scenes, slot colours and every message
- New: `src/net/session_player.gd`, `src/net/session_transport.gd` (+ `.uid`): the player record; the transport (ENet now, Steam in story 046)
- New: `assets/data/ui/menu_theme.tres`: the menu's theme (the run-end screen's font and palette)
- `project.godot`: main scene is the menu; `Session` autoload after `SteamService`
- `src/run/level_rotation.gd`: online, holds wave 1 until every player has loaded and shows the waiting panel; reports "loaded"; keeps the solo tutorial on now that the menu is the main scene
- `.godot/global_script_class_cache.cfg`: rewritten by the import (the repo tracks it)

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

**Status**: [x] Created: `production/qa/evidence/story-045-menu-and-network-session/` (screenshots 01 menu, 02 host lobby with a second player, 03 host waiting for a loading player, with capture logs; `probe.txt`: two to six copies over ENet, 298 PASS / 0 FAIL over 2 rounds; solo regression probes 037, 039, 040, 043 and the 023 tutorial opening; parse and import logs; `stamp.txt`) and `production/qa/evidence/story-045-menu-and-network-session-evidence.md`

---

## Dependencies

- Depends on: nothing in this epic (ENet needs no Steam).
- Blocks: stories 046-055.

## Decisions this story needs (confirmed by Abdul 2026-12-13: "keep all")

- D1 (one player hosts), D2 (join only in the lobby), D3 (the host leaving ends the run)

---

## Completion Notes
**Completed**: 2026-12-13 (closed by `/build-all-stories 44-55`)
**Criteria**: 7/7 passing
**What it is**: the menu is the main scene (Solo, Host a game, address and port, Join, Quit) with a lobby page. The `Session` autoload owns the one connection and the player list (id, name, colour slot 1-4, loaded). Solo is a session with no peer, and `is_authority()` is true there. The host's Start loads the game everywhere. Online, wave 1 waits behind a "WAITING FOR PLAYERS" panel until every player has loaded. Joins are refused after Start or at 4 players. A client leaving or dropping is removed and the run goes on. The host leaving, or the connection to it being lost, sends everyone else to the menu with a message. ENet is the transport today; story 046 swaps in Steam's through `Session.transport`.
**Deviations**: none against the criteria. Files beyond the story's list: `session_player.gd`, `session_transport.gd`, `lobby_player_row`, `waiting_overlay`, `menu_theme.tres` and two capture scenes (`src/run/game_menu_lobby.tscn`, `game_menu_waiting.tscn`); each serves a criterion. `level_rotation.gd` keeps the solo tutorial on now that the menu is the main scene (a one-line change in `tutorial_host.gd` would be cleaner; listed for later).
**Own calls** (kept, decision log 2026-12-13):
- Session values: port 24565; 8 ENet slots, so a refused player is told why; connect timeout 8 s, drop timeout 5 s, leave wait 1 s, refuse grace 0.5 s; protocol version 1.
- Who gets in: refusals are checked in the order version, started, full. Start works with the host alone.
- Names and colours: "Player N" by slot, or the Steam name. Slots are orange, sky blue, green and pink.
- The menu: one port field for Host and Join; Leave doubles as cancel; the title reads "LAST DOSE".
- Endings: the session itself returns everyone to the menu with the message. A crash reads "The connection to the host was lost.", a goodbye "The host left the game."
**Test Evidence**: Integration; tests waived at qa.level minimal. Run: OBSERVED, `production/qa/evidence/story-045-menu-and-network-session/`:
- screenshots 01-03, each SEEN;
- probe 298/0 over 2 rounds: solo, failures, lobby, loading, four players with a 5th refused and a late join refused, and SIGKILL crashes (noticed in 2.5-3.5 s);
- regressions 037 32/32, 039 65 pass + 2 not run (as before), 040 24/24, 043 68/68;
- the 023 tutorial opening matches its saved run. The 023 probe then stalls on story 038's upgrade cards, which is probe drift.
**Fix rounds**: 1 (from the engine check): the session ends deferred inside network callbacks, and a missing `Session` counts as solo. Retested in full.
**Reviewed by**: self, no independent review (solo mode). Engine check by godot-gdscript-specialist: nothing blocking. Several ENet and offline-peer calls are NOT SOURCEABLE in `docs/engine-reference/godot/`; the probes run each one on 4.7.2.
**Known limits**: no loading timeout (a connected player who never loads holds wave 1); not yet seen on Abdul's PC; a stray `probe.txt.done` marker in the evidence folder, left because deleting files is always-ask.
**Sign-off**: none needed (Integration).
