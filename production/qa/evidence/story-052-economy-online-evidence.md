# Story 052: The economy online: points, buy stations, slot machine, doors and cards — evidence

> **Story**: `production/epics/multiplayer/story-052-economy-online.md`
> **Type**: Integration
> **Captured**: 2026-12-14 with Godot 4.7.2 (official Linux build).
> - The probes ran headless with real ENet on localhost, one Godot process per player.
> - The screenshots are Movie Maker 1280x720 at 30 fps under xvfb with the Compatibility renderer, from the client's screen in one online session. In the cloud this is software GL, so the light is darker than the Forward+ look of a Windows build.
> **Built by**: `/build-all-stories 44-55` (dev-story, then story-done), typed by Abdul on 2026-12-13.
> - Part A (points per player, buys checked by the host, shared doors: EconomySync): network-programmer.
> - Part B (the slot machine one player at a time, luck for everyone: SlotSync): network-programmer, in parallel on separate files.
> - Part C (upgrade cards without a pause, the wave waiting for picks: CardSync): network-programmer, in parallel on separate files.
> - Engine check: godot-gdscript-specialist (report only). Its fixes: the same three network-programmers.
> - The probes `p052` and `p052r`, the screenshots: qa-tester.
> **Depends on**: stories 049 and 051 (both Complete).
> **Decisions**: D5 (points per player, shared doors), D8 (cards without a pause) and D10 (one player at the slot machine), confirmed by Abdul on 2026-12-13 ("keep all").

## What a player sees

Screens from the client in one online session. The numbers for each frame are in [screenshots.txt](story-052-economy-online/screenshots.txt).

| Shot | What it shows |
|---|---|
| [client-teammate-at-slot-machine.png](story-052-economy-online/client-teammate-at-slot-machine.png) | The host is pulling the slot machine. The reels are mid-roll (the cells change from frame to frame), the host's body stands at the machine on the left, and the client's prompt reads **SLOT MACHINE 950 PTS** with **IN USE** in red. The client's HUD still reads 500 points: only the host paid. |
| [client-cards-waiting-r2.png](story-052-economy-online/client-cards-waiting-r2.png) | A wave is cleared. The client's own three cards are up under CHOOSE ONE, and above the title: **Waiting for 1 player: Player 1 (5 s)**, the host still choosing. The game is not paused (the HUD clock moves on). |
| [client-cards-host-picked-r2.png](story-052-economy-online/client-cards-host-picked-r2.png) | The host has picked. The client's cards are still up, and the client is alone on the waiting list. Its line is empty, because a player's own name is left out. |
| [host-after-own-pick-r2.png](story-052-economy-online/host-after-own-pick-r2.png) | The host's screen after its own pick: its cards are gone and the line still reads **Waiting for 1 player: Player 2**. |

The first card shots, [client-cards-waiting.png](story-052-economy-online/client-cards-waiting.png) and [client-cards-host-picked.png](story-052-economy-online/client-cards-host-picked.png), are kept: in the first, the Waiting line covered the middle card's "2" key hint. Part C moved the line in `upgrade_offer.tscn` (fix round 2) and the shots were retaken. The probe logged the label, title, card and HUD rows on every frame of the retake and found no overlap.

## How it works

**Points per player and buys checked by the host (part A).** `EconomySync` (`src/net/economy_sync.gd`, packet magic 0x42) is made by `PlayerRoster` only when the Session is online. Solo has none.
- Each machine keeps its own wallet. Hits and kills pay the shooter on the shooter's machine, with that player's own heart bonus. The host keeps a ledger per player from the earned totals each machine reports (EARN, at most one per 0.25 s).
- Holding F at a host-checked station (the ammo crate, the vending machine, a door, the slot machine and its luck buttons) sends BUY. The host checks the visit, the station table hash, the price, the station's shared state, any hooks, and `min(ledger, balance seen) >= price`. Then it takes the price and sends GRANT to everyone, or REFUSED to the buyer only.
- The buyer applies its own grant (spend, then deliver; the HUD roll and cash sound there only). Everyone else plays the station's teammate feel (sounds, the crate lid, the vending drop, the door opening).
- A personal grant the buyer can't apply is given back once (RETURN). A shared grant (a door) is final. A buyer with no answer after 2 s (data) is refused UNAVAILABLE with nothing taken.
- Doors are shared: the host opens its own copy at the decision, so a second buy sees it open and is refused. Paid once. A late client gets OPEN for each open door when it loads.

**The slot machine, one player at a time (part B).** `SlotSync` (`src/net/slot_sync.gd`, 0x4D).
- A pull is a BUY. The host draws the pull with its own rng and the current luck levels (before it takes any points), plays it and sends START with the grid. Clients rebuild the result from the grid and play it; they never roll.
- While a pull rolls or offers, everyone but the puller sees IN USE. Only the puller can take the gun (a free BUY); others see it fly to the puller. An untaken offer closes on the host's timer (CLOSE).
- Tier Luck and Line Luck are bought for the machine: the host raises its RunState and sends LEVEL, and clients raise theirs step by step (pips, prices, MAXED and the chime as in solo).

**Upgrade cards without a pause (part C).** `CardSync` (`src/net/card_sync.gd`, 0x43).
- When a wave is cleared, the host opens a round for itself and every client that has loaded the level (OPEN). Each machine draws its own three cards from its own upgrades. The tree is not paused.
- The chooser's input is locked (move, look, dive, fire, weapon keys, buy), and Shift and the dose keys are released every frame while the cards are up. Its heart is held where it was while the cards are up online, and let go when they close.
- Each pick goes to the host (PICKED); the host sends STATUS with who is still choosing; each screen shows the line. The next wave waits until the round closes: everyone picked, or the 20 s timer (data) picked at random for anyone left, plus 1 s grace for late reports.
- A client whose heart has failed is dropped from the list at once (at the round's start or when the failure arrives). A player who leaves is dropped at once. Travel and run end cancel the round.
- Solo keeps today's pause.

## Two copies over ENet: the probe

`p052` ([p052.gd.txt](story-052-economy-online/p052.gd.txt), driver [p052_run.sh.txt](story-052-economy-online/p052_run.sh.txt)) runs a host and a client as two headless Godot processes on localhost, one scenario at a time.

| Scenario | Run 2 (built code) | Runs 3 and 4 (after fix round 1) | Runs 5 and 6 (probe fix round 3) |
|---|---|---|---|
| points | 28 / 1 (probe: grenade missed) | 28 / 1 (probe: lag timed from its own wait) | 29 / 0 each |
| buy | 23 / 0 | 23 / 0 each | — |
| door | 22 / 0 | 22 / 0 each | — |
| slot | 31 / 0 | 31 / 0 each | — |
| cards | 37 / 3 (1 game: a failed player waited on to the timer; 2 probe) | 45 / 1 / 2 inconclusive (probe: Shift held in NORMAL) | 46 / 0 / 2 inconclusive each |
| solo | 10 / 0 | 10 / 0 each | — |

PASS / FAIL (/ INCONCLUSIVE). Run folders: [p052-run1/](story-052-economy-online/p052-run1/) to [p052-run6/](story-052-economy-online/p052-run6/). Every run had 0 script errors, and every rejected, unknown and hash-mismatch counter of all ten streams was 0 at the end of every scenario in runs 3 to 6. Thresholds were written in the probe's header before run 1; its "Fix round" blocks change only how the probe measures or sets up, and are listed there.

The numbers (runs 3-6):
- **Points:** the client's pistol kill paid 15 + 90 at ×1.5 (120 bpm), 500 → 605, matching the solo formula; the host's wallet did not move. A grenade from 7 m paid its thrower once (90 at ×1.5). The host's ledger followed the client's balance 0.033-0.182 s after each payout. The reverse (the host's kill) paid only the host.
- **Buy:** the crate took 500 from the ledger and the wallet; the vending machine 300. The host played the teammate feel once per buy. An unaffordable buy was refused CANNOT_AFFORD on the client only. A buy with no answer was refused at 2.0 s, and the late grant was given back once.
- **Door:** the host paid 750; the client's buy at the same moment was refused (SHARED). The door opened once, animated, on each machine, both RunStates marked it, and the host's spawner gained the area's spawn points. A client loading 15 s later saw it open without the animation.
- **Slot:** the client's pull took 950 from its wallet and the ledger, and showed the same result as the host's (same grid, gun, tier). ROLLING started 0.013 s apart on the two machines. The host was refused IN USE while it rolled and offered. Of two pulls at once one was granted and one refused IN USE; 950 was paid once. Only the puller got the gun. Tier Luck reached level 1 on both machines, and the client's next pull was shown at that level.
- **Cards:** the tree was never paused; the next wave waited for both picks; "Waiting for 1 player" showed on each screen; each pick raised only its own player's card. The timer picked at 20.015 s on the host and 20.016 s on the client. After a timer pick, the wave started 5.584 s later, inside the data's limit of 6.082 s (5.00 s between waves + 0.582 s pick show + 0.5 s). A client whose heart failed during a round was dropped 0.001-0.015 s later and the round closed at once (ALL_PICKED); one failed before the round was off the list 0.016 s after the open.
- **Keys held through the cards (engine check F8):** Shift and the coffee key held from the round's open: no coffee was used while the cards blocked input; after the close, coffee went 7 → 6 and a Shift tap started superspeed.
- **Inconclusive:** shooting with the cards up and after they close. Headless never captures the mouse and the weapon only fires while it is captured, so no shot fired on either machine. By the code, `set_input_locked` turns off the holder's physics and input (`player_controller.gd`:35-38). Moving (0.000 m locked, 2.5 m free) and buying (no target locked; the hold fills free) are proven.

## Solo is unchanged

The probes of stories 024-034 were lost with earlier sessions (only their logs survive). `p052r` ([p052r.gd.txt](story-052-economy-online/p052r.gd.txt)) is one solo stand-in that covers the same ground on today's game scene: points and the heart bonus, the three gun slots, the crate and the vending machine, the weapon box and slot machine with a fixed rng (pull, reels, gun, upgrade, Overdose jackpot), the luck buttons, a door and its spawn points, and the cards. Story 034 (Max Ammo) is covered by story 051's `p051r`. The 038 probes survive and were run as they are.

The baseline ran on a copy of the project taken before story 052 ([baseline/](story-052-economy-online/baseline/), see its README.txt): p052r 61/0 twice with identical lines, p038 84/0 (+2 NOTRUN headless), p038b 9/0, p051r 69/0.

On the 052 code: p052r 61/0 after the parts, after fix round 1 ([p052r-after-fix1.txt](story-052-economy-online/p052r-after-fix1.txt)) and in the final suite, with every PROBE line identical to the baseline.

**p038 flake (not 052's).** p038's check "4 resume: the danger countdown runs again" failed in 2 of 3 runs on the fixed code: 4.20 → 4.55 s instead of → 3.55 s. In both failing runs, section 4's random card was IRON HEART, whose level 1 adds exactly 1.0 s to the 5.0 s pass-out countdown (3.55 + 1.00 = 4.55). The countdown does run (the same 0.65 s elapsed); the check reads the seconds left, which the card raises. Four runs on the pre-052 copy drew other cards there and passed. The draw uses `randomize()`. Runs: [p038-flake/](story-052-economy-online/p038-flake/). p038 is not changed.

## Engine check (godot-gdscript-specialist, report only)

No hard blocker. Two must-fix items, both fixed in fix round 1: a shared grant the buyer could not apply left the door closed on that machine (F1), and the host's own failed buy stayed charged (F2). The risks and smaller items were fixed or documented; the RETURN and EARN trust gap is left for a security pass. Every item and what was done: [engine-check.md](story-052-economy-online/engine-check.md); the full report: [engine-check-report.txt](story-052-economy-online/engine-check-report.txt).

## Checks on the final code

One suite run after every fix, one step at a time (one ENet port): [suite_summary_final.txt](story-052-economy-online/suite_summary_final.txt), outputs in [suite-final/](story-052-economy-online/suite-final/). Script: [suite052.sh.txt](story-052-economy-online/suite052.sh.txt).

| Step | Result |
|---|---|
| Parse check | 25 of 25 ok (the 18 changed or new game scripts and 7 probes) |
| Import | exit 0, 0 ERROR lines |
| p052 (this story) | points 29/0, buy 23/0, door 22/0, slot 31/0, cards 46/0 (2 inconclusive: headless shooting), solo 10/0; 0 script errors |
| p051 (story 051) | state 28, hits 25, fail 21, pickups 37, maxammo 20, upgrade 14, late 18, solo 7: all pass |
| p050 (story 050) | props 35, zones 42, time 32, late 17, solo 7: all pass |
| p049 (story 049) | solo 6, shots 38, enemyfire 21, ff 19, cheat 23, lag 27, blast 46, feel 50: all pass |
| p048 (story 048) | solo 8, hc 33, travel 20, boss 19, leave 15, target 32, late 21, ranged 24: all pass |
| p047 (story 047) | t 57/0, solo 21/0, r 86/2 (below) |
| p045 (story 045) | 149/0 |
| p052r (solo stand-in) | 61/0, 0 PROBE lines differing from the 052 baseline |
| p038 (story 038) | 84/0 (+2 NOTRUN headless); 6 lines differ from the baseline, all PASS lines naming the randomly drawn cards in section 6 |
| p038b | 9/0, as the baseline |
| p051r | 69/0, 0 lines differing from the baseline |
| p037 | 32/0; 2 lines differ from 051's final: one PASS line names physics frame 792 instead of 794 |
| p039 | 65/0 (+2 NOTRUN), 0 lines differing |
| p050 solo vs 051's final | 0 check lines differing |
| p035r | 84/0, 0 lines differing |
| p042 | 45/0; the 2 differing lines are the frame-time numbers of F1 (2.094 ms average, against 16.7 ms) |
| p040, p043 | 24/0, 68/0 |
| Headless main scene, `game.tscn`, `test_drops_canteen.tscn` | exit 0, 0 script errors; the drops scene placed its 4 drops |

**p047 r, 86/2:** the two FAILs are the drop timing seen since story 049: the dropped player's body was gone after 8.02 s and 8.00 s, against an 8.0 s limit. Story 051's final suite had the same two. It is story 049's drop-detection item (skipped there as a scope change), not 052's: no 052 code is on that path. No threshold was changed.

## Notes and open items

- **Security (engine check F4, part A call 5):** each machine reports its own earnings, and the host cannot verify a RETURN. A modified client could forge points or keep goods. Written in `economy_sync.gd`'s header; for a security pass.
- **Story 053:** a failed HOST is still waited on at the cards until its own pick or timer (up to 20 s); run end leaves the card input hold on (by design, part C call 5). Both are for the down state.
- **Shift at the card open:** Shift pressed as a round opens starts its ability about 0.8 s before the block turns on (the cards appear after a 0.8 s beat, as in solo), and the ability stays active into the cards.
- **The slot machine prompt** keeps "950 PTS" beside the red IN USE.
- **The Waiting line** can be touched by the HUD's weapon-name banner after a pick, at window heights of about 800-1000 px only.
- **A teammate's pull** is drawn after its GRANT goes out; only bad data (a pool with no gun, already refused by `check_shared`) could leave it paid with no pull. A take after a broken-connection fallback close counts as a 0-point pull (a stray buy sound may play).
- **Left over:** `.scratch/p52b/roundtrip.gd` (gitignored scratch). Part B's own `rm` of it was denied, so it was not deleted (skipped: file_deletions).
- **p038's IRON HEART flake** above.

## Acceptance criteria

| # | Criterion | Evidence | Result |
|---|---|---|---|
| 1 | Points per player: hits and kills pay the shooter with their own heart bonus; each player starts with 500 and sees their own balance with the roll, pops and cash sound | p052 points (runs 3-6): 15 + 90 at ×1.5 to the client only, 500 → 605; the host's kill pays only the host; both HUDs settle on their own balance | Met |
| 2 | Buying is checked by the host; everyone hears the buy; the refuse feedback plays only for the buyer | p052 buy: ledger and wallet both take the price; the host plays the teammate feel; CANNOT_AFFORD and the 2 s timeout refuse on the client only | Met |
| 3 | The slot machine is one player at a time; everyone sees and hears it; the gun goes to the puller; luck helps every player | p052 slot; [client-teammate-at-slot-machine.png](story-052-economy-online/client-teammate-at-slot-machine.png) (IN USE, reels spinning) | Met |
| 4 | Doors are shared; two buys at once pay once | p052 door: 750 paid once, opened on both, spawn points added, late client caught up | Met |
| 5 | Cards online: own three cards, no pause; the wave waits for every pick or the 20 s timer; each screen shows who is choosing; solo keeps the pause | p052 cards (runs 5-6); [client-cards-waiting-r2.png](story-052-economy-online/client-cards-waiting-r2.png); p038 and p038b | Met |
| 6 | Solo is unchanged: the probes of 024-034 and 038 pass | p052r identical to the baseline (stand-in for the lost 024-034 probes); p038 passes apart from its pre-existing IRON HEART flake; p038b | Met (with the stand-in and the p038 note) |

## After story 053 (2026-12-15)

Story 053: CardSync does not unlock input while the local player is down or standing up, and a round that opens or closes during the 1 s rise leaves the input with whoever holds it. Still open: a failed host is waited on at the cards (CardSync drops failed clients only). p052's `door` late part calls the travel directly. All p052 scenarios pass on the 053 code. See [story-053-down-revive-run-end-and-travel-evidence.md](story-053-down-revive-run-end-and-travel-evidence.md).
