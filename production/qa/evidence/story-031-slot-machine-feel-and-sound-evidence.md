# Story 031: Slot machine feel and sound — visual and feel evidence

> **Story**: `production/epics/last-dose/story-031-slot-machine-feel-and-sound.md`
> **Type**: Visual/Feel
> **Captured**: 2026-12-04, Godot 4.7.2, windowed 1280x720 (Movie Maker, `.scratch/capture.sh`), in the plaza, 2.8 m in front of the machine
> **Status**: signed off by the person, 2026-12-04. Built and reviewed by `/build-all-stories 30-34`.

## Screenshots

| Shot | File | Scene |
|---|---|---|
| The lever pulled during the hold | [01-lever-down.png](story-031-slot-machine-feel-and-sound/01-lever-down.png) | `src/run/game_cue_lever.tscn` |
| Mid-spin, bulbs chasing | [02-spin-bulbs.png](story-031-slot-machine-feel-and-sound/02-spin-bulbs.png) | `src/run/game_cue_spin.tscn` |
| The tease: red bulb pulse and the screen vignette | [03-tease.png](story-031-slot-machine-feel-and-sound/03-tease.png) | `src/run/game_cue_tease.tscn` |
| The count part-way: "ASSAULT RIFLE ×4" | [04-count.png](story-031-slot-machine-feel-and-sound/04-count.png) | `src/run/game_cue_count.tscn` |
| A line bar drawn through the top row | [05-line-bar.png](story-031-slot-machine-feel-and-sound/05-line-bar.png) | `src/run/game_cue_line.tscn` |
| The grade word "LINE" popping | [06-grade-word.png](story-031-slot-machine-feel-and-sound/06-grade-word.png) | `src/run/game_cue_grade.tscn` |
| A T5 LMG landing with the light burst | [07-t5-landing.png](story-031-slot-machine-feel-and-sound/07-t5-landing.png) | `src/run/game_cue_t5.tscn` |
| HUD upgrade: slot flash, pips filling | [08-hud-upgrade.png](story-031-slot-machine-feel-and-sound/08-hud-upgrade.png) | `src/run/game_hud_upgrade.tscn` |
| A plain pull: "PLAIN" over the reels, bulbs dimmed | [09-plain.png](story-031-slot-machine-feel-and-sound/09-plain.png) | `.scratch/cue_plain.tscn` (the grade scene with `want_grade = 0`) |

Probe: [probe.txt](story-031-slot-machine-feel-and-sound/probe.txt) (p031 53/53). Stamp: [stamp.txt](story-031-slot-machine-feel-and-sound/stamp.txt).

## Review notes per criterion

These are the build's own review, from the stills and the probe. Motion and sound cannot be seen in a still.

1. **The pull.** 01 shows the lever tipped toward the player during the hold. The snap-back, the ratchet and the cash sound are **feel**, not checked.
2. **The spin.** 02 shows the bulb ring on the frame around the reels, and the spinning icons dimmed as a blur. The chase motion, the tick per passing icon and the spin loop are **feel**. The probe checks every cue voice is on the SFX bus.
3. **The stops.** The left-to-right order and the bounce are **feel**. The clunk pitching up per reel, and brighter on a winner pair, is data in `slot_cues.tres`, not heard.
4. **The tease.**
   - 03 shows the screen vignette, light red at the edges, ending above the HUD bar; the red bulb pulse is hard to see, because the bulbs are small. Re-captured after the fix round (the vignette now binds once at setup and prewarms its shader).
   - The probe checks the tease fires only when the last reel can still complete a winner line.
   - The heartbeat thump and the release or snap are **feel**.
5. **The count cue.** 04 shows the counter "ASSAULT RIFLE ×4" between the marquee and the reels, the counted winner cells lit in the tier colour (blue), and the cursor on the next cell. The probe checks the count reaches `winner_count`. The rising tick is **feel**.
6. **The pattern cue.**
   - 05 shows a whitened bar through the three top-row cells, with the other cells dimmed; the bar reads, but modestly.
   - 06 shows "LINE" popping in gold.
   - The probe checks the drawn lines equal the evaluation's lines.
   - The chimes, the sting and the small shake are **feel**. The shake is wired through `GunFeel.add_external_shake`; no probe checks the wiring.
   - 09 shows a plain pull: "PLAIN" in grey over the reels and the bulbs dimmed. The dull clunk is **feel**.
   - 09 also shows the 030 playtest risk plainly: five rifles, three of them a full column, grade PLAIN, because columns are not lines.
7. **The landing.**
   - 07 shows the LMG rising with "LEGENDARY LMG · LINE" in orange, the floor in front lit orange by the burst, and the cabinet face glowing.
   - 08 shows the upgrade variant: slot 2 "2 RIFLE *" lit green, one pip in and the second still to come; the line rifle's spare reads 360 (180 × 2). Re-captured after the fix round, which made the flash fire on an upgrade (`grade_changed` now comes before the refill).
   - The tier stings growing with the tier are **feel**.
8. **The near miss.** In data (one icon short of tying, higher tier, two flickers). **Not captured**: no still shows it.
9. **The sound mix.**
   - Every cue voice is on the SFX bus (probe).
   - The pitch follows `Engine.time_scale`, which nothing in these files writes.
   - The idle loop ducks 14 dB during the cues and restores 1.2 s after the landing sting.
   - The positional sound and story 013's muffle are **feel**.
10. **Timing and data.**
    - The probe checks over 400 seeded pulls that the cues reach the offer within roll + 2 s, and a plain pull within roll + 1 s.
    - The reels now stop at 1.4 / 2.0 / 2.6 s, and the offer starts when the cues end.
    - Every value is in `slot_cues.tres`, `weapon_box.tres` and `gun_slots.tres`.

**For playtest:** everything marked **feel** above, plus:
- whether the bulbs are big enough to read the chase and the red pulse;
- whether the line bar is strong enough on light-coloured tiers;
- whether the cue lengths feel like a build-up or a wait.

## Sign-off

- [x] Approved: the pull, spin, stops, tease, count, lines, grade word and landing, by eye and ear in play (the person, 2026-12-04)
- [x] Approved: the placeholder sounds (`.scratch/gen_slot_sounds.py`), or a note on what to change (the person, 2026-12-04)

## Calls the build made, kept at sign-off

Each is a value the story and the brief did not set. The person signed off with all of them kept (2026-12-04); `/story-done` records them on the story.

- Reel stops at 1.4 / 2.0 / 2.6 s (was 027's roll), and the offer starts when the cues end: at most roll + 2 s, a plain pull at most roll + 1 s; the count and line steps shrink to fit (`weapon_box.tres`, `slot_cues_data.gd` `max_extra_seconds`, `plain_max_extra_seconds`)
- The lever: 70° pull, resistance curve power 1.7, follow spring 260/26, snap spring 520/8 (`slot_cues_data.gd`)
- The stops: overshoot 0.035, settle 0.28 s with 1.5 swings; clunk pitch 0.85 rising 0.15 per reel; a pair on the first two reels gives pitch 1.3 at full volume
- The tease: +1.0 s on the last reel, slowing over 1.1 s; a red bulb pulse (1.0, 0.1, 0.08) on a 0.75 s heartbeat thump at pitch 0.95; the screen vignette dark red, radii 0.55-1.3, at most 28 % opacity, on canvas layer 1; it gives way as story 014's heart-rate vignette grows
- The count: 0.09 s per cell, held 0.2 s, "{gun} ×{n}", tick pitch from 0.9 up 0.07 per icon, a white cursor at 35 %
- The near miss: a higher-tier icon one short of tying flickers twice in 0.26 s
- The lines: 0.34 s per line, a whitened bar 0.05 thick at 90 %, chime pitch from 1.0 up 0.12 per line
- The grade word: pops ×1.7 over 0.18 s, shown 0.5 s; grey PLAIN, green PAIR, gold LINE, pink JACKPOT; a plain pull dims the bulbs 0.5 s
- The shake: none on plain or pair, half on a line, full on a jackpot (0.25 s / 0.5 s), fading from 4 m to nothing at 12 m
- The bulbs: a ring of 26 around the reel window, warm white; the chase at 22 bulbs/s with a 6-bulb tail
- The landing: a light burst only from T5 (energy 14, 0.9 s); tier sting volumes 0.6 to 1.0 from T1 to T5
- The HUD upgrade: the slot flashes 0.9 s, pips fill one every 0.3 s (`gun_slots.tres`)
- The mix: 10 voices, 2 kept for stings; the idle loop ducks 14 dB and comes back 1.2 s after the landing; the spin loop fades out over 0.25 s; volumes and pitches as in `slot_cues_data.gd`
- The 16 placeholder sounds, made by `.scratch/gen_slot_sounds.py`
