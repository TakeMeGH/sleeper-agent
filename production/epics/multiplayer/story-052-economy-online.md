# Story 052: The economy online: points, buy stations, slot machine, doors and cards

> **Epic**: Multiplayer
> **Status**: Complete
> **Layer**: N/A (minimal)
> **Type**: Integration
> **Estimate**: L
> **Manifest Version**: N/A (minimal — no control manifest)
> **Last Updated**: 2026-12-14

## Context

**GDD**: `design/game-brief.md`
**Requirement**: Brief MVP feature 43 "Online co-op"; multiplayer epic item 9.

**Why**: Points, buying and the slot machine are the run's choices (stories 024-034). In co-op, each player must spend their own points, and shared things (doors, the machine) must not be bought twice. Today the upgrade cards (story 038) pause the whole tree, which cannot happen for one player online.

**ADR Governing Implementation**: N/A (minimal — no ADRs)
**ADR Decision Summary**: N/A (minimal — no ADRs)
**ADR Version**: N/A (minimal — no ADRs)

**Engine**: Godot 4.7 | **Risk**: HIGH (4.7 timeline row in `docs/engine-reference/godot/VERSION.md`)
**Engine Notes**: The server-validated request pattern in `docs/engine-reference/godot/modules/networking.md` is how every buy is checked.

**Control Manifest Rules (this layer)**: N/A (minimal — no control manifest)

---

## Acceptance Criteria

- [x] **Points per player** (D5).
  - Hits and kills pay the shooter, with the shooter's own heart bonus (×1.5, ×2).
  - Each player starts with 500, and their HUD shows their own balance with the roll, pops and cash sound.
- [x] **Buying is checked by the host.**
  - Holding F at the ammo crate or the vending machine asks the host. The host checks the buyer's points, takes them, and gives the buyer the ammo or substances.
  - Everyone hears the buy, and the refuse feedback plays only for the buyer.
- [x] **The slot machine is one player at a time** (D10).
  - A second player trying it sees "in use".
  - Everyone sees the lever, the reels, the count, the lines and the win, and hears its sounds.
  - The gun goes to the player who pulled.
  - Tier Luck and Line Luck are bought for the machine and help every player.
- [x] **Doors are shared** (D5): one player pays, and the door opens for everyone, with its new spawn points. Two players buying at once pay once.
- [x] **Upgrade cards online** (D8).
  - Each player gets their own three cards when a wave is cleared, and the game does not pause.
  - The next wave waits until every player has picked, or until the timer (data, 20 s) picks at random for anyone left.
  - Each screen shows who is still choosing.
  - Solo keeps today's pause.
- [x] **Solo is unchanged.** The probes of stories 024-034 and 038 pass.

---

## Implementation Notes

- `points_earner.gd`, `buy_station.gd`, `vending_machine.gd`, `weapon_box.gd`/the slot machine, `buy_door.gd` and `upgrade_offer.gd` each split into a request (the buyer's machine) and a decision (the host).
- `upgrade_offer.gd` pauses the tree today (`_paused_tree.paused = true`). Online it shows the cards over a running game and blocks only the chooser's input.

---

## Out of Scope

- Sharing or giving points to a teammate.
- New items to buy.

---

## Files

- **New:**
  - `src/net/economy_sync.gd` (+ `.uid`): EconomySync (0x42). EARN, BUY, GRANT, REFUSED, RETURN, OPEN. Each wallet stays on its machine; the host keeps a ledger per player from reported totals and checks `min(ledger, balance seen) >= price`; personal grants can be given back once, shared grants (doors) are final; the 2 s timeout; the late client's door catch-up.
  - `src/net/economy_sync_data.gd` (+ `.uid`), `assets/data/net/economy_sync.tres`: its numbers (EARN interval, request timeout, rate limit, max price, returnable count).
  - `src/net/slot_sync.gd` (+ `.uid`): SlotSync (0x4D). START, CLOSE, LEVEL, BUSY. The host draws and plays each pull; clients rebuild it from the grid and replay it; IN USE for everyone but the puller; luck levels raised on every machine; the late client's catch-up.
  - `src/net/slot_sync_data.gd` (+ `.uid`), `assets/data/net/slot_sync.tres`: its numbers (lead cap, take grace, fallback close, teammate point height).
  - `src/net/card_sync.gd` (+ `.uid`): CardSync (0x43). OPEN, PICKED, STATUS, CLOSE. A round per cleared wave for the host and every loaded client, no pause, the chooser's input held, the heart held while the cards are up, the 20 s timer and 1 s grace, a failed or leaving player dropped at once, travel and run end cancel.
  - `src/net/card_sync_data.gd` (+ `.uid`), `assets/data/net/card_sync.tres`: its numbers (timer, grace, max pick seconds, blocked actions).
- **Changed:**
  - `src/economy/buy_station.gd`: `buy()` goes through `apply_grant`; the online API (`is_host_checked`, `request_buy` routing, `check_shared`, `add_host_check`, `show_teammate_buy`, `is_shared`, `needs_catch_up`, `restore_from_host`); `Refusal.IN_USE` appended.
  - `src/economy/buy_station_data.gd`: `refuse_in_use_text` ("IN USE").
  - `src/economy/ammo_crate.gd`, `src/economy/vending_button.gd`: host-checked online.
  - `src/economy/vending_machine.gd`: a teammate's buy presses the button and drops the item here too.
  - `src/economy/weapon_box.gd`: the solo take and roll start split into `_take` and `_begin_roll`; the online section (the host draws the pull before taking points, take vs pull by state, `get_last_grant_kind`, a warning on a price of 0 or less).
  - `src/economy/slot_upgrade_button.gd`: Tier Luck and Line Luck host-checked and shared online.
  - `src/levels/buy_door.gd`: host-checked and shared; a teammate's buy opens it animated; a late client's catch-up opens it without the animation.
  - `src/player/interactor.gd`: online, a full hold on a host-checked station asks the host; the ring stays full while waiting; the host's refusal stays on the prompt.
  - `src/ui/upgrade_cards/upgrade_offer.gd`, `upgrade_offer_data.gd`: the online round (no pause, the Waiting line, the local pick reported, the timer pick, NONE when blocked); solo keeps the pause.
  - `src/ui/upgrade_cards/upgrade_offer.tscn`: the `%Waiting` label, above the title.
  - `src/run/player_roster.gd`: creates CardSync, EconomySync and SlotSync online, after PickupSync.
- **Not changed, though the story listed them:** `points_earner.gd`, `src/economy/*` cues, `door_area.gd`, `src/upgrades/*`, `src/waves/*`. Points already pay the shooter on the shooter's machine (story 049's relay), and the wave spawner already waits on the offer's `released`.

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

---

## Test Evidence

**Story Type**: Integration
**Required evidence**: tests waived at `qa.level` minimal (advisory). Required, in `production/qa/evidence/story-052-economy-online/`:
- retained screenshots from a client: a teammate at the slot machine with the reels spinning; the cards open with "waiting for 1 player";
- a probe log over ENet:
  - points paid to the right player;
  - a double door buy paid once;
  - the slot machine refused while in use;
  - the wave waiting for picks and the timer;
- the solo regression probes.

**Status**: [x] Created: `production/qa/evidence/story-052-economy-online-evidence.md` and `production/qa/evidence/story-052-economy-online/`

---

## Dependencies

- Depends on: `story-049-shooting-online.md`, `story-051-own-heart-kit-and-pickups.md` (same folder)

## Decisions this story needs (confirmed by Abdul 2026-12-13: "keep all")

- D5 (points per player, shared doors), D8 (cards without a pause), D10 (one player at the slot machine)

## Completion Notes
**Completed**: 2026-12-14
**Criteria**: 6/6 passing
**Deviations**: none against the criteria. Advisory:
- **The solo probes of stories 024-034 were lost with earlier sessions.** `p052r` stands in for them, with 61 checks written from their logs, and matches a baseline taken on the code before 052 line for line. Max Ammo (034) is covered by story 051's `p051r`.
- **p038's IRON HEART flake:** "4 resume: the danger countdown runs again" fails when section 4's random card is IRON HEART, which adds 1.0 s to the countdown it reads (4.55 = 3.55 + 1.00). It failed 2 of 3 times on the fixed code and passed 4 of 4 on the pre-052 copy, which drew other cards. The final suite passed 84/0. p038 is not changed.
- **Shooting with the cards up is inconclusive headless:** the weapon fires only while the mouse is captured, which headless never does. Moving and buying are proven locked; firing is locked by code (`set_input_locked`).
- **Story 047's `r` drop timing** failed 2 checks in the final suite (8.02 and 8.00 s against 8.0 s), as at story 051's close. Story 049 left drop detection open (skipped: scope_changes).
- **Trust:** each machine reports its own earnings and the host cannot verify a RETURN (engine check F4). Written in `economy_sync.gd`'s header; for a security pass.
- **For story 053:** a failed host is still waited on at the cards (up to 20 s); at run end the card input hold stays on.
- **Files the story listed but did not need:** `points_earner.gd`, the slot cues, `door_area.gd`, `src/upgrades/*`, `src/waves/*`. The Files section says what changed instead.
**Test Evidence**: Integration; tests waived at qa.level minimal. Run: OBSERVED. Files: `production/qa/evidence/story-052-economy-online/` (client screenshots of the slot machine in use and the cards with the Waiting line, before and after the layout fix; the p052 ENet probe runs 1-6; the p052r solo stand-in and its baseline; the final suite) and `production/qa/evidence/story-052-economy-online-evidence.md`.
**Reviewed by**: self, no independent review (solo mode; QL-TEST-COVERAGE and LP-CODE-REVIEW skipped). Engine check by godot-gdscript-specialist; its 2 must-fix items and the cheap risks fixed.

## Calls beyond the design
- **The ledger:** wallets stay on each machine; the host keeps a ledger from reported totals and grants when `min(ledger, balance seen) >= price` (`src/net/economy_sync.gd`). · kept 2026-12-14
- **Request timeout:** a buy with no answer after 2 s is refused UNAVAILABLE with nothing taken; a late personal grant is given back once, a late shared grant (a door) is still paid (`assets/data/net/economy_sync.tres`). · kept 2026-12-14
- **The refusal stays on the prompt** until the player looks away or presses again (`src/player/interactor.gd`). · kept 2026-12-14
- **IN USE:** a new refusal, "IN USE", for the slot machine while another player's pull rolls or offers; a pull asked during an offer is refused UNAVAILABLE (`src/economy/buy_station.gd`, `buy_station_data.gd`). · kept 2026-12-14
- **The take is a free buy** through EconomySync, not a SlotSync packet; an untaken offer closes 0.3 s after the host's timer, and clients close on their own after 2 s as a fallback (`src/net/slot_sync.gd`). · kept 2026-12-14
- **Client replay lead:** a client starts a pull ahead by half the round trip, at most 0.25 s (`assets/data/net/slot_sync.tres`). · kept 2026-12-14
- **A late client** does not replay a running pull; it marks the machine in use until CLOSE (`src/net/slot_sync.gd`). · kept 2026-12-14
- **Card round grace:** after the 20 s timer, 1.0 s for late timer picks; a failed client is dropped at once; a failed host keeps the round until its own pick or timer (`src/net/card_sync.gd`). · kept 2026-12-14
- **Input during the cards:** move, look, dive, fire, weapon keys and buy are locked; Shift and the dose keys are released every frame (`assets/data/net/card_sync.tres` `blocked_actions`). A Shift pressed as the round opens can start before the block, 0.8 s before the cards appear. · kept 2026-12-14
- **The heart held during the cards** online, let go when they close; a failed heart is not held (`src/net/card_sync.gd`). · kept 2026-12-14
- **The Waiting line** above CHOOSE ONE, leaving out the player's own name; it stays after the local pick until the round closes (`src/ui/upgrade_cards/upgrade_offer.tscn`). · kept 2026-12-14
- **The slot machine prompt** keeps the price beside IN USE (`src/economy/weapon_box.gd`). · kept 2026-12-14
- **Host's own failed buy is refunded;** a shared grant the buyer cannot apply still opens the station there (`src/net/economy_sync.gd`). · kept 2026-12-14
