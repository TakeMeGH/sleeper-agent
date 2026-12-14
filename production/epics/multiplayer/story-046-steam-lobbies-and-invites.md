# Story 046: Steam lobbies and invites

> **Epic**: Multiplayer
> **Status**: In Progress
> **Layer**: N/A (minimal)
> **Type**: UI
> **Estimate**: M
> **Manifest Version**: N/A (minimal — no control manifest)
> **Last Updated**: 2026-12-13

Built on story 044's reference, `docs/engine-reference/godot/plugins/godotsteam.md` (written 2026-12-13). Story 044 itself is still open: its Windows check waits on Abdul's PC. Decisions D1 and D2 were confirmed by Abdul on 2026-12-13.

## Context

**GDD**: `design/game-brief.md`
**Requirement**: Brief MVP feature 43 "Online co-op" ("through Steam (lobbies and invites)"); multiplayer epic item 3.

**Why**: Abdul chose Steam (2026-12-13). Friends find each other through Steam: an invite, or "Join game" in the friends list. There are no IP addresses and no port forwarding.

**ADR Governing Implementation**: N/A (minimal — no ADRs)
**ADR Decision Summary**: N/A (minimal — no ADRs)
**ADR Version**: N/A (minimal — no ADRs)

**Engine**: Godot 4.7 | **Risk**: HIGH (4.7 timeline row in `docs/engine-reference/godot/VERSION.md`)
**Engine Notes**: Every Steam call comes from `docs/engine-reference/godot/plugins/godotsteam.md` (story 044). Until that file exists, the Steam API is **NOT SOURCEABLE** and this story cannot start.

**Control Manifest Rules (this layer)**: N/A (minimal — no control manifest)

---

## Acceptance Criteria

- [ ] **Hosting makes a lobby.** With Steam available, Host makes a friends-only Steam lobby for up to 4, and the session (story 045) uses Steam's transport for it.
- [ ] **Invites.** "Invite friends" opens Steam's invite dialog.
  - A friend who accepts lands in the lobby, even when the game was not running and Steam launches it.
  - "Join game" in the Steam friends list does the same.
- [ ] **The lobby screen** shows each member's Steam name and avatar, their colour slot and whether they are ready.
  - It updates when someone joins, leaves or readies up.
  - The host's Start is enabled once every member is ready, and pressing it starts the run as story 045 does.
  - The layout is a `.tscn` Abdul can edit.
- [ ] **Clear failures:** a full lobby, a lobby that is gone, a run already under way (D2), Steam not running, and a lost connection each show a plain message and return to the menu. None leaves a half-joined game.
- [ ] **Steam is optional.** Without Steam, Host and Join fall back to story 045's ENet path (labelled "LAN / direct", for development), and Solo is unchanged.

---

## Implementation Notes

- The Steam transport is a second implementation behind the session's transport interface (story 045). Lobby callbacks come through `SteamService` (story 044).
- A launch from an invite passes the lobby to the game on its command line. Read how GodotSteam exposes that from the story 044 reference document, never from memory.

---

## Out of Scope

- Public lobbies, matchmaking and a server browser.
- Voice and text chat (Steam's overlay has both).
- Rich presence beyond what "Join game" needs.

---

## Files

- New: `src/net/steam_transport.gd` (+ `.uid`): the Steam transport (a friends-only lobby, `SteamMultiplayerPeer.host_with_lobby` / `connect_to_lobby`, invites, avatars, the lobby's "run started" key). Steam's object is injected, so a probe can drive it.
- New: `src/ui/lobby/lobby_screen.tscn`, `lobby_screen.gd`, `lobby_member.tscn`, `lobby_member.gd` (+ `.uid`): one lobby screen for Steam and LAN (members with slot, avatar, name, tags, ready; Ready toggle; Invite friends; Start for the host once all are ready; Leave)
- `src/net/session.gd`: Steam host and join, the async open with timeout and cancel, `join_requested`, `+connect_lobby` at launch, ready, avatars, names from Steam for the connection's Steam ID, the transport back to LAN after a Steam session
- `src/net/session_transport.gd`: the transport interface grows (async open, close, label, invites, avatars, platform ids and names); ENet unchanged
- `src/net/session_player.gd`: `is_ready`, `steam_id`
- `src/net/session_data.gd`, `assets/data/net/session.tres`: `protocol_version` 2, open timeout 15 s, the host starts ready, the `+connect_lobby` switch, 21 new texts
- `src/ui/main_menu/main_menu.tscn`, `main_menu.gd`: "Host on Steam (invite friends)" when Steam runs, the "Steam is not running" line, the "LAN / direct (development)" block, the lobby screen in place of story 045's lobby page; `menu_capture.gd` follows it
- `assets/data/ui/menu_theme.tres`: `LobbyReady` and `LobbyReadyButton` (the green ready look)
- `docs/engine-reference/godot/plugins/godotsteam.md`: "Story 046 additions (sourced 2026-12-13)"
- `.godot/global_script_class_cache.cfg`: rewritten by the import

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

---

## Test Evidence

**Story Type**: UI
**Required evidence**: tests waived at `qa.level` minimal (advisory). Retained screenshots of each screen touched, in `production/qa/evidence/story-046-steam-lobbies-and-invites/`:
- the lobby with two Steam members;
- the invite dialog over the game;
- a failure message.

These need two Steam accounts on two PCs (Abdul's, and a second PC or a friend's). The cloud can only check the no-Steam fallback.

**Status**: [~] Partly created: the cloud part is in `production/qa/evidence/story-046-steam-lobbies-and-invites/` (01 menu without Steam, 02 LAN lobby with ready states, 03 invite-without-Steam failure; probe p046 112/0 against a fake Steam; story 045's probe 149/0; solo regressions; `stamp.txt`) and `production/qa/evidence/story-046-steam-lobbies-and-invites-evidence.md`. The three Steam screenshots (two Steam members in the lobby, the invite dialog over the game, a Steam failure) wait on Abdul's two accounts.

---

## Dependencies

- Depends on: `story-044-steam-on-godot-4-7.md`, `story-045-menu-and-network-session.md` (same folder)

## Decisions this story needs (confirmed by Abdul 2026-12-13: "keep all")

- D1 (one player hosts), D2 (join only in the lobby)
