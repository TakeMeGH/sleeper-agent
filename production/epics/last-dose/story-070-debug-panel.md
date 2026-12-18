# Story 070: The debug panel: F1 opens pages of cheats and tunable values

> **Epic**: Last Dose
> **Status**: Complete
> **Layer**: N/A (minimal)
> **Type**: UI
> **Estimate**: M
> **Manifest Version**: N/A (minimal — no control manifest)
> **Last Updated**: 2026-12-18

## Context

**GDD**: `design/game-brief.md` (no brief feature; a dev tool)
**Requirement**: Abdul's request (2026-12-17): a debug panel that holds the three cheats we already have, plus values to tune how fast the heart rate falls over time and how much it drops on a hit. "Make sure this very extendable because we will utilize this." The panel can have several pages. F1 opens and closes it.

**Why**: Tuning the heart today means editing `heart_rate.tres` and restarting. With the panel, a value is changed in a running game and its effect is seen at once. The panel is also where every future debug value and button goes, so adding one has to be cheap.

**What is there today (2026-12-17):**
- `src/debug/cheats.gd` (`Cheats`, a node in `game.tscn` and `art_test_UI.tscn`): three cheats on the number row. 8 (`cheat_skip_level`) clears the visit and travels on, 9 (`cheat_add_points`) pays `CheatData.points_amount` (10,000), 0 (`cheat_freeze_heart`) toggles `HeartRate.set_frozen`. On in debug builds, and in release builds while `CheatData.enabled_in_release` is true (it is, so the Steam and itch builds have them). Feedback is a fading message and a "HEART FROZEN" label, both built in code on a CanvasLayer (layer 30).
- In the endless carpark (story 062) skip level does nothing: `travel_to_next_level` returns when `data.endless` is true.
- The two heart values are in `HeartRateData` (`assets/data/heart/heart_rate.tres`): `drop_per_second` = 3.0 bpm a second and `bpm_per_damage` = 1.0 bpm per point of damage. `HeartRate` reads both through `RunUpgrades.apply_to` every time, so the Slow Burn and Thick Skin cards change them on top of the base.
- The same `heart_rate.tres` is the `base_resource` of those cards, so the card text's "{before}" reads the same base.
- Online, each machine runs only its own player's `HeartRate` (story 051); teammates are `RemotePlayer` copies fed by the sync.
- Holding the player: `PlayerController.set_menu_hold` (the online Esc menu, story 054) stops look, move and fire without pausing. The upgrade cards pause the tree in solo.
- F1 is not bound to anything in `project.godot`.
- `game.tscn`'s comment on the Cheats node says "F5 skip level, F6 +points, F7 freeze heart"; the keys are 8, 9 and 0.

**ADR Governing Implementation**: N/A (minimal — no ADRs)
**ADR Decision Summary**: N/A (minimal — no ADRs)
**ADR Version**: N/A (minimal — no ADRs)

**Engine**: Godot 4.7 | **Risk**: HIGH (4.7 timeline row in `docs/engine-reference/godot/VERSION.md`)
**Engine Notes**: none (no ADR engine-compatibility analysis at minimal). Uses only Control nodes (`TabContainer`, `HSlider`, `SpinBox`, `Button`, `CheckButton`); check them against the 4.7 reference before relying on a property.

**Control Manifest Rules (this layer)**: N/A (minimal — no control manifest)

---

## Acceptance Criteria

*From Abdul's request (2026-12-17).*

**Open and close**

- [ ] **F1 opens the panel and F1 closes it**, from anywhere in a run: walking, mid-wave, while the heart is frozen. A new input action `debug_panel` (F1) does it.
- [ ] **The panel is there exactly when the cheats are**: in debug builds, and in release builds while `CheatData.enabled_in_release` is true. With cheats off, F1 does nothing and nothing of the panel is created.
- [ ] **While it is open, the mouse is free and this player is held** (no look, move, fire, dive, Shift or consuming), with `set_menu_hold` or the same hold. The game keeps running, solo and online, so the heart can be watched falling while it is tuned. On close, the hold is released and the mouse goes back to how it was.
- [ ] **It never gets in the way of another screen's hold.** Closing the panel while the online Esc menu, the upgrade cards or a death collapse also holds the player leaves that hold in force. F1 is ignored while the run-end screen shows.
- [ ] **It opens on the page it was last closed on.**

**Pages**

- [ ] **The panel has pages, with tabs along the top.** This story ships two:
  - **Cheats**: Skip level, Add points, Freeze heart.
  - **Heart**: Fall per second, Drop per damage, plus the live heart rate and zone as a read-out, so the effect of a change is seen without closing the panel.
- [ ] **A page shows as many rows as it has and scrolls** when they do not fit on a 1280x720 screen.

**The cheats**

- [ ] **Each cheat is a button on the Cheats page** that does exactly what its key does today, with the same message.
- [ ] **Freeze heart is a toggle** that shows whether the heart is frozen now, also when it was frozen with the 0 key.
- [ ] **The 8, 9 and 0 keys keep working**, with the panel open or closed. Typing digits into a value field does not fire them.
- [ ] **Skip level is greyed out where it cannot act** (the endless carpark, during travel, after the run ended), with the reason in its tooltip.

**The heart values**

- [ ] **Fall per second** (`HeartRateData.drop_per_second`) and **Drop per damage** (`HeartRateData.bpm_per_damage`) each have a slider and a number field, kept in step.
  - Ranges: fall per second 0 to 20 in steps of 0.1; drop per damage 0 to 5 in steps of 0.05. Both from data, not code.
  - A change takes effect on the next physics frame: the heart falls at the new rate, and the next hit drops it by the new amount.
- [ ] **The panel changes the base value; upgrade cards still apply on top.** Each row shows the value in effect after cards when it differs ("in effect: 2.0" with Slow Burn level 2). The card text's "{before}" shows the tuned base.
- [ ] **Each value has a Reset button** back to the value in `heart_rate.tres`, and shows that default next to it, so a value that feels right can be copied into the file by hand.
- [ ] **Tuned values last until the game is closed**: through a restart, a level change and a return to the main menu. They are never written to `heart_rate.tres` or any file.
- [ ] **Online, the heart values tune this machine's own heart only.** A teammate's heart keeps the values on their machine.

**Extendable**

- [ ] **Adding a tunable number from a data resource takes one data entry and no code**: a new entry (page, label, resource, property, range, step) added to the panel's data in the editor appears as a slider row with Reset and default, on its page.
- [ ] **Adding a button, a toggle or a number read through code takes one call** from the system that owns it, with no new scene or layout code:
  - a button: a label and a `Callable`;
  - a toggle: a label, a getter and a setter;
  - a number: a label, a getter, a setter, a range and a step.
- [ ] **A page appears the first time something is added to it.** Its place among the tabs comes from data (a page order list); a page not in the list goes at the end.
- [ ] **A row added by a node goes away when that node leaves the tree** (a level unloaded, a player freed), so no row ever acts on a freed object.
- [ ] **Everything this story puts on the panel goes in through those two ways**, not by hand in the panel's scene: the three cheats by call, the two heart values by data entry. They are the proof the ways work.
- [ ] **The panel's script tells how to add a value**, in its doc comment: one example of each way.

**Look**

- [ ] **The layout is in scenes that can be edited in the editor** (Abdul's preference): the panel, a page, and one item scene per row kind. The scripts only fill them in.
- [ ] **It reads as a dev tool and never as part of the game**: a plain dark panel on one side of the screen, the game still visible beside it, small readable text, above the HUD and every other screen.

---

## Implementation Notes

- **Where it lives.** A `DebugPanel` node with its scene (`src/debug/debug_panel.tscn`) in `game.tscn` and `art_test_UI.tscn`, next to `Cheats`, on a CanvasLayer above the cheat messages. Its own `process_mode` is ALWAYS, so it opens and works while the tree is paused (the upgrade cards in solo).
- **Finding it from a system.** As `RunUpgrades.find_for(node)` does: a static `DebugPanel.find_for(node)` returns the panel of that node's game, or null when cheats are off. Every caller checks for null, so release builds with cheats off do nothing. No autoload.
- **The two ways in:**
  - **Data**: `DebugPanelData` (`assets/data/debug/debug_panel.tres`) holds `page_order` and an array of `DebugValueEntry` resources: `page`, `label`, `resource`, `property`, `min_value`, `max_value`, `step`, and an optional `upgrade_stat` (for example `&"heart.drop_per_second"`) for the "in effect" line through `RunUpgrades.apply_to`. The panel edits `resource.set(property, value)` on the loaded resource. Because Godot shares a loaded resource, this is the instance the player's `HeartRate` holds. The default shown and used by Reset is the value read when the panel first loads the entry.
  - **Code**: `add_button(page, label, callable, owner)`, `add_toggle(page, label, getter, setter, owner)`, `add_number(page, label, getter, setter, min, max, step, owner)`. Each row is tied to `owner` and removed on its `tree_exiting`. A getter is polled while the panel is open (so the freeze toggle and the heart read-out stay true when something else changes them).
- **Row scenes**: `debug_page.tscn` (a ScrollContainer with a VBox), `debug_row_button.tscn`, `debug_row_toggle.tscn`, `debug_row_number.tscn` (label, slider, number field, default, "in effect", Reset), `debug_row_readout.tscn` (the live rate and zone). Each has `%UniqueName` nodes the script fills in.
- **Cheats**: `Cheats` registers its three rows in `_ready` through the code way. Its key handling stays. Its message and frozen label can stay as they are; moving them into a scene is not this story's work.
- **Holding the player**: `set_menu_hold` is a single flag today, shared with the online Esc menu. If both can hold at once, closing one must not release the other: count holds or give the panel its own flag. Check `CoopMenu`, `CardSync._block_input` and the death collapse.
- **Typing**: while a number field has focus, the 8, 9, 0 and F1 keys go to it. Handle F1 in `_input` so it closes the panel even then, and let the field take the digits.
- **Fix** the stale "F5 / F6 / F7" comment on the Cheats node in `game.tscn` and `art_test_UI.tscn` to 8 / 9 / 0.
- **Check**: nothing else duplicates `heart_rate.tres` at load (`level_rotation._debug_end_run` duplicates it only on its own debug path). A duplicated copy would not see the panel's change.

---

## Out of Scope

- Saving tuned values to a file, or presets to load.
- Writing a value back into `heart_rate.tres` from the panel.
- Debug rows for other systems (enemies, guns, zones, waves). They come later through the same two ways.
- Changing what the three cheats do, or their keys.
- Sending a tuned value to teammates online.
- A gamepad way to open or use the panel.

---

## Files

- `src/debug/debug_panel.gd`, `debug_panel.tscn`: the panel (F1, the hold, the mouse, pages, both ways in, `find_for`)
- `src/debug/debug_panel_data.gd`, `debug_value_entry.gd`: the data classes
- `src/debug/debug_row.gd`: the rows' shared base (`tied_owner`, `get_label_text`, `refresh`)
- `src/debug/debug_page.gd` + `.tscn`, `debug_row_button.gd` + `.tscn`, `debug_row_toggle.gd` + `.tscn`, `debug_row_number.gd` + `.tscn`, `debug_row_readout.gd` + `.tscn`: the page and row scenes
- `assets/data/debug/debug_panel.tres`: page order, the two heart entries, poll rate, held actions
- `src/debug/cheats.gd`: `Cheats.is_allowed`, registers its three rows and the heart read-out
- `src/debug/cheat_data.gd`, `assets/data/debug/cheats.tres`: the panel's row labels, page names, skip reasons and read-out format
- `src/player/player_controller.gd`: `set_debug_hold` / `is_debug_held`, counted by `is_input_blocked`
- `src/run/game.tscn`, `src/run/art_test_UI.tscn`: the DebugPanel node; the Cheats comment fixed to 8 / 9 / 0
- `project.godot`: the `debug_panel` action (F1)
- Probes (not game code): `.scratch/probes/p070.gd`, `p070_shot.gd`, `p070_net.gd`; copies in `production/qa/evidence/story-070-debug-panel/`

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

---

## Test Evidence

**Story Type**: UI
**Required evidence**: tests waived at `qa.level` minimal (advisory). Retained screenshots of each screen touched, in `production/qa/evidence/story-070-debug-panel/`:
- the game with the panel closed (nothing of it on screen);
- the Cheats page open, Freeze heart on, the "HEART FROZEN" label showing;
- the Heart page open with a tuned fall per second, the read-out showing the rate falling at it;
- the Heart page with an upgrade card taken, showing the "in effect" value;
- the Cheats page in the endless carpark with Skip level greyed out.

Plus a probe (`probe.txt`) for the rules:
- F1 opens and closes; with cheats off, no panel is created;
- while open, the player is held and the mouse free; on close, both restored; another hold stays in force;
- each cheat button does what its key does; the toggle follows a freeze made with the 0 key;
- a tuned fall per second is the measured fall of the heart over 2 s, within 1 %; a tuned drop per damage is the measured drop of one hit;
- Reset restores the file's value; a restart keeps the tuned value;
- a data entry added in the probe appears as a row and edits its resource; a code row whose owner is freed disappears;
- online (host and client), a client's tuning changes only the client's heart.

**Status**: [x] Probe log and screenshots retained

---

## Dependencies

- Depends on: story 002 (heart rate), story 038 (upgrade cards and `RunUpgrades`), `../multiplayer/story-051-own-heart-kit-and-pickups.md` (each heart on its own machine), `../multiplayer/story-054-coop-screens.md` (the menu hold)
- Also touches: story 062 (skip level in the endless run)

---

## Completion Notes
**Completed**: 2026-12-18 (built 2026-12-17, committed as 4251ce9)
**Criteria**: 23/24 passing (1 deferred: the cheats-off half of "the panel is there exactly when the cheats are": needs a release build with `CheatData.enabled_in_release` off, to be checked in a playtest)
**Deviations**: Advisory: the Implementation Note's "the default is the value read when the panel first loads the entry" is superseded. The default shown and Reset's value are read from the file on disk (`ResourceLoader.load` with `CACHE_MODE_IGNORE`), so Reset still gives the file's value after the tuned resource was already changed. Kept by Abdul.
**Test Evidence**: waived at `qa.level: minimal`; retained screenshots 01–05, probe logs (carpark 50/50, classic 6/6, online 16/16, windowed 2/2) and the evidence stamp in `production/qa/evidence/story-070-debug-panel/`
**Reviewed by**: self, no independent review (solo mode)

## Calls beyond the design
- The panel is 400 px wide on the right edge, full height, on layer 50 (above every other screen); its width is set in `src/debug/debug_panel.tscn`, not in data · kept 2026-12-18
- A small dark blue-grey theme with an amber title, inside `debug_panel.tscn`; the words "DEBUG", "F1 closes", "Reset", "default:" and "in effect:" · kept 2026-12-18
- Skip level's greyed-out reasons ("The endless map has no next level.", "A level change is under way.", "The run has ended.") and the heart read-out format "%.1f bpm  %s", in `assets/data/debug/cheats.tres` · kept 2026-12-18
- Opening the panel releases Shift, both doses and fire (`blocked_actions` in `assets/data/debug/debug_panel.tres`) · kept 2026-12-18
- Closing the panel does not re-capture the mouse when the game is paused or another screen holds the player (`src/debug/debug_panel.gd`) · kept 2026-12-18
- The panel closes itself when the run ends (`src/debug/debug_panel.gd`) · kept 2026-12-18
- The default and Reset come from the file on disk, not the value in memory at first load (`src/debug/debug_panel.gd`, `_file_value`) · kept 2026-12-18
- Tuned resources are kept in memory through a trip to the main menu (`DebugPanel._held_resources`) · kept 2026-12-18
- On an online client, Skip level is not greyed out and acts as the 8 key does (`src/debug/cheats.gd`) · kept 2026-12-18
