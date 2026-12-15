# Story 052 engine and GDScript check

godot-gdscript-specialist, report only (no files edited, no probes run), 2026-12-14. The check read all of
`economy_sync.gd`, `slot_sync.gd`, `card_sync.gd`, `weapon_box.gd` and `upgrade_offer.gd`, and the before/after diffs of
the other changed files. It did not read the three `*_sync_data.gd` files or all of `buy_door.gd` and
`slot_upgrade_button.gd` (diffs only). `docs/engine-reference/godot/` has no entry for any API this code uses
(`send_bytes`, `peer_packet`, `ENetPacketPeer.get_statistic`, `Input.action_release`, `process_priority`, typed
Dictionary, enum `find_key`); each was checked from memory, and none looks removed or renamed in 4.x. Verdict: no hard
blocker. This is the report, condensed, with what was done about each item.

## Must fix

| # | Finding | Done |
|---|---|---|
| F1 | `economy_sync.gd`: a SHARED grant the buyer cannot apply (wallet changed during the round trip, goods check failed) only counted `grant_unpaid`. The door then never opened on the buyer's machine while it was open everywhere else. | Fixed (part A, fix round 1). `_settle_own_grant` and the late-grant branch call `_show_shared_unpaid`, which runs the station's idempotent `show_teammate_buy`. New stat `shared_shown_unpaid`. A Pending now keeps `shared` from request time. |
| F2 | `economy_sync.gd` + `weapon_box.gd`: the host's own failed shared buy (for example the host pull could not start) was charged on the ledger and never refunded. | Fixed. Part A: the host refunds its own failed `apply_grant`, shared or not; "final, never returned" applies only to a client's shared grant. Part B: `WeaponBox.apply_grant` draws the host's pull (`draw_pull()`) before `try_spend`, so a pull that cannot start takes no points and returns false. |

## Risks

| # | Finding | Done |
|---|---|---|
| F3 | Price-0 takes filled the 16 returnable slots; eviction built an array each time. | Fixed (part A): free grants are not stored; `Ledger.returnable_order` gives the eviction order. |
| F4 | A RETURN cannot be verified; EARN has no plausibility band. A modified client can keep goods or forge points. | Documented in `economy_sync.gd`'s header (part A). Left for a security pass; listed for Abdul. |
| F5 | `price == 0` was the only thing telling a take from a pull. | Fixed (part B): the box's state (OFFERING) decides; `get_last_grant_kind()` labels grants for SlotSync; `WeaponBox._ready` warns on a price of 0 or less. |
| F6 | `CardSync._exit_tree` left the offer online and the input locked. | Fixed (part C): `_exit_tree` and `_on_session_ended` run `_release`, which lifts the lock, restores the heart and clears the offer (deferred on exit). |
| F7 | Two round paths: (1) the offer's blocked branch emitted `released` online with no pick report; (2) a host with no cards fires `released` inside `start_offer`. | (1) Fixed (part C): the branch reports a NONE pick. (2) Checked by part C, no change: `wave_spawner.gd` and LevelRotation only await `released` when `is_holding()` is true, so an early release is never missed and never starts a wave twice. |
| F8 | `Input.action_release` as the card-time blocker; unverified whether `process_priority` orders input and whether key echo re-presses. | Put to the ENet probe (p052 cards, runs 3-4): hold Shift and a dose key through the card open. |

## Style and smaller items (F9)

| Finding | Done |
|---|---|
| `card_sync.gd` OPEN visit check passed for visit 65535 while `_ready_visit` was -1. | Fixed (part C): `_ready_visit >= 0` added. |
| A hook returning an int outside `Refusal` made the buyer wait 2 s. | Fixed (part A): clamped to UNAVAILABLE, stat `hook_bad_refusals`. |
| `slot_sync.gd` rehashed the station paths on every packet. | Fixed (part B): `_station_hash` cached at level load. |
| `slot_sync.gd` START tier not checked against the data. | Fixed (part B): an out-of-range tier is dropped as unknown before the cues start. |
| `upgrade_offer.gd` `_update_waiting` formatted text every frame. | Fixed (part C): rebuilt only when the count or whole second changes. |
| `_stats` are string-keyed Dictionaries (~25 keys per stream). | Kept; fine for probes. |
| Catch-up for doors and luck levels relies on EnemySync resending LEVEL_READY. | Kept; noted. |

## Found by the ENet probe (p052 run 2), not the check

| Finding | Done |
|---|---|
| A client whose heart failed was still waited on until the 20 s card timer; CardSync's header said "at once". | Fixed (part C): the host drops a failed client at round start and on `PlayerStateSync.player_heart_failed`, sends STATUS, closes if the list empties (`failed_not_waited`). A failed HOST still waits for its own pick or timer (listed for story 053). |

## Checked and fine (from the report)

- Door double buy: `_decide` is sequential; the second buy fails `check_shared` and is refused. Paid once.
- Late client: gets OPEN once per visit; `restore_open` is guarded.
- Slot machine: the grant starts the host pull synchronously, so a second request sees ROLLING and is refused IN_USE;
  GRANT goes out before START on the same reliable channel; the client rebuilds the result from the grid and checks it.
- A puller who leaves or fails frees the machine (CLOSE); `_running` is cleared on level load.
- Integer wrap: request, pull and round ids use `% 0xFFFF + 1`; sizes are bounds-checked per kind.
- Every `connect` has a matching guarded disconnect.
- Interactor `_waiting` is always cleared through `_on_host_answer`.
- Solo: every online path is behind `get_economy()`, `SlotSync.find()` or `is_online`; `BuyStation.buy` and
  `WeaponBox._deliver` run the same steps as before; the new `Refusal.IN_USE` is appended at the end of the enum.
- Timeouts, intervals, the max price and grace times are in `.tres` data.

Full report: copied from the agent's hand-back to `engine-check-report.txt` next to this file.
