# Story 051 engine and GDScript check

godot-gdscript-specialist, report only (no files edited, no probes run), 2026-12-13. The check covered the 051 code
against `docs/engine-reference/godot/` (4.7), and the Session, LevelRotation, ShiftAbility, SubstanceInventory,
WeaponHolder and PlayerController APIs it calls. It found no compile-level problems. This is the report, condensed,
with what was done about each item.

## Must fix

| # | Finding | Done |
|---|---|---|
| 1 | `pickup_sync.gd`: a double grant after the 2 s offer timeout. A late ANSWER was only logged, the item had already been added in `_on_give`, the pickup was re-offered and added again. | Fixed (part B). The client keeps a `_given` set: a repeated GIVE answers TAKEN and adds nothing (`gives_repeated`). The host takes a late TAKEN as the take while no other peer holds the offer (`late_answers_accepted`). Probe: pickups steps 2b and 2c. |
| 2 | `player_state_sync.gd`: a failure whose FAILED packet is never sent is lost to the host, because `_on_state` never records a failure carried in STATE, so `player_heart_failed` never fires. | Fixed (part A). `_check_state_failure` records it when the peer has no current failure (`failures_from_state`). A later FAILED with the same number counts as a duplicate. Probe: fail scenario. |
| 3 | Solo check open: `test_drops_canteen.tscn` printed nothing in 120 s headless during part B. | Checked by the orchestrator. It prints the same 4 `TEST_DROPS placed` lines on the code before 051 and after it (3 runs each, plus the blink and close variants): [drops-scene/](drops-scene/). The "resources still in use at exit" lines come and go from run to run on both. The suite runs it again. |

## Risks

| # | Finding | Done |
|---|---|---|
| 4 | A client's `_ready_visit` starts at -1 and only `level_ready` sets it. | Fixed (part B): `_ready` takes the visit from `LevelRotation` when the level is already loaded and not traveling. |
| 5 | A failed player's screen effects, heartbeat audio and vignette are not cleared online (`run_ended` is not emitted). | Left for story 053 (down state), listed there. Shift still ends on its own timer. |
| 6 | The client clock (signed 32-bit, 1/10000 s) wraps after about 59.6 h. | Accepted. |
| 7 | Pickups are judged from the teammate's drawn (delayed) position. | Kept. It is harmless, because the taker's machine decides FULL or TAKEN. |
| 8 | Client bookkeeping grows: copies freed on a level change keep their entry, and `_gone` grows. | Fixed (part B): `_prune` on `level_ready`. |
| 9 | Max Ammo filled a failed player's guns. | Fixed (part B): a failed player takes nothing, on host and client alike. The banner and sting still play. |

## Style

| # | Finding | Done |
|---|---|---|
| 10 | Untyped dictionaries in `pickup_sync.gd`. | Typed (part B). `_stats` and `_last_catch_up` stay untyped, because the probes read them by key. |
| 11 | `_draw_delay = 0.1` repeats the data default. | Set from data (part B). |
| 12 | Missing doc comments. | Added (parts A and B). |
| 13 | `get_states()` returned `duplicate()` against a typed return. | Now builds a typed copy (part A). |

## Checked and fine

- **Solo paths:** with no group node there is no PickupSync, so `DropPickup` runs with its net fields off. `HeartRate.failed` is emitted just before `run_ended`, and `ends_run_on_failure` defaults to true.
- **Online gating:** both streams are created only in the roster's online branch, and both also check `Session.is_online()`.
- **Signals:** connect and disconnect come in pairs.
- **Freed nodes:** checked with `is_instance_valid`. A held pickup is released by the timeout, or when the player who was offered it leaves.
- **Integer wrap:** sequences, failure numbers, pickup ids, the clock and the visit all wrap safely. `&` binds tighter than `==`.
- **Wire format:** exact sizes, validated enums, finite floats and bounds, and checked senders.
- **Engine API:** typed `Dictionary[K, V]`, a nested class as the value type, `Array[Array]` and typed const arrays are all valid in 4.7.
- **Data:** every tuning number lives in `player_state_sync.tres` and `pickup_sync.tres`.
