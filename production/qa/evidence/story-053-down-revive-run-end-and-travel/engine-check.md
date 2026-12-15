# Story 053 engine check: findings and what was done

The check was run by godot-gdscript-specialist as report only, in two passes, on 2026-12-14. Its full text is in [engine-check-report.txt](engine-check-report.txt).

**Verdict: no must-fix in either pass.** The Godot 4.7 API is used correctly throughout: typed Dictionaries, real-time timers, `send_bytes` and `peer_packet`, and no removed or renamed APIs.

## Risks and what was done

| # | Finding | Done | Owner |
|---|---|---|---|
| 1 | The GO visit is not masked past 65535 visits | Left as is: it cannot happen in a run. Noted in the LifeSync header | — |
| 2 | A card round that opens or closes during the 1 s rise unlocks input at the wrong time | Fixed. `DownState.set_input_gate(Callable)` is asked when the rise ends. CardSync does not unlock while the player is down or standing up | parts B and A |
| 3 | A heart that fails during a travel left the player down on the new level | Fixed. Failures inside this machine's travel window are not downs, and the heart is restarted when the level loads or becomes ready | part A |
| 4 | A teammate leaving while this machine's Revive holds on them sends LIFE about a peer that is gone | Fixed. The tables are erased first, and hold start/cancel returns early for a gone peer | part A |
| 5 | A stale LIFE about this machine's own player | Left as is: one reliable ordered channel | — |
| 6 | Report A's text said PLAYING hearts reset at travel; the code does not | The code is right and matches solo. p053 checks that the heart is NOT reset | — |
| 7 | `level_exit.gd` has no fallback when the game node lacks `travel_from_exit` | Fixed: it falls back to `travel_to_next_level` | part A |
| 8 | The results timer is not cancelled by `_release` | Left as is: guarded by `_active` | — |
| 9 | Online Enter on the results relies on button focus | Verified on screen: focus is on RESTART, and one Enter press restarted the run (screenshots.txt) | qa-tester |
| 10 | The restart path | Correct as written | — |
| 2nd pass | `spectate_camera.gd _clip` assigned a ternary (a plain Array) to `Array[RID]` every frame while out | Fixed with a typed local | part B |
| style | `get_player_life` returned an uncast Variant | Fixed with `int()` | part A |
| style | No null checks on the coop overlay's data; the name moves up half a line when a status shows | Left as is: LifeSync always loads the overlay with its `.tres`; the half-line shift is cosmetic | — |

## Found later by the probes (game bugs, fixed in this story)

| Found by | Bug | Fix |
|---|---|---|
| p053 travel, runs 0-2 | Walking into the canteen exit never travelled online. A standing player's feet are at exit-local y -0.068 and the test needed y >= 0 | `LevelExit.feet_below_meters` (0.5 m): feet count down to 0.5 m below the box |
| p053 travel, runs 0-2 | A client loading more than 5 s late never got GO and stayed black about 5 s | The host sends GO for its current visit once every client is ready, even after its own hold has timed out; once per visit |
| p053_shot run 3, then p053_restart | After a Restart, a slow client (5 fps) started the new run DOWN, 2 of 2 runs. A stale STATE from the old scene was taken as a new failure | PlayerStateSync drops a client's failure until that client has loaded the host's current level (`failures_not_loaded`) |
| part A's note after that fix | If the host ignores a client's failure, the client keeps a failed heart and locked input | A client watchdog: an unanswered failure recovers after `unanswered_failure_seconds` (2.0 s, revive.tres). The repro never triggered it, so this path is untested |
