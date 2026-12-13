# Story 004: Two-handed viewmodel and consuming in first person

> **Epic**: Last Dose
> **Status**: Complete
> **Layer**: N/A (minimal)
> **Type**: Visual/Feel
> **Estimate**: M
> **Manifest Version**: N/A (minimal — no control manifest)
> **Last Updated**: 2026-12-13

## Context

**GDD**: `design/game-brief.md`
**Requirement**: Brief MVP feature 2

**ADR Governing Implementation**: N/A (minimal — no ADRs)
**ADR Decision Summary**: N/A (minimal — no ADRs)
**ADR Version**: N/A (minimal — no ADRs)

**Engine**: Godot 4.7 | **Risk**: HIGH
**Engine Notes**: none (no ADR engine-compatibility analysis at minimal)

**Control Manifest Rules (this layer)**: N/A (minimal — no control manifest)

---

## Acceptance Criteria

*From the brief's MVP list ("The gun is held in the right hand and the substance in the left…"):*

- [ ] The gun is held in the right hand, visible in first person, and changes with the selected gun (placeholder low-poly models are fine).
- [ ] The left hand holds the substance in use; holding coffee or cigarette plays a visible consume animation that follows the hold (starts on `consume_started`, ends on `consume_ended`).
- [ ] Coffee and cigarette look different from each other.
- [ ] Firing and reloading show on the gun (recoil, reload motion).
- [ ] The viewmodel never clips through nearby walls badly enough to hide the gun.
- [ ] Style matches the brief's art direction: gritty low-poly, desaturated.

---

## Implementation Notes

- Render the viewmodel so it does not clip into geometry (separate `SubViewport` or a depth-handling material); check `docs/engine-reference/godot/modules/rendering.md` first.
- Drive animation from the signals of stories 001 and 003; the viewmodel never changes ammo or heart rate itself.

---

## Out of Scope

- Story 001: gun logic. Story 003: substance logic. Story 007: dive camera motion.

---

## Files

- `src/viewmodel/viewmodel.gd`, `viewmodel.tscn`, `viewmodel_data.gd`, `viewmodel_gun_data.gd`, `viewmodel_substance_data.gd`
- `assets/data/viewmodel/viewmodel.tres`
- `src/player/player.tscn` (Viewmodel under Head/Camera3D; placeholder gun removed), `src/player/test_range.gd` (debug exports)
- `src/player/test_range_reload.tscn`, `src/player/test_range_wall.tscn` (capture scenes)

## QA Test Cases

**Visual/Feel verification steps:**

- **AC-1/2**: Setup: start a run, switch each gun, hold each substance. Verify: right-hand gun and left-hand substance read clearly. Pass condition: both visible, consume animation runs for the whole hold.

---

## Test Evidence

**Story Type**: Visual/Feel
**Required evidence**: retained screenshots in `production/qa/evidence/` (gun only, consuming coffee, consuming cigarette, mid-reload) + sign-off in `production/qa/evidence/story-004-viewmodel-evidence.md`

**Status**: [ ] Not yet created

---

## Dependencies

- Depends on: `story-001-weapons-pass.md`, `story-003-substances.md` (same folder)
- Unlocks: None

## Completion Notes
**Completed**: 2026-12-13 (closed with /story-done after Abdul's sign-off on 2026-12-13; verdict COMPLETE WITH NOTES)
**Criteria**: 6/6 passing (right-hand gun per gun, left-hand substance with the consume pose, coffee vs cigarette, fire and reload on the gun, no wall clipping, gritty low-poly look; feel by Abdul's sign-off)
**Deviations** (advisory):
- The gun is an untextured grey placeholder.
- Steam and smoke have no retained screenshot (judged in play).
- The consume pose is polled from the substance inventory each frame rather than wired to `consume_started`/`consume_ended` by name; it follows the hold the same way.
- The story names `story-004-viewmodel-evidence.md`; the doc in use is `story-004-viewmodel-and-consuming-evidence.md`.
- Story 011 later replaced the placeholder arms; the screenshots show the earlier arm. The evidence stamp shows files changed by later stories (011, 016, 037).
**Test Evidence**: Visual/Feel, tests waived at qa.level minimal; retained evidence in `production/qa/evidence/story-004-viewmodel-and-consuming/`; sign-off in `production/qa/evidence/story-004-viewmodel-and-consuming-evidence.md` (Abdul, 2026-12-13)
**Reviewed by**: self, no independent review (solo mode: QL-TEST-COVERAGE and LP-CODE-REVIEW skipped)

## Calls beyond the design
- The substance prop shows only while its stash is not empty (`src/viewmodel/viewmodel.gd`, `substance_shown`) · kept 2026-12-13
- Steam and smoke puffs are world-space and can be switched off in data (`viewmodel.gd`, `fx_enabled`) · kept 2026-12-13
- The free hand joins the reload motion (`viewmodel.gd`, `_substance_away`) · kept 2026-12-13
