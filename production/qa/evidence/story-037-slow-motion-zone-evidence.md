# Story 037: Slow motion as a zone: a bubble of slow time instead of slowing the whole game — evidence

> **Story**: `production/epics/last-dose/story-037-slow-motion-zone.md`
> **Type**: Integration
> **Captured**: 2026-12-12 with Godot 4.7.2 (official Linux build), using Movie Maker at 1280x720 and 30 fps under xvfb with the Compatibility renderer. This is software GL in the cloud container, so the light differs from the Forward+ look of a Windows build, and the zone's shader has not been compiled under Forward+ here. All shots are in the canteen, with the zone placed at the player's feet at (0.2, 0, 9.5).
> **Built by**: dev-story then story-done, one story at a time as Abdul chose on 2026-12-12.
> **Status**: signed off by Abdul on 2026-12-13, after playing the round on Windows ("it looks good"); kept as built: the player's edge of about 3.3×, the tossed and dropped guns on normal time, and the placeholder whoomp.

## What changed for the player

- Shift in the slow zone (10–60 bpm) no longer slows the whole game. It places a sphere of slow time, 8 m in radius, at the player's feet. The sphere stays there for 7 s.
- Everything inside runs at 0.3× speed: enemies, grenades (yours too), blasted props, the items they drop, corpses, drops and explosions. Everything outside runs at full speed.
- **The player is never slowed.** Story 016's 0.7 is retired, so against slowed enemies the player's edge grows from about 2.3× to about 3.3×.
- The zone shows as a bubble: a glowing cyan edge and a faint blue tint, with no ring on the floor. A pulse and a falling "whoomp" play when it is placed. Story 013's grade and muffle are on while the player stands inside their own zone.

## Screenshots

| Shot | File | Scene |
|---|---|---|
| The zone placed: story 013's start flash and the sphere's pulse, the bubble growing from the feet (frame 13, 0.1 s after Shift) | [01-zone-placed-pulse.png](story-037-slow-motion-zone/01-zone-placed-pulse.png) | `src/run/game_slow_zone_inside.tscn` |
| From inside. Three melee enemies 3.6–4.1 m away walk at 1.05 m/s (own speed 3.50 m/s, ×0.30). The player's grenade, the dark dot above them, hangs at 10.5 m/s (own speed 35.0 m/s). The zone's wall shows as the curved band at 8 m, with the far end hazed beyond it (frame 39) | [02-inside-enemies-slowed-grenade-hanging.png](story-037-slow-motion-zone/02-inside-enemies-slowed-grenade-hanging.png) | same scene |
| From outside, 14 m from the centre. The bubble with its cyan rim and tint. Inside it, an enemy walks at 1.23 m/s (×0.30). The enemy in the left foreground, 11.3 m from the centre, walks at full speed, 3.50 m/s (frame 40) | [03-outside-bubble-slow-inside-full-speed-outside.png](story-037-slow-motion-zone/03-outside-bubble-slow-inside-full-speed-outside.png) | `src/run/game_slow_zone_outside.tscn` |
| Side-on at the edge: a grenade fired from outside has just crossed the edge. Its trail puffs run through the bubble's wall. It flew at 35.05 m/s outside and 10.52 m/s inside, its own speed 35.06 m/s unchanged, and it crossed at movie frame 31 (frame 34) | [04-grenade-slowed-after-crossing-edge.png](story-037-slow-motion-zone/04-grenade-slowed-after-crossing-edge.png) | `src/run/game_slow_zone_edge.tscn` |
| A blast 4.5 m from the centre throws two canteen tables. They turn slowly in the air: Prop10 at 2.96 m/s against 9.88 m/s unslowed (frame 50, 0.6 s after the blast) | [05-blasted-tables-tumbling-slowly-in-zone.png](story-037-slow-motion-zone/05-blasted-tables-tumbling-slowly-in-zone.png) | `src/run/game_slow_zone_table.tscn` |
| The same tables 2.6 s after the blast, still settling at 0.3×. Prop10 leans on the bench at the edge and tips over slowly (frame 110) | [06-tables-still-settling-slowly.png](story-037-slow-motion-zone/06-tables-still-settling-slowly.png) | same scene |

**Capture logs.** Each scene's log is `capture-<scene>.txt` in the same folder. Every 6 physics frames it logs each tracked body's world speed, its zone scale, its own-time speed (world ÷ scale, its unslowed speed) and its distance from the centre. The edge scene logs every frame around the crossing.

**Probe.** [probe.txt](story-037-slow-motion-zone/probe.txt) (`.scratch/probes/p037.gd`, `--fixed-fps 60`) passes 32 of 32, with 0 SCRIPT ERROR.

**Regressions.**
- [regression-039-probe.txt](story-037-slow-motion-zone/regression-039-probe.txt) (the props tumble): 65 pass, 2 NOTRUN (the frame-time checks, which need a window, as in story 039), 0 fail.
- [regression-040-probe.txt](story-037-slow-motion-zone/regression-040-probe.txt) (the enemy doors): 24 of 24.

**Stamp.** [stamp.txt](story-037-slow-motion-zone/stamp.txt).

## How it was built

- **One authority.** `TimeZones` (`src/time/time_zones.gd`) is a node in `game.tscn`, found by group (no autoload).
  - It holds the zones and answers `time_scale_at(position, exclude_owner)`: the slowest zone holding the position, else 1.0. The edge counts as inside.
  - The answer depends only on zones and positions, never on a camera, so a server can own it later.
  - It clears every zone on run end, on level change, and when the scene is freed on a restart.
- **Each world system scales its own step** by the answer at its own centre, latched once per frame:
  - **Velocity** stays in the object's own time units. `move_and_slide` gets `velocity × s` and divides it back afterwards, so crossing the edge changes the speed without a snap or lost velocity.
  - **Animations**: an `AnimationNodeTimeScale` at the root of each enemy's tree.
  - **Tweens**: `set_speed_scale`.
  - **Particles**: `speed_scale`.
- **Jolt bodies** (blasted props and the items they drop): `TimeZoneBody` multiplies velocity and spin by the zone's scale, gravity by the scale squared and damping by the scale, and undoes it on leaving. Below 0.01, the body is frozen with its velocity kept in its own units, because Jolt otherwise puts it to sleep and zeroes it. While slowed, a body never sleeps.
- **Sounds** from inside a zone are pitched down per voice (`TimeZoneVoices`), on the frame they start. The slot machine, buy stations and vending machines are exempt.
- **`Engine.time_scale`** is now written only by the kill hitstop.
- **The look** is `src/time/time_zone_look.tscn`. Its values live in `TimeZoneLookData` (`assets/data/player/time_zone_look.tres`). It draws in two passes:
  - the far wall, drawn first: the wall the player sees from inside;
  - the near skin with a fresnel rim: the bubble seen from outside.
  - Both sort under smoke and fire, so effects inside the zone are never tinted by which way the player faces.

## Review notes per criterion

This is the build's own review, from the stills, the capture logs and the probe.

1. **Shift places a zone** (probe S1, S2; shot 01). At 45 bpm, Shift placed one zone at the feet: radius 8.0, scale 0.30, owner the player. `Engine.time_scale` stayed 1.000. The zone does not follow: the outside scene walks the player 14 m away and the zone stays put (shot 03). The cooldown counts from the effect's end (W3).
2. **Inside, time runs at the zone's scale.**
   - **Enemies** (E1–E4): over the same 30 frames, an enemy inside moved 0.525 m and one outside moved 1.750 m (ratio 0.30). A fire-rate cooldown inside ran at 0.3×. The animation tree's `zone_scale` was 0.30. The death fall tilted 0.5° inside against 5.3° outside.
   - **Grenades** (G1).
   - **Props** (T1, F1, shot 05).
   - **Items dropped off tables** (R1, R2).
   - **Corpses** go through the same enemy step.
   - **Not probed line by line**: drops, the explosion and scorch fade, and blood and smoke particles. Their code scales its step the same way, and the smoke in shot 05 drifts slowly.
3. **Outside, full speed; `Engine.time_scale` untouched** (A4, S2; E1 outside 1.00×; shot 03, the outside enemy at 3.50 m/s).
4. **Crossing the edge.**
   - **Grenade** (G1, G2; shot 04). Step before 0.336 m, after 0.101 m (0.30×). The largest step was 0.336 m, so no snap. The velocity changed by 0.06 m/s at the edge, which is gravity only.
   - **Tumbling table** (T2): leaving gives back 9.57 m/s against 9.83 m/s expected (−2.7 %, damping).
   - **Frozen zone (scale 0)** (F1): the body stayed frozen for 2 s and left at 1.995 m/s against 2.005 m/s, with 11.99 rad/s of spin against 12.13.
5. **The caster is never slowed** (A3, P1–P3). The player walked 1.250 m in 15 frames with and without their own zone. PlayerTime is ×1.00. The own-zone flag that drives the dive hang and story 013's look is true.
6. **The caster's grenades slow too** (shot 02 log). The player's own grenade flew at ×0.30 inside and got its 34.7 m/s back on leaving.
7. **Global time runs at normal speed.**
   - Wave and spawn timers (`create_timer`, W1): a 0.5 s timer took 31 frames.
   - Heart rate (W2): 1.500 bpm in 0.5 s, as expected.
   - Cooldown (W3): real seconds.
   - The slot machine, buy stations and vending machines are exempt.
   - The audit of every system is in the story's Completion Notes.
8. **One authority, several zones** (A1, A2). Two overlapping zones take the slowest scale (0.10 of 0.3 and 0.1).
9. **Hitstop and reset.**
   - A hitstop froze the game at 0.050, then returned to 1.000 with the enemy inside back at ×0.30 (H1).
   - A level change, run end and restart each leave 0 zones and normal time (C1–C3).
   - The zone's look is freed with it (L2).
   - A grenade trail held by a frozen zone is freed 48 frames after the zone ends (F4).

**Engine check.** The godot-specialist review found 4 bugs and 8 risks, all fixed and covered by probe lines F1, R1, R2, F4, V1 and V2:
- tumbling props in a frozen zone lost their speed;
- items dropped from tumbling tables were slowed twice;
- a resting item kept slowed gravity after the zone;
- a negative `pow` in the shader;
- unit mix-ups in chain knocks, the trail, voice timing and sorting.

## Open for Abdul

- **Forward+ is unchecked.** The shader was compiled and seen only in Compatibility. On Windows (Forward+, d3d12), check the bubble looks like shots 02–04 and that the console shows no shader errors.
- **The place sound is a placeholder.** The story asked for "today's slow-motion start sound", but none existed, so a new falling "whoomp" was synthesised (`assets/audio/sfx/synth/sfx_time_zone_place.wav`, generator `.scratch/gen_zone_place.py`).
- **Sounds inside a zone are pitched down, not muffled per voice.** Godot's per-voice low-pass filter fades with distance and would not muffle near sounds. Story 013's bus muffle still applies while you stand in your own zone.
- **Kept on normal time**: the tossed gun and the gun dropped on death.
- **Your edge against slowed enemies grows to about 3.3×**, since the player's 0.7 is retired. This is a balance call to check in play.
- **Known gaps** (rare, cosmetic):
  - an enemy pushing a prop that sits across the edge is not converted between the two scales;
  - a grenade trail's life is not extended if a new zone covers it after its grenade blew;
  - items dropped from tables have no spin cap in data.

## Sign-off

The feel is the person's to judge. Stills and a probe cannot show motion, the pulse or the sound.

- [x] **The zone reads from inside and out.** The edge shows where things are slowed and where that stops (shots 02–04). Check on Windows (Forward+) too.
- [x] **Placing it has weight.** The pulse and the placeholder whoomp (shot 01) feel right, or the sound is replaced.
- [x] **Story 013's look and the sound inside.** The grade and muffle while you stand in your zone, and sounds from inside pitched down wherever you stand, feel right.
- [x] **Slowed things read as slowed from outside**, with the same motion only slower and nothing popping (shots 03 and 05, and in play).
- [x] **Decided: the player's edge** of about 3.3× against slowed enemies, and the tossed and dropped guns on normal time.

**Approved by**: Abdul **Date**: 2026-12-13
