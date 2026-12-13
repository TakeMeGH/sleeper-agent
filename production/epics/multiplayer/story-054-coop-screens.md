# Story 054: Co-op screens: teammate panel, no pause online, messages

> **Epic**: Multiplayer
> **Status**: Blocked
> **Layer**: N/A (minimal)
> **Type**: UI
> **Estimate**: M
> **Manifest Version**: N/A (minimal — no control manifest)
> **Last Updated**: 2026-12-13

BLOCKED: waiting on decision D11 in `production/epics/multiplayer/EPIC.md`.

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

- [ ] **A teammate panel** in the status bar's style shows, for each teammate:
  - their name and colour;
  - their heart rate, coloured by zone, with a pulse when in danger;
  - "DOWN" with the bleed-out time, or "OUT until next wave".

  It fits 3 teammates without covering the 3D view or the bar's own boxes, and its layout is a `.tscn` with an item scene per teammate.
- [ ] **Esc online** opens a small menu (Resume, Leave run) over a running game. The player's own input stops while it is open, and nothing pauses. In solo, Esc does what it does today.
- [ ] **The tutorial is off online** (D11). Solo keeps it.
- [ ] **Short messages** for:
  - "<name> joined" and "<name> left";
  - "<name> is down" and "<name> revived <name>";
  - "Connection to the host lost".

  They stack, fade and never cover the crosshair.
- [ ] **Teammates' names** over their heads (story 047) use the same font and colours as the panel.
- [ ] **Solo shows none of this**, and the HUD screenshots of stories 005 and 024 still match.

---

## Implementation Notes

- The panel reads the per-player state that story 051 sends. It never asks the network itself.

---

## Out of Scope

- Text or voice chat, pings and markers.
- A settings menu.

---

## Files

- New: `src/ui/hud/teammate_panel.tscn`, `teammate_panel.gd`, `teammate_item.tscn`; `src/ui/coop_menu/coop_menu.tscn`, `coop_menu.gd`; `src/ui/messages/net_messages.tscn`, `net_messages.gd` (+ `.uid`)
- `src/ui/hud/*` (the panel in the bar), `src/tutorial/tutorial_host.gd` (off online), `src/player/player_controller.gd` (Esc online)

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

**Status**: [ ] Not yet created

---

## Dependencies

- Depends on: `story-051-own-heart-kit-and-pickups.md`, `story-053-down-revive-run-end-and-travel.md` (same folder)

## Decisions this story needs

- D11 (the tutorial off online)
