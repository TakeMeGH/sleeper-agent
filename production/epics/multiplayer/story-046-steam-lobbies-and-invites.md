# Story 046: Steam lobbies and invites

> **Epic**: Multiplayer
> **Status**: Blocked
> **Layer**: N/A (minimal)
> **Type**: UI
> **Estimate**: M
> **Manifest Version**: N/A (minimal — no control manifest)
> **Last Updated**: 2026-12-13

BLOCKED: waiting on story 044's Steam check (`docs/engine-reference/godot/plugins/godotsteam.md`). Decisions D1 and D2 were confirmed by Abdul on 2026-12-13.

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

- New: `src/net/steam_transport.gd`, `src/ui/lobby/lobby_screen.tscn`, `lobby_screen.gd`, `lobby_member.tscn` (+ `.uid`)
- `src/net/session.gd` (the Steam transport), `src/ui/main_menu/main_menu.tscn` (Invite, Steam/LAN choice)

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

**Status**: [ ] Not yet created

---

## Dependencies

- Depends on: `story-044-steam-on-godot-4-7.md`, `story-045-menu-and-network-session.md` (same folder)

## Decisions this story needs (confirmed by Abdul 2026-12-13: "keep all")

- D1 (one player hosts), D2 (join only in the lobby)
