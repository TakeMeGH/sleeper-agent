# Story 030: The slot machine: gun tiers, the most icons win, lines boost the gun

> **Epic**: Last Dose
> **Status**: Complete
> **Layer**: N/A (minimal)
> **Type**: Integration
> **Estimate**: L
> **Manifest Version**: N/A (minimal — no control manifest)
> **Last Updated**: 2026-12-04

## Context

**GDD**: `design/game-brief.md`
**Requirement**: Brief MVP feature 31
*(Replaces the random roll of feature 28 / story 027. Reference: a fruit machine, with the mystery box of Call of Duty: Zombies in spirit. The look and sounds are Last Dose's own.)*

**ADR Governing Implementation**: N/A (minimal — no ADRs)
**ADR Decision Summary**: N/A (minimal — no ADRs)
**ADR Version**: N/A (minimal — no ADRs)

**Engine**: Godot 4.7 | **Risk**: HIGH
**Engine Notes**: none (no ADR engine-compatibility analysis at minimal)

**Control Manifest Rules (this layer)**: N/A (minimal — no control manifest)

---

## Acceptance Criteria

*From the brief's MVP list ("Slot machine…"):*

**Rules**

- [ ] The weapon box becomes a slot machine in the same spot in each level. Story 027's flow stays:
  - price 950, hold F to pull (story 026), one pull at a time;
  - world time (story 016), and it works during waves;
  - the 8 s offer, hold F to take, and an untaken gun is lost with no refund.
- [ ] The machine shows 9 icons: 3 reels × 3 rows. Every box gun can show (SMG, revolver, shotgun, assault rifle, marksman rifle, LMG); the pistol never does. Guns the player carries can show and can win.
- [ ] The guns have a tier list, in data. Each tier has a colour:

  | Tier | Guns | Colour |
  |---|---|---|
  | T1 Common | SMG, revolver | white |
  | T2 Uncommon | shotgun | green |
  | T3 Rare | assault rifle | blue |
  | T4 Epic | marksman rifle | purple |
  | T5 Legendary | LMG | orange |

  A pull first draws a tier from the machine's tier chances, then a gun within that tier by its weight. The tier chances follow story 033's level table; at level 0 they are 55 / 30 / 12 / 3 / 0 %, so T5 can never land at level 0.
- [ ] The gun with the most icons wins. Every grid shown makes this true: the winner always has more icons than any other gun, so there is never a tie.
- [ ] Five lines count: the 3 rows and the 2 diagonals, and only the winner's icons on them.
  - Two winner icons side by side on a line is a **pair**; all three is a **line**.
  - A pull's grade is its best: **plain** (no pair), **pair**, **line**, or **jackpot** (two or more lines; story 032).
  - A grid never shows a full line of any other gun.
- [ ] Grade chances are in data. At level 0 they are plain 50 %, pair 35 %, line 12 % and jackpot 3 %. Over many seeded pulls, the measured rates match them. Until story 032 lands, a jackpot counts as a line.
- [ ] Each grade boosts the won gun, with values in data:
  - pair: damage ×1.25 and spare ×1.5;
  - line: damage ×1.5 and spare ×2.

  "Spare" covers both the spare the gun arrives with and its max spare. The shotgun's boost applies to every pellet.
- [ ] A boost belongs to that one carried gun, not to its type. It lasts until the gun is tossed (story 025), and a tossed gun loses it. Story 026's crate fills up to the boosted max.
- [ ] Winning a gun the player already carries changes no slot. It fills that gun's magazine and spare, and the gun's grade becomes the pulled grade if that is higher, never lower. The take prompt reads "UPGRADE <GUN>", and taking it switches to that gun.
- [ ] The pull uses the injected random source: a fixed seed gives the same grids, and a real run seeds it fresh. The first time the machine is in reach, story 023's box hint explains it: "Hold {Interact} to pull: most icons wins, lines boost it".

**Feel (the base; story 031 builds the full feel)**

- [ ] A slot machine cabinet replaces the box model and keeps its light column and idle loop.
  - The reels show gun icons that can be read from 3–4 m away; they spin, then stop on the grid.
  - The won gun rises in its tier colour with its tier, name and grade (for example "EPIC MARKSMAN RIFLE · LINE"), as story 027's offer did.
  - The HUD slot shows a carried gun's tier colour and its grade: one pip for a pair, two for a line.
- [ ] Every value is in data: tiers and colours, gun weights, grade chances and boosts, the grid and line layout, and the prompt and hint text.

---

## Implementation Notes

- Keep `WeaponBox` (the class and its files) and its `BuyStation` states. Only the player-facing name changes, to "slot machine". Replace the roll's draw and the cycling gun models with the reels.
- **Decide the outcome first, then build a grid that shows it.** Draw the tier, then the gun, then the grade. Then compose a 9-icon grid that reads as exactly that result:
  - the winner has strictly the most icons;
  - the grid holds exactly the grade's lines;
  - no other gun has a full line.

  This keeps the rates set in data instead of emerging from reel strips. Put it in a small plain class (for example `slot_pull.gd`), so a probe can check the seeded rates and the grid rules without a scene.
- `WeaponBoxPool` no longer excludes carried guns. The "NOTHING LEFT TO ROLL" refusal becomes unreachable; keep it anyway. A tier replaces `WeaponBoxEntry.rarity`.
- Store the grade on the `Gun` instance, never on the shared `GunData` resource. `gun.gd` `_fire_ray` reads `data.damage` today, so route damage and max spare through the instance.
  - `WeaponHolder.give_gun` takes the grade.
  - `fill_spare_in_hand` and `add_general_ammo` use the boosted max.
- Read tier and grade chances through one accessor indexed by the run's upgrade levels. Only level 0 exists here; story 033 adds the other levels.
- No icon art exists. Use placeholder silhouettes: either render each world model to a texture once, or draw them in Aseprite (`/dev-story` picks one). Build the reels as scrolling strips (UV offset or pooled quads), never as nodes created per step.
- Only one class writes `Engine.time_scale` (stories 006, 011, 016). The machine never writes it.

---

## Out of Scope

- Story 031: the full feel and sound (the lever, spin, stops, tease, count cue, pattern cue and stings).
- Story 032: the jackpot and the Overdose upgrade.
- Story 033: the Tier Luck and Line Luck upgrades and their level tables.
- Story 034: Max Ammo and the end of enemy ammo drops.
- More guns per tier.

---

## Files

- `src/economy/slot_pull.gd`
- `src/economy/slot_result.gd`
- `src/economy/slot_evaluation.gd`
- `src/economy/gun_tier.gd`
- `src/economy/slot_chance_row.gd`
- `src/economy/slot_reels.gd`
- `src/economy/weapon_box.gd`
- `src/economy/weapon_box_data.gd`
- `src/economy/weapon_box_entry.gd`
- `src/economy/weapon_box_pool.gd`
- `src/economy/weapon_box.tscn`
- `src/economy/ammo_crate.gd`
- `src/weapons/gun.gd`
- `src/weapons/weapon_holder.gd`
- `src/weapons/gun_slots_data.gd`
- `src/ui/hud/hud.gd`
- `src/run/box_capture.gd`
- `src/run/slot_capture.gd`
- `src/run/game_slot_idle.tscn`
- `src/run/game_slot_spin.tscn`
- `src/run/game_slot_plain.tscn`
- `src/run/game_slot_pair.tscn`
- `src/run/game_slot_line.tscn`
- `src/run/game_slot_upgrade.tscn`
- `src/run/game_slot_hud.tscn`
- `assets/data/economy/weapon_box.tres`
- `assets/data/weapons/gun_slots.tres`
- `assets/data/tutorial/tutorial.tres`
- `.scratch/probes/p030.gd`, `.scratch/probes/p027.gd` (probes, not game code)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

---

## Test Evidence

**Story Type**: Integration
**Required evidence**: tests are waived at `qa.level` minimal (advisory). The machine, its grids and the take are player-observable, so retained screenshots are still required in `production/qa/evidence/story-030-slot-machine/`: the machine idle, mid-spin, a plain, a pair and a line result, an "UPGRADE" take prompt, and the HUD grade pips.

**Status**: [x] Created — `production/qa/evidence/story-030-slot-machine/` (8 screenshots, probe.txt 110/110, stamp.txt); tests waived

---

## Dependencies

- Depends on: `story-025-three-gun-slots.md`, `story-026-buy-stations.md`, `story-027-weapon-box.md`, `story-028-new-guns.md` (same folder)
- Unlocks: `story-031-slot-machine-feel-and-sound.md`, `story-032-overdose-jackpot.md`, `story-033-slot-machine-luck-upgrades.md` (same folder)

## Calls beyond the design

- 3 reels × 3 rows; 5 lines (3 rows + 2 diagonals); only the winner's lines count · chosen by the user 2026-12-03
- Carried guns can show and win; winning one refills it and keeps the higher grade · chosen by the user 2026-12-03
- Five fixed gun tiers, one tier per gun · chosen by the user 2026-12-03
- Tier order (SMG and revolver T1, shotgun T2, assault rifle T3, marksman rifle T4, LMG T5) and the colours white / green / blue / purple / orange · chosen 2026-12-03 (story creation), tune in playtest
- Grade chances at level 0: 50 / 35 / 12 / 3 %. Boosts: pair ×1.25 damage, ×1.5 spare; line ×1.5 damage, ×2 spare · chosen 2026-12-03 (story creation), tune in playtest
- The winner always has strictly the most icons (no ties shown), and no other gun's full line is ever shown · chosen 2026-12-03 (story creation)
- The code keeps the `WeaponBox` names; only the player-facing name changes · chosen 2026-12-03 (story creation)
- **Where the tier lives:**
  - A gun's tier is set only in `WeaponBoxEntry.tier`.
  - The tier rows (name, colour, sting volume, sting clip) are `GunTier` resources in `weapon_box.tres`.
  - `WeaponBoxData.get_tier_of(gun_id)` returns −1 for the pistol.
  - The HUD reads the tiers through `GunSlotsData.tier_source`.

  (`weapon_box_entry.gd`, `gun_tier.gd`, `weapon_box_data.gd`, `gun_slots_data.gd`) · kept 2026-12-04
- **Grades and boosts:**
  - The grade enum is `Gun.Grade` (PLAIN, PAIR, LINE, JACKPOT).
  - The boost tables are in `gun_slots.tres`: damage [1, 1.25, 1.5, 1.5], spare [1, 1.5, 2, 2]. A jackpot uses the line's values until story 032.
  - The arrival spare and the max spare are both rounded up and capped at the boosted max.

  (`gun.gd`, `gun_slots_data.gd`) · kept 2026-12-04
- **The pull and the grid:**
  - Chance rows are `SlotChanceRow` fractions, one row per level, clamped to the last row; a row that does not sum to 1 is warned about once.
  - A 0 % tier, or a tier with no gun in it, is skipped and the rest renormalised.
  - Winner icon counts per grade: plain 3/4/5 at weights 6/3/1, pair and line 3/4/5 at 5/3/2, jackpot 5/6/7 at 6/3/1.
  - The grid gets 200 tries, then falls back to a fixed construction.

  (`slot_pull.gd`, `slot_chance_row.gd`, `weapon_box.tres`) · kept 2026-12-04
- **Upgrading a carried gun:** `upgrade_gun` refills it to the max of the resulting grade, raises the grade only if the new one is higher, switches to the gun, and emits `grade_changed` only on a rise (`weapon_holder.gd`) · kept 2026-12-04
- **The pull's lifetime:** it is decided at the buy; `get_result()` is readable from the buy until the machine is idle again; a failed pull closes with no refund (`weapon_box.gd`) · kept 2026-12-04
- **Tier looks:**
  - Colours: white (1,1,1), green (0.25,0.85,0.35), blue (0.25,0.55,1), purple (0.7,0.35,0.95), orange (1,0.55,0.1).
  - Sting volumes 0.7 / 0.8 / 0.85 / 0.95 / 1.0. T1 uses the common sting; T2–T5 use the rare one.

  (`weapon_box.tres`) · kept 2026-12-04
- **The cabinet:**
  - A red body 1.0 × 1.7 × 0.7 m with a black reel window on the front.
  - A gold tray, and a gold "SLOT MACHINE" marquee on top.
  - A static lever on the +X side, with no collision; the knob sticks out about 0.18 m past the footprint.
  - The NavCarve height rises from 1.5 to 1.9 m, and the light sits in front of the cabinet.
  - The lid is removed.

  (`weapon_box.tscn`) · kept 2026-12-04
- **Reel icons:** each pool gun's world model is rendered once through a SubViewport into a static shared cache, as a white unshaded silhouette on a plate in its tier colour. Rendering is skipped in headless runs. The SMG model is turned −40° so it reads (`slot_reels.gd`, `weapon_box.tres`) · kept 2026-12-04
- **The reel spin:**
  - Icons swap every 0.07 s; the reels stop at 2.0 / 2.9 / 3.7 s, with a tick on each stop.
  - Cell brightness: idle 0.7, spin 0.85, winner 1.0, loser 0.25. Plate alpha: 0.22, winner 0.7, loser 0.08.

  (`slot_reels.gd`, `weapon_box.tres`) · kept 2026-12-04
- **The offer:**
  - The gun floats at 2.4 m and sinks to 1.2 m; it and its label appear at landing.
  - Tier tint: alpha 0.3 on the gun, 0.12 on the light column. The column material is duplicated per machine.

  (`weapon_box.gd`, `weapon_box.tres`) · kept 2026-12-04
- **Texts:**
  - Offer label: "{tier} {gun}", plus " · {grade}" from a pair up (PAIR / LINE / JACKPOT).
  - The machine is named "SLOT MACHINE".
  - Prompts: "UPGRADE {gun}" and "Hold to upgrade your gun".
  - The box hint now reads "Hold {Interact} to pull: most icons wins, lines boost it", edited in place in `tutorial.tres`.

  (`weapon_box_data.gd`, `weapon_box.tres`, `tutorial.tres`) · kept 2026-12-04
- **HUD:**
  - A slot's name shows its tier colour, at 0.75 brightness when the slot is not active.
  - Grade pips are "*" for a pair and "**" for a line or jackpot. The pistol gets neither.

  (`gun_slots_data.gd`, `gun_slots.tres`, `hud.gd`) · kept 2026-12-04

## Completion Notes

- **Completed**: 2026-12-04, built and closed by `/build-all-stories 30-34`. Every ask was decided autonomously; see the decision log.
- **Criteria**: 12/12 checked.
  - **Covered by probe p030 (110/110, `probe.txt`):**
    - 950 to pull, one pull at a time, the 8 s offer, the take, and an untaken gun lost;
    - 9 icons from the box guns, never the pistol; carried guns can show and win;
    - tier then gun: over 20,000 seeded pulls at level 0, tiers measured 54.9 / 30.0 / 12.1 / 2.9 / 0.0 % and the LMG never landed;
    - grades measured 49.8 / 35.2 / 12.0 / 3.1 %;
    - every grid checked by a separate reader: the winner strictly the most icons, no other gun's full line, the grade matching;
    - the pair and line boosts, including every shotgun pellet; no leak to GunData or to a second gun; a tossed gun loses its boost; the crate, `fill_spare_in_hand` and `add_general_ammo` stop at the boosted max;
    - winning a carried gun: no slot change, refilled, the grade only rises;
    - a fixed seed gives the same results;
    - the machine end to end in the canteen and the plaza, with the UPGRADE prompt.
  - **Seen on screen:**
    - `01-idle`: the cabinet, the tier plates and the light column;
    - `02-spin`: the left reel stopped, the others spinning;
    - `03-plain`: "UNCOMMON SHOTGUN", 5 shotguns and no pair on a line;
    - `04-pair`: "EPIC MARKSMAN RIFLE · PAIR";
    - `05-line`: "EPIC MARKSMAN RIFLE · LINE", with the bottom row full;
    - `06-upgrade-prompt`: "UPGRADE MARKSMAN RIFLE / Hold to upgrade your gun";
    - `07-hud-pips`: "RIFLE *" in blue and "MARKSMAN **" in purple;
    - `08-hint`: "Hold F to pull: most icons wins, lines boost it".
  - **By design, not seen in play:** that it works during waves and runs on world time. It uses the scaled `_process` delta, as story 027 did, and never writes `Engine.time_scale`.
- **Deviations** (advisory):
  - **Files outside the planned list:**
    - `ammo_crate.gd` (the boosted max);
    - `gun_slots_data.gd` and `gun_slots.tres` (the boost tables and HUD tiers);
    - `box_capture.gd` (story 027's driver still parses);
    - the new class files `slot_result`, `slot_evaluation`, `gun_tier` and `slot_chance_row`;
    - `slot_capture.gd` and 7 capture scenes;
    - the probes p030 and p027. Story 030 deliberately supersedes p027's rules on carried guns and `rarity`: those assertions were converted, not deleted.
  - **A jackpot reads "· JACKPOT"** on the offer label while it gives a line's boost and two pips. Story 032 makes it Overdose.
  - **The HUD slot name shrinks** to fit ("3 MARKSMAN **" is small but readable). This was already how long names fit; the pips add width.
  - **Columns are not lines, by design**, so a vertical run of three icons does not count. Watch in playtest whether players read columns as lines.
  - **`.scratch/box_cap_gun.gd`** (a loose story 028 scratch driver, not a probe) still calls the removed `WeaponBoxPool.draw` and will not run.
- **Engine check** (godot-specialist): nothing breaks a criterion; all items are advisory.
  - Carried into story 031, which rewrites the reels:
    - D3: a stopped reel can redraw as spinning when the icons finish rendering mid-spin;
    - D4: a reel stop time at or past `roll_seconds` would never settle;
    - D7: the reels spin weight-0 guns;
    - per-frame material writes in `_set_cell`.
  - Carried into story 032: D6, the `ceili` float rounding on tuned multipliers.
  - Carried into story 033:
    - D1/D2: no data validation for pool size and grade arrays, and an unvalidated fallback grid on a pool under 6 guns;
    - D8: `_build_column` has no null guard.
  - Open:
    - the typed `Dictionary[...]` for `_icon_cache` and `_models`;
    - the dead `is_instance_valid(self)` after an await in `slot_reels.gd:191`;
    - a mid-line tab continuation in `weapon_box_data.gd:170`;
    - `.tres` `ext_resource` entries without `uid=`;
    - `gun_slots.tres` now pulls in `weapon_box.tres` and its models wherever the slot data loads.
- **Test Evidence**:
  - Tests waived at `qa.level` minimal.
  - Probe `production/qa/evidence/story-030-slot-machine/probe.txt`: 110/110.
  - Regressions: p024 108/108, p025 41/41, p026 70/72 (the two known canteen hold checks), p027 51/51, p028 41/41.
  - Parse check: exit 0 on every changed script.
  - Captures 01–08 and `stamp.txt` (every file UNCHANGED since capture).
- **Run result**: OBSERVED. In the plaza: the cabinet idle and mid-spin; plain, pair and line results with the gun risen and labelled in its tier colour; the UPGRADE prompt; the HUD tier colours and pips; and the tutorial hint (`production/qa/evidence/story-030-slot-machine/`).
- **Reviewed by**: self, no independent review (engine check by godot-specialist)
- **Committed**: no (`--commit` not given)
