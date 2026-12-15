# Story 054 engine check: findings and what was done

The check was run by godot-gdscript-specialist as report only, in one pass, on 2026-12-15. Its full text is in [engine-check-report.txt](engine-check-report.txt).

**Verdict: no must-fix.** The Godot 4.7 API is used correctly:
- `Timer.ignore_time_scale`
- manual AnimationPlayer callbacks
- typed `Dictionary[K, V]`
- `Label.text_overrun_behavior`
- the `hud.tscn` restructure, which keeps every unique_id

Its risks were things to test online. The probe `p054` and the screenshots tested them, as below. None was fixed in code before the probe ran (decision log, 2026-12-15T03:10).

## Risks and what was done

| # | Finding | What the probe or screenshot showed | Done |
|---|---|---|---|
| 1 | Host mouse after a card round opens with the menu open: the cards could save VISIBLE as the mouse mode to restore | **Not reproduced.** p054 esc: after the cards close, the host's mouse is CAPTURED, and the next wave starts after both picks | Left as is; recorded for Abdul |
| 2 | One frame of hidden cursor when a stand-up happens with the menu open | 1 of 39 recorded frames not VISIBLE, put back within 2 frames; the check passes | Left as is: a one-frame blink at most |
| 3 | The danger pulse on a teammate row runs in idle mode, so time scale stretches it | Online time scale is always 1 (story 050), so the pulse never stretches online | Left as is |
| 4 | Signal connections without explicit disconnects (panel, menu) | No double-fire across restart, travel or leave in any p053/p054 run. Godot drops a connection when its receiver is freed | Left as is |
| 5 | The weapon holder pauses while the menu is open, which might stall a reload | The reload kept running with the menu open and finished; the host saw magazine 12 | No change needed |
| 6 | Opening the menu cancels a revive hold | The builder's documented choice: Esc is a deliberate act | Left as is; recorded for Abdul |
| 7 | The menu can open while down or out | Opens and closes correctly. While OUT the mouse stays visible after closing, by design (`_may_capture` honours `input_locked`) | No change needed |
| 8 | `p053.gd:657` read the revived line from CoopOverlay | p053 now reads NetMessages through `_msg_lines()`; p053 revive 34/0 | Probe updated |
| 9 | The lobby message stack could overlap the centred menu panel | **Confirmed at rect level.** The 440 px lines (x 16-456) crossed the panel edge at x 320. Default names stop at x ~160, but a long Steam name would draw over the border | **Fixed** in part 2: `NetMessages.line_width` (440 in a run, 288 in the main menu, so lines end at x 304) |
| 10 | "3 resources still in use at exit" on headless `game.tscn` | The same two leak lines are in story 053's final suite log, so this is not new in 054 | Left as is |
| 11 | `Hud.get_bar_height_ratio()` flips to the solo value once the session resets | Read only at `_ready` and at placement time, so harmless today | Left as is |
| style | `_is_online()` lookup repeated in five scripts; a ternary in `teammate_item.gd:52` | — | Left as is |

## Found later by the probe

| Found by | Issue | Done |
|---|---|---|
| p054 panel | A teammate's row first shows their cached rate from before the down ("5 BPM", pulsing) for 0.031-0.034 s (2 frames) after they return | Recorded only (decision log): too short to see, and hiding the rate would add a state that can stick |
