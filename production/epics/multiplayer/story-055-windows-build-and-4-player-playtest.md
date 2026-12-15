# Story 055: Windows build with Steam and a 4-player playtest

> **Epic**: Multiplayer
> **Status**: In Progress
> **Layer**: N/A (minimal)
> **Type**: Integration
> **Estimate**: M
> **Manifest Version**: N/A (minimal — no control manifest)
> **Last Updated**: 2026-12-15

IN PROGRESS (2026-12-15): stories 045-054 are built. The Windows export preset and exports work (evidence doc). Abdul reported a fine 4-player Steam game with 3 friends; the measured parts (checklist, fps, network use, drift, lag) are not recorded yet. Every decision was confirmed by Abdul on 2026-12-13.

## Context

**GDD**: `design/game-brief.md`
**Requirement**: Brief MVP feature 43 "Online co-op"; multiplayer epic item 12; Build order 10 ("Playtest with 2, 3 and 4 players here").

**Why**: Co-op is only proven when real people on separate PCs play through Steam. The project has no export preset yet (`export_presets.cfg` is absent).

**ADR Governing Implementation**: N/A (minimal — no ADRs)
**ADR Decision Summary**: N/A (minimal — no ADRs)
**ADR Version**: N/A (minimal — no ADRs)

**Engine**: Godot 4.7 | **Risk**: HIGH (4.7 timeline row in `docs/engine-reference/godot/VERSION.md`)
**Engine Notes**: What the export must carry for GodotSteam (its libraries, and the App ID file for development builds only) comes from `docs/engine-reference/godot/plugins/godotsteam.md` (story 044). Until that file says, it is **NOT SOURCEABLE**.

**Control Manifest Rules (this layer)**: N/A (minimal — no control manifest)

---

## Acceptance Criteria

- [ ] **A Windows desktop build.**
  - An export preset (Windows x86_64) makes a build that carries GodotSteam's Windows library.
  - Started through Steam on Abdul's PC, it reaches the menu with Steam working.
  - Started without Steam, it plays solo.
- [ ] **Playtests through Steam** with 2, 3 and 4 players on separate PCs, from invites. Each covers:
  - a full level and a level change;
  - a down and a revive;
  - a bleed-out and a return;
  - a run end and a restart;
  - a client leaving, and the host leaving.

  The notes go in `production/qa/playtest-<date>-coop.md`, and each bug found becomes a story.
- [ ] **Frame rate:** the host holds 60 fps with 4 players in a late plaza wave, and each client holds 60 fps.
- [ ] **Network use is measured and written down:**
  - each client's download and the host's upload;
  - the round trip between players.

  Starting target, to revisit after the first measurement: under 100 KB/s down per client on average.
- [ ] **No drift:** in a 20-minute 4-player run, enemy and prop positions on clients stay within a set distance of the host's at sampled moments, and no one is disconnected.
- [ ] **Shooting feel at real lag:** the playtest notes say whether hits feel immediate. If they do not, a lag-compensation story is written.

---

## Implementation Notes

- The release build and the Steam store depot need Abdul's own App ID (outside the code). This story ships a development build to testers only.

---

## Out of Scope

- The Steam store page, achievements, the release itself (`/release-checklist`).
- Linux and macOS builds (desktop is Windows first; add them when a player asks).

---

## Files

- New: `export_presets.cfg` (Windows desktop)
- New: `production/qa/playtest-<date>-coop.md`, `production/qa/evidence/story-055-windows-build-and-4-player-playtest/`

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

---

## Test Evidence

**Story Type**: Integration
**Required evidence**: tests waived at `qa.level` minimal (advisory). Required:
- the playtest report;
- retained screenshots from a 4-player run (each player's view at one moment) in `production/qa/evidence/story-055-windows-build-and-4-player-playtest/`;
- the frame-rate, network and drift numbers.

These need Abdul's PC and three more players; the cloud can only build the export.

**Status**: [ ] Not yet created

---

## Dependencies

- Depends on: stories 044-054 (same folder)

## Decisions this story needs (confirmed by Abdul 2026-12-13: "keep all")

- All of D1-D13 (it tests them together)
