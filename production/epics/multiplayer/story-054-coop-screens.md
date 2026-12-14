# Story 054: Co-op screens: teammate panel, no pause online, messages

> **Epic**: Multiplayer
> **Status**: Complete
> **Layer**: N/A (minimal)
> **Type**: UI
> **Estimate**: M
> **Manifest Version**: N/A (minimal — no control manifest)
> **Last Updated**: 2026-12-15

## Context

**GDD**: `design/game-brief.md`
**Requirement**: Brief MVP feature 43 "Online co-op"; multiplayer epic item 11.

**Why**: In co-op the HUD must show the team, and the screens that assume one player must behave online:
- Esc frees the mouse today;
- the tutorial (`TutorialHost`, an autoload) teaches one player.

**ADR Governing Implementation**: N/A (minimal — no ADRs)
**ADR Decision Summary**: N/A (minimal — no ADRs)
**ADR Version**: N/A (minimal — no ADRs)

**Engine**: Godot 4.7 | **Risk**: HIGH (4.7 timeline row in `docs/engine-reference/godot/VERSION.md`)
**Engine Notes**: none (UI only; `.claude/skills/ui-scene-first/SKILL.md` applies).

**Control Manifest Rules (this layer)**: N/A (minimal — no control manifest)

---

## Acceptance Criteria

- [x] **A teammate panel** in the status bar's style shows, for each teammate:
  - their name and colour;
  - their heart rate, coloured by zone, with a pulse when in danger;
  - "DOWN" with the bleed-out time, or "OUT until next wave".

  It fits 3 teammates without covering the 3D view or the bar's own boxes, and its layout is a `.tscn` with an item scene per teammate.
- [x] **Esc online** opens a small menu (Resume, Leave run) over a running game. The player's own input stops while it is open, and nothing pauses. In solo, Esc does what it does today.
- [x] **The tutorial is off online** (D11). Solo keeps it.
- [x] **Short messages** for:
  - "<name> joined" and "<name> left";
  - "<name> is down" and "<name> revived <name>";
  - "Connection to the host lost".

  They stack, fade and never cover the crosshair.
- [x] **Teammates' names** over their heads (story 047) use the same font and colours as the panel.
- [x] **Solo shows none of this**, and the HUD screenshots of stories 005 and 024 still match.
  - Checked against the solo HUD as it was just before 054. The original 005/024 shots had already drifted because of later stories (a POINTS box, slot cells, lighting). See the evidence doc.

---

## Implementation Notes

- The panel reads the per-player state that story 051 sends. It never asks the network itself.

---

## Out of Scope

- Text or voice chat, pings and markers.
- A settings menu.

---

## Files

- **New, teammate panel (part 1):** `src/ui/hud/teammate_panel.tscn`, `teammate_panel.gd`, `teammate_item.tscn`, `teammate_item.gd`, `teammate_panel_data.gd`; `assets/data/ui/teammate_panel.tres`
- **New, messages (part 2):** `src/ui/messages/net_messages.tscn`, `net_messages.gd`, `net_message_item.tscn`, `net_message_item.gd`, `net_messages_data.gd`; `assets/data/ui/net_messages.tres`
- **New, Esc menu online (part 3):** `src/ui/coop_menu/coop_menu.tscn`, `coop_menu.gd`, `coop_menu_data.gd`; `assets/data/ui/coop_menu.tres`
- `.uid` files for every new script
- **HUD (part 1):**
  - `src/ui/hud/hud.tscn`: Bar/Rows holds the hidden TeamPanel, then the Boxes; every unique_id is kept.
  - `hud.gd`: `get_bar_height_ratio()`.
  - `hud_data.gd` and `assets/data/ui/hud.tres`: `team_bar_height_ratio` 0.26.
  - `assets/data/ui/hud_theme.tres`: TeamName, TeamCaption, TeamState and NetMessage.
- **The bar-ratio readers (part 1):** `src/ui/hud/points_pop.gd`, `src/ui/screen_effects/screen_blood.gd`, `heart_rate_screen.gd`, `ability_look.gd`, `src/economy/slot_tease_vignette.gd`.
- **Messages wiring (part 2):**
  - `src/net/life_sync.gd`, `life_sync_data.gd` and `assets/data/net/life_sync.tres`: the down and revived lines.
  - `src/ui/coop/coop_overlay.gd`, `coop_overlay.tscn`, `coop_overlay_data.gd` and `assets/data/ui/coop_overlay.tres`: the old message is removed, and OwnState sits above the bar.
  - `src/ui/main_menu/main_menu.tscn`: a NetMessages with `line_width` 288.
  - `assets/data/net/session.tres`: the connection-lost text.
  - `src/run/player_roster.gd`: creates NetMessages and CoopMenu online.
- **Player (part 4):**
  - `src/player/player_controller.gd`: menu hold and `is_input_blocked()`.
  - `interactor.gd` and `revive.gd`: read `is_input_blocked()`.
  - `player_body_data.gd` and `assets/data/net/player_body.tres`: `name_theme`.
  - `player_name_tag.gd`: the font from the theme.
  - `src/tutorial/tutorial_host.gd`: off online (D11).
- **Probes** (`.scratch/probes/`, gitignored): `p054.gd`, `p054_run.sh`, `p054_shot.gd`, `p054_shot.sh`, `p054_solo.gd`, `p054_solo.sh`, `p054_loadtrace.gd`, `p054_trace.gd`, plus edits to `p053.gd` (revived line from NetMessages; travel hold in engine time).

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

---

## Test Evidence

**Story Type**: UI
**Required evidence**: tests waived at `qa.level` minimal (advisory). Retained screenshots of each screen touched, in `production/qa/evidence/story-054-coop-screens/`:
- the teammate panel with three teammates (one down, one out);
- the Esc menu online;
- a stack of messages;
- the solo HUD unchanged.

**Status**: [x] Created: `production/qa/evidence/story-054-coop-screens-evidence.md` and `production/qa/evidence/story-054-coop-screens/`

---

## Dependencies

- Depends on: `story-051-own-heart-kit-and-pickups.md`, `story-053-down-revive-run-end-and-travel.md` (same folder)

## Decisions this story needs (confirmed by Abdul 2026-12-13: "keep all")

- D11 (the tutorial off online)

## Completion Notes
**Completed**: 2026-12-15
**Criteria**: 6/6 passing. Criterion 6 is checked against the solo HUD as it was just before 054, and all four shots are byte-identical. The original 005/024 screenshots had already drifted from the game because of later stories.
**Deviations**: none against the criteria. Advisory:
- **The 3D view is 43.2 px shorter online** at 720p (bar 0.26 instead of 0.20), so the teammate row fits above the boxes. Solo is unchanged. This is a look call for Abdul.
- **Opening Esc cancels a revive hold**, including a full hold waiting for the host.
- **Engine-check risk 1** (the host's mouse after cards open with the menu open) could not be reproduced. The host's mouse is captured after the cards close.
- **A returning teammate's row** shows their rate from before the down for 2 frames.
- **Two name tags overlap** when bodies stand in a line. This predates 054.
- **The plaza navmesh bake** on the main thread at each load (55-90 ms here, under the travel fade) predates 054. It is a performance note for the level owner.
- **Probe changes:**
  - p054's esc check compares run time with the engine's physics ticks, not wall time. A 7.6 fps xvfb host drops time.
  - Story 053's p053 reads the revived line from NetMessages, and measures the travel hold in engine time. The load frame before `level_loaded`, 76-126 ms on this VM, was counted by the 5 s timer's first tick. A 9-run trace found no 054 node in the travel window.

**Test Evidence**: UI. Screenshots of every screen touched are in `production/qa/evidence/story-054-coop-screens/`:
- teammate-panel-3, esc-menu-online, message-stack, solo-hud, lobby-joined, name-tag-font.
- The probe `p054`: 6 scenarios, each run 4-5 times, all passing on the final code.
- The solo HUD baseline, and the comparison after the change.
- The engine check, and suite054 (everything passes).

**Code Review**: Skipped (review_mode solo). Engine check by godot-gdscript-specialist (report only): no must-fix. See `engine-check.md`.

**Calls beyond the design** (all kept; logged in `production/session-logs/decision-log.md`):
1. Messages are their own stack (NetMessages), and the 053 CoopOverlay message is removed (decision A).
2. The main menu has its own NetMessages for joined and left in the lobby (decision B).
3. "Connection to the host lost" is the menu's message (`session.tres` `text_connection_lost`), not a stack line. The session ends and the scene changes in the same frame (decision C).
4. Online, the bar is 0.26 of the screen height with a 38 px teammate row. The 3D view is 43.2 px shorter (decision D).
5. The bar-ratio readers (points pop, screen blood, heart-rate screen, ability look, slot tease vignette) call `Hud.get_bar_height_ratio()`.
6. The Esc menu holds input through `PlayerController.set_menu_hold` and `is_input_blocked()`. It never writes `input_locked`.
7. Opening the menu cancels a revive hold.
8. The menu can open while down or out. While OUT, the mouse stays visible after it closes (input is locked by the run).
9. The menu closes itself on a card round, a run end and a session end.
10. Messages hold 2.5 s and fade 0.5 s in real time. At most 4 show at once, and the oldest goes first.
11. In the main menu the lobby lines are cut at 288 px (`NetMessages.line_width`), so a long Steam name cannot cross the lobby panel.
12. A returning teammate's row shows their old rate for 2 frames, and this is left as is.
13. Name tags take only the font from `hud_theme.tres` (`player_body.tres` `name_theme`). The colour stays the slot colour.
14. The tutorial does not begin online, and solo starts it exactly as before.
15. Story 053's probe now measures the travel hold in engine time. The check is unchanged in what it proves.
