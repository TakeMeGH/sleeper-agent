# Story 071 regressions, 2026-12-18

All run on the working tree: the staged art merge plus the unstaged follow-up edits.

| Probe | Result | Last commit (6796e4e) |
|---|---|---|
| p071.gd (merge values) | 12 / 0 | - |
| p071_slot.gd (slot machine) | 79 / 0 | - |
| p071_marquee.gd (marquee glow) | 5 / 0 | - |
| p071_hud.gd 1280x720 / 1920x1080 | 70 / 0, 70 / 0 | - |
| p030 slot machine logic | 105 / 5 | 105 / 5 (same shotgun and SMG hit-list fails) |
| p031 slot feel and sound | 53 / 0 | - |
| p032 piercing | 19 / 8 | 19 / 8 (same fails) |
| p033 luck upgrades | 52 / 0 | - |
| p061 carpark (all) | 38 / 2 | 38 / 2 (same two BuyDoor path fails) |
| p069 rules / height / props | 15 / 0, 8 / 0, 1 / 0 | - |
| p070 carpark / classic | 50 / 0, 6 / 0 | - |
| p070_net (online debug panel) | 16 / 0 | - |
| p050 online solo / props / zones / time / late | 7, 32, 42, 32, 17 pass, 0 fail | - |
| p069_net online follow | 26 / 0 | - |
| p052 online slot pull | 31 / 0 | - |

The last-commit column was run in a plain copy of 6796e4e (git archive) in the session scratchpad: p030, p032 and p061 fail the same way there, so those fails predate this story.

## Online probes of stories 049, 051, 053 and 054 (restored from their evidence; driver `pnet_run_win.sh.txt`)

| Probe, scenario | Now | Last commit (6796e4e) |
|---|---|---|
| p049 shots | 9 / 2 | 9 / 2, the same two (where to stand, a clear 10 m line on this level) |
| p051 state | 28 / 0 | - |
| p051 pickups | 37 / 0 | - |
| p053 down | 44 / 4 / 1 inconclusive | 44 / 4 / 1, the same |
| p053 revive | 30 / 4 | 30 / 4, the same |
| p054 panel (host + 3 clients) | 95 / 5 | 94 / 6 |
| p054 messages | 37 / 15 | 37 / 15, the same |
| p054 tag | 12 / 0 | - |

The 053 and 054 fails come from running on Windows with Steam on: every instance takes the same Steam name ("TakeMe"),
so "TakeMe revived TakeMe" and the per-player messages cannot be told apart. These probes were written on Linux, where
the players are "Player 2", "Player 3".

p054 panel, the one check that differs: "a 24-character name is cut with an ellipsis" now fails because Jersey 10 is
narrower: 'MAXIMILIAN_WOLFGANG_HOME' is 176 px in a 280 px label (it was 313 px in a 267 px label), so there is nothing
to cut. The label keeps text_overrun_behavior 3, so a name that does overflow is still cut. The last commit's two extra
fails ("? left" on c2) did not repeat.

## Art push 2 (gankdroid's d0cd76b: the vending machine, the ammo box, the slot material), rerun 2026-12-18

| Probe | Now | Last commit (6796e4e) |
|---|---|---|
| p071_station_shot.gd (vending machine and crate, all three levels) | 28 / 0 | - |
| p071_slot.gd (slot machine, the two-surface cabinet, the unlit button flash) | 79 / 0 | - |
| p071_marquee.gd | 5 / 0 | - |
| p026 buy stations (canteen, plaza, tutorial) | 71 / 1 | 71 / 1, the same tutorial station-hint fail |
| p030 slot machine logic | 105 / 5 | 105 / 5, the same |
| p031 slot feel and sound | 53 / 0 | - |
| p033 luck upgrades | 52 / 0 | - |
| p061 carpark (all) | 38 / 2 | 38 / 2, the same two BuyDoor path fails |
| p052 online buy / solo / slot | 23 / 0, 10 / 0, 31 / 0 | - |

p026's first run on the new scene failed 8 more checks: it aims at each vending button's origin, and the first cut of
the scene left the buttons' origins on the floor (the artist's panels are modelled in machine space). The buttons now
sit on the centre of their panel's face, with the model and the zone moved back by the same amount; the rerun is the
71 / 1 above.

## The marquee name removed, the grade word centred (Abdul's request, 2026-12-18)

"SLOT MACHINE" is gone from the header band (`MarqueeLabel` removed; `WeaponBox.marquee_label` is now `marquee_glow`,
the glow panel). The pull's word moved from y 1.64 to the band's middle, 1.745.

| Probe | Now | Before this change |
|---|---|---|
| p071_grade_word.gd (new: no name, the word centred, each word fits; shots `slot-grade-word-*.png`) | 12 / 0 | - |
| p071_slot.gd (its marquee checks now check the glow panel and the word's place) | 79 / 0 | 79 / 0 |
| p071_marquee.gd (shots retaken: the band glows with no name) | 5 / 0 | 5 / 0 |
| p071_slot_shot.gd (the 20 `slot-*.png` retaken) | 20 shots | 20 shots |
| p030 slot machine logic | 105 / 5 | 105 / 5, the same |
| p031 slot feel and sound | 53 / 0 | 53 / 0 |
| p033 luck upgrades | 52 / 0 | 52 / 0 |

OVERDOSE at its jackpot scale (1.8) is 0.90 x 0.24 m on the 1.0 x 0.33 m band: it now stays inside the band. At the
old height (1.64) its bottom was at 1.52 m, 0.06 m below the band (1.58), onto the window's top frame.
