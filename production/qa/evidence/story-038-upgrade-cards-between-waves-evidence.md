# Story 038: Upgrade cards between waves: pick one of three — evidence

> **Story**: `production/epics/last-dose/story-038-upgrade-cards-between-waves.md`
> **Type**: Integration
> **Captured**: 2026-12-12, Godot 4.7.2 (official Linux build), Movie Maker 1280x720 at 30 fps under xvfb with the Compatibility renderer. The cloud container renders in software GL, so the lighting is not the Forward+ look of a Windows build. The canteen; every offer follows a real cleared wave.
> **Built by**: `/build-all-stories 36-38` (autonomous run); decisions in `production/session-logs/decision-log.md`.
> **Status**: signed off by Abdul on 2026-12-13, after playing on Windows. The placeholder sounds are kept as they are.

## Screenshots

| Shot | File | Scene |
|---|---|---|
| Wave 1 cleared ("ENEMIES LEFT 0"), the beat before the offer, undimmed (frame 185) | [01-wave-cleared-beat.png](story-038-upgrade-cards-between-waves/01-wave-cleared-beat.png) | `src/run/game_upgrade_cards_offer.tscn` |
| The deal: the world dimmed, card 1 in place, card 2 rising in, card 3 not yet dealt (frame 203) | [02-cards-dealing-in.png](story-038-upgrade-cards-between-waves/02-cards-dealing-in.png) | same scene |
| Three cards after wave 1 under "CHOOSE ONE": Long Shift I, Hollow Points I, Bandolier I (frame 250) | [03-three-cards-after-wave.png](story-038-upgrade-cards-between-waves/03-three-cards-after-wave.png) | same scene |
| Card 2 hovered by a real mouse move: lifted, larger and lit; it clears the header (frame 262) | [04-card-hovered.png](story-038-upgrade-cards-between-waves/04-card-hovered.png) | `src/run/game_upgrade_cards_hover.tscn` |
| Cards at higher levels: SLOW BURN III (two owned pips and the new one), LONG SHIFT I, THICK SKIN II (frame 250) | [05-cards-at-level-ii-and-iii.png](story-038-upgrade-cards-between-waves/05-cards-at-level-ii-and-iii.png) | `src/run/game_upgrade_cards_level.tscn` |
| Key 2 pressed: the picked card pulses larger and brighter (frame 248) | [06-pick-pulse.png](story-038-upgrade-cards-between-waves/06-pick-pulse.png) | `src/run/game_upgrade_cards_pick.tscn` |
| The other two tilt away, fall and fade (frame 252) | [07-pick-others-fall-away.png](story-038-upgrade-cards-between-waves/07-pick-others-fall-away.png) | same scene |
| The offer after wave 3, the visit's last wave, with the exit still closed (frame 1120) | [08-offer-after-last-wave.png](story-038-upgrade-cards-between-waves/08-offer-after-last-wave.png) | `src/run/game_upgrade_cards_last_wave.tscn` |
| After the pick: "LEVEL CLEARED / EXIT OPEN: WALK INTO THE GREEN LIGHT", the exit lit green (frame 1156) | [09-exit-opens-after-pick.png](story-038-upgrade-cards-between-waves/09-exit-opens-after-pick.png) | same scene |
| All 14 icons side by side | [10-all-14-icons.png](story-038-upgrade-cards-between-waves/10-all-14-icons.png) | contact sheet of `assets/ui/upgrade_icons/` |

Probes:
- [probe.txt](story-038-upgrade-cards-between-waves/probe.txt): `.scratch/probes/p038.gd`, headless, re-run on the final code. 84 of 86 pass, 0 fail, 2 not run (the mouse mode, which a headless run cannot hold).
- [probe-followup.txt](story-038-upgrade-cards-between-waves/probe-followup.txt): `.scratch/probes/p038b.gd`, windowed under xvfb. 9 of 9 pass: the mouse mode, a real click, and a buy hold cut by the cards.

Stamp: [stamp.txt](story-038-upgrade-cards-between-waves/stamp.txt).

## Review notes per criterion

This is the build's own review, from the stills and the probe. A still cannot show motion or sound.

1. **The offer after every wave.**
   - In the probe, the next wave starts 5.004 s after the pick both times; from the clear it was 7.1 s. On the visit's last wave, the exit stays closed while the cards are up and opens after the pick.
   - 01 → 03 show the beat and then the cards after a real clear. 08 → 09 show the last wave's offer and then the exit opening.
2. **The run holds.**
   - The set-up was slow motion running, the heart rate at 8.78 with the pass-out countdown at 4.2 s, and a pickup with 19.76 s left. With the cards open for 2 real seconds, none of these moved, nor run time or a Shift cooldown. All moved again 0.6 s after the pick.
   - A coffee hold in progress ended when the cards opened, with no coffee spent and its progress kept.
   - The windowed follow-up probe:
     - The mouse is VISIBLE while the cards are up and CAPTURED again after the pick.
     - A buy hold at the coffee button was at 0.54 of its fill when the cards opened. It was cancelled with the key still held: nothing bought, and the points stayed at 1500 for the 2 s the cards were up.
     - A hold that ends during the 0.8 s beat, before the cards open, still buys. The run is not held during the beat.
3. **Picking.**
   - Keys 1, 2 and 3 pick their card. Escape, Q and 4 leave the offer open.
   - With two cards, key 3 does nothing.
   - After a pick the level rose and the tree is unpaused. The digit keys did not switch the weapon.
   - In the follow-up probe, a real left click at card 2's centre picked card 2 (Iron Heart, level 0 → 1). The other levels were unchanged, the tree was unpaused, and the click did not fire the pistol (magazine 12 → 12).
4. **What is offered.** Every draw gave three different cards: the same three twice with seed 7, and three distinct in 200 of 200 seeded draws, where all 14 appeared.
   - A level-3 card never appeared.
   - With 2 left, 2 cards showed; with none left, the draw was empty and a cleared wave gave no offer and no pause.
   - In an in-memory copy, a card with weight 0 never showed, and one with weight 10 showed 175 times in 200.
5. **Each card** shows its icon, its title with the level after the pick (03, 05: "SLOW BURN III", "THICK SKIN II"), its pips and one line with the numbers.
   - Slow Burn reads "Heart rate falls 1.5 bpm a second instead of 2."
   - Strong Brew and Deep Drag show "25 % faster" rather than absolute numbers, because the ramp is a curve.
   - The text fits at 1280×720.
6. **For the run.**
   - Hollow Points II on a rifle gives 24, 30, 36 and 48 damage at plain, pair, line and jackpot (Overdose).
   - Bandolier II stacks with the spare multiplier: 270, 405, 540, 675.
   - Slow Burn II and Iron Heart I still apply after travelling from the canteen to the plaza.
   - After a reload of the scene, every level is 0 and the values are back to base. The tree was paused before the reload and was not after it.
7. **Shared data.** 11 resources were compared at the end of the probe: the pool, heart rate, coffee, cigarette, Shift, dive, points, three guns and gun_slots. All equal their start values.
8. **The pool.** Each upgrade at levels 0-3 matches the story's numbers. 12 of the 14 were measured at the real reading site in the live game. Light Feet's walk speed and the viewmodel's raise factor were read through `RunUpgrades.apply_to`, because those sites have no public reader.
   - The pick-time grants: Deep Pockets gives +1 coffee and +1 cigarette per pick. Bandolier adds 45 spare to the held rifle and 12 to the shotgun per pick. The pistol's endless spare is unchanged.
   - Bounty: a melee kill pays 60, 72, 84, 96 at a calm rate, and 90, 108, 126, 144 with the heart bonus on top.
9. **Feel.**
   - 01 → 02 → 03: the beat, then the dim and the cards dealing in one by one.
   - 04: the hover lift and light.
   - 06 → 07: the pick pulse, and the others falling away.
   - The timing, the sounds (sting, tick, confirm) and "no lurch" on resume are **motion and sound**, not checked.
10. **Readable.** 03 and 05 read at 1280×720. 10 shows the 14 icons, all distinct. The pips show three states: owned (light steel), this pick (gold) and empty (dark).
11. **Scene-first.** `src/ui/upgrade_cards/upgrade_offer.tscn` holds the layout, `upgrade_card.tscn` is the item scene instanced per card, and `upgrade_pip.tscn` is a pip.
12. **Data.**
    - The pool, weights, maximum levels and per-level effects are in `assets/data/upgrades/`.
    - The beat (0.8 s), deal, dim, hover, pick timings, keys and sounds are in `assets/data/ui/upgrade_offer.tres`.
    - The code holds no gameplay literals.

## Open

- **Light Feet and the gun raise** were measured through `RunUpgrades.apply_to`, the call their sites make, not as a walking speed or a raise time in play.
- **Engine check** (godot-specialist): no wrong API. These were fixed in one round:
  - the spawner now starts the offer before announcing the cleared wave, so the exit can never open first;
  - the pause is kept until the offer leaves the tree;
  - the pick keys are `KEY_1`-`KEY_3`;
  - a misplaced doc comment in `gun.gd`;
  - the hovered card now clears the header.

  Not changed:
  - `RunUpgrades.apply_to` does a group lookup on every call, several times a frame;
  - a second `RunUpgrades` in the tree would take the grants;
  - audio and screen-effect nodes that run while paused (the heartbeat, music, the slow-motion filter on the SFX bus) were not checked during a pick;
  - the offer's class doc comment still says its own wave-cleared handler starts the hold.

  The new pause, tween, timer, mouse and input APIs are NOT SOURCEABLE in `docs/engine-reference/godot/`.
- **Exit-time output:** "ERROR: 3 resources still in use at exit" and an ObjectDB leak warning on every capture run; no source named.
- **Capture scenes** that clear a wave in `game.tscn` (older stories' too) now show an offer, which pauses them until a pick.
- **The sounds** are placeholder tones (`.scratch/gen_upgrade_sounds.py`). The icons are drawn by `.scratch/gen_upgrade_icons.py`.

## Sign-off

- [x] Approved: the offer's moment (beat, dim, cards dealing in with the sting), hover (lift, light, tick) and the pick (pulse, confirm sound, the others falling away, play resuming with no lurch), by eye and ear in play
- [x] Approved: the cards read at 1280×720 and the 14 icons are distinct and fit their upgrades
- [x] Approved: the placeholder sounds, or a note on what to change

**Approved by**: Abdul **Date**: 2026-12-13
