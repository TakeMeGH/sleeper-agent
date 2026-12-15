# Story 039: Blasted props tumble with real physics, and railings can fall off the balcony — evidence

> **Story**: `production/epics/last-dose/story-039-blasted-props-tumble.md`
> **Type**: Integration
> **Captured**: 2026-12-12, Godot 4.7.2 (official Linux build, Jolt), Movie Maker 1280x720 at 30 fps under xvfb with the Compatibility renderer. This is software GL in the cloud container, so lighting and fog are not the Forward+ look of a Windows build. The shots cover the canteen, the plaza's 8.4 m west balcony and the floor below it.
> **Built by**: dev-story then story-done, run one story at a time as Abdul chose on 2026-12-12 ("write stories, then build").
> **Status**: signed off by Abdul on 2026-12-13, after playing the round on Windows ("it looks good").

## Screenshots

| Shot | File | Scene |
|---|---|---|
| Canteen: two tables in the air, mid-flip, beside the fireball (frame 43, 0.3 s after the blast) | [01-canteen-tables-mid-flip.png](story-039-blasted-props-tumble/01-canteen-tables-mid-flip.png) | `src/run/game_props_tumble_canteen_flip.tscn` |
| Canteen: the same blast at rest (frame 97). The left table lies on its side; the right one landed upside down on a neighbouring table | [02-canteen-tables-at-rest.png](story-039-blasted-props-tumble/02-canteen-tables-at-rest.png) | `src/run/game_props_tumble_canteen_rest.tscn` |
| Canteen: the view turned onto the upside-down table and the floor by it (frame 115). One bottle stands on its upturned bottom and a dropped item lies on the floor. See Open | [03-canteen-upside-down-table-close.png](story-039-blasted-props-tumble/03-canteen-upside-down-table-close.png) | same scene |
| Plaza: watched from the floor below, the grenade bursts at the west balcony railings, 8.4 m up (frame 43) | [04-plaza-blast-at-balcony-railing.png](story-039-blasted-props-tumble/04-plaza-blast-at-balcony-railing.png) | `src/run/game_props_tumble_plaza_over.tscn` |
| Plaza: a railing panel in the air, coming down from the balcony (frame 70, top centre) | [05-plaza-railing-falling.png](story-039-blasted-props-tumble/05-plaza-railing-falling.png) | same scene |
| Plaza: the view turned onto that railing, at rest flat on the floor below (frame 140). It moved 14.6 m | [06-plaza-railing-at-rest-below.png](story-039-blasted-props-tumble/06-plaza-railing-at-rest-below.png) | same scene |
| Plaza balcony: the player walked into the gap the railing left and is stopped by the invisible wall, looking down at the fallen railing (frame 170) | [07-player-stopped-at-balcony-gap.png](story-039-blasted-props-tumble/07-player-stopped-at-balcony-gap.png) | `src/run/game_props_tumble_plaza_wall.tscn` |
| Canteen: an enemy pushing a table that lies on its side toward the camera, at 2.84 m/s (frame 125) | [08-enemy-pushes-lying-table.png](story-039-blasted-props-tumble/08-enemy-pushes-lying-table.png) | `src/run/game_props_tumble_enemy_push_lying.tscn` |

**Capture logs**: `capture-<scene>.txt` in the same folder. They hold every prop's tilt, position and state every 6 physics frames, and the player's walk at the gap.

**Probe**: [probe.txt](story-039-blasted-props-tumble/probe.txt) (`.scratch/probes/p039.gd`, run with `--fixed-fps 60`).
- 67 of 67 checks pass: 65 headless, plus the 2 frame-time checks run windowed under xvfb.
- 0 SCRIPT ERROR.

**Story 021 regression**: [regression-021-push.txt](story-039-blasted-props-tumble/regression-021-push.txt). This is story 021's walk-in sweep (`p021s.gd`, melee and pistol, 14 approaches each), re-run on this code.

**Stamp**: [stamp.txt](story-039-blasted-props-tumble/stamp.txt).

## How it was built

- **The specialist chose the hand-off to Jolt.** The story allowed either a hand-off or one body throughout.
  - On a blast, the kinematic `PushableProp` adds a temporary `RigidBody3D` child ("Tumble"). It applies the blast's impulse at the prop's point nearest the centre, plus a lift share and an off-centre spin share, all from data.
  - When the body is at rest and something under it holds it up, the prop becomes the kinematic pushable again in the pose it landed in. The tilt lives on a "Pose" child.
  - Why: story 021's push is a tuned kinematic solver with its own probes. Keeping it, and making only a blasted prop rigid, leaves enemy pushing as it was. The cost is the hand-back logic: the unstuck step, the floor snap and the held check.
- **The balcony walls.** There are 31 `StaticBody3D` strips under `BalconyWalls` in `plaza.tscn`, one behind every dynamic railing above 4 m. They are editable in the editor.
  - They sit on a new physics layer 9, "people_barrier". The player's mask (257) and a living enemy's mask include it.
  - Props, grenades, gun rays, blast reach and blast line of sight leave it out.
  - The navigation bake's collision mask leaves it out too, so it does not carve the mesh.

## Review notes per criterion

This is the build's own review, from the stills, the capture logs and the probe. A still cannot show motion, so flipping, clattering and settling are only partly visible here.

1. **Real physics in a blast.** Real grenades were thrown at a table, a railing and a bin from four distances (0.3, 1, 2.5 and 4 m; probe 1.*).
   - **Tables** moved 6.1 / 6.6 / 3.4 / 0.7 m, with peak tilts of 173° / 154° / 180° / 44°.
   - **Railings** moved 7.9 / 8.1 / 4.2 / 1.8 m.
   - **Bins** moved 8.8 / 9.4 / 5.0 / 2.0 m.
   - Every prop rested within 0.9 to 2.5 s. Six of the twelve throws flipped past 135°, and the far prop always moved least.
   - Shot 01 shows two tables high in the air, upside-down and on edge. In shot 02 one lies on its side and one lies upside down.
   - A wall or a bench between the blast and the table leaves the table unmoved (0 reached); without the wall or bench, the same blast moves it 6.8 m.
   - An Overdosed blast reaches a table 5.4 m away that a normal blast does not (probe 2.*).
2. **Several blasts.** A second blast on a still-tumbling prop adds 4.8 m/s for a table and 5.3 m/s for a railing. Speed and spin never pass the caps in the data, 12 m/s and 720°/s; both caps were reached and held (probe 3.*).
3. **It stays in the level.** The probe swept the real levels: 32 blasts in the canteen and 36 in the plaza, by walls, benches, corners, pillars and under and on the balconies (probe 4.*). With every prop counted after each blast:
   - 0 ended more than 2.1 cm below a floor (the worst was 1.3 cm, inside Jolt's 2 cm penetration slop);
   - 0 overlapped static geometry, with the box shrunk 3 cm per side;
   - 0 ended outside the level bounds;
   - 0 failed to come to rest (the worst took 13 s in the plaza).

   One plaza prop, Prop43 on the 16.8 m balcony, left the level once in the sweep. The fall guard (`tumble_fall_limit`, 40 m) put it back where its tumble started, so it was counted in the level. See Open.
4. **Off the balcony.**
   - Railings blasted at the edge go over and rest on the floor below: two from 8.4 m and two from 16.8 m (probe 5.edge.*). Shots 04 → 05 → 06 show one go over, fall and rest flat 14.6 m from where it stood.
   - The invisible wall stops the player walking, diving and in superspeed (×2.34), and stops a living enemy driven at it at 5 m/s. Each got 0.3 to 0.7 m short of the wall plane. Without the wall, the player and the enemy both walk out and fall to the floor (the controls).
   - A grenade thrown through the gap bursts on the floor below. A gun shot through the gap hits the floor 25 m on (probe 6.*).
   - Shot 07: the player walked at the gap at 5 m/s, stopped at it, and stayed on the balcony floor while the walk key was held for another 2 s (capture log: `speed 0.00`, `on floor true`, y 8.40).
   - An enemy pushing a railing toward the edge for 4 s stops it at the edge: it moved 0.14 m, did not tumble and did not drop (probe 5.enemy_push).
   - A falling prop hurts no one: the code has no damage path from a prop.
5. **Wherever it lands, it is still a prop.**
   - **Enemies push it.** An enemy pushed a table lying on its side for 3.98 m with 0 ticks of overlap against its collider (probe 7.enemy). One tick overlapped the visual box, which is inside the 4 mm skin. Shot 08 is that push in the canteen, at 2.84 m/s, the enemy's walk.
   - **It blocks the player.** The player walking into the lying table stopped with the centre 0.33 m from its face (about the capsule's radius), with 0 overlap ticks; the table did not move (probe 7.player).
   - **The dive.** It goes over an upright table that a blast moved: feet peaked at 0.919 m over the footprint against a 0.883 m top, with 0 overlap ticks (probe 7.dive).
   - **Enemies path around it.** A railing that fell from the balcony to the floor below gets three navigation paths across its new spot, and all three go around it (probe 8.path). One blast that threw four railings gave one re-bake, not four (probe 8.rebake).
   - **It throws again.** A second blast throws the lying table again, from tilt 90 to 180 (probe 7.rethrow).
   - **Story 021's push of an upright table** is unchanged. The walk-in sweep gives the same lines before and after this story for 11 of 14 approaches, and the other 3 differ by a few centimetres. Overlap is never above 1.2 cm, and no table ever left the floor (see the regression file). A lying or still-tumbling table no longer takes the enemies' first-touch knock (see Open).
6. **What rides on a table.**
   - On a close blast the table tipped to 177°, and both of its riders fell and ended on the floor (probe 9.close). The highest rider mesh bottom was 0.53 m, on a bench, against a table top at 0.96 m.
   - On a far blast that only slid it (9° of tilt), both riders stayed on top.
   - The capture logs show the bottles and bowls dropped in every canteen scene. See Open about the shot.
7. **World time.** With time_scale 0.3, the first landing took 3.28× as many frames (3.33 wanted), and the per-step fall speed change scaled to 0.30. With the tree paused, a tumbling prop held still for 1 s and moved on after the pause (probe 10.*).
8. **No frame drop.** These are windowed physics-step times under xvfb (probe 13).
   - **Canteen during a 13-enemy wave:** average 2.91 ms and max 6.55 ms during the blast and the 7 s after it, against 2.47 / 4.50 ms before it.
   - **Balcony, one blast throwing 3 railings:** average 1.17 ms and max 2.50 ms.
   - Story 021's reference (p021f) was 3.84 / 14.6 ms. All are under one 60 Hz frame (16.7 ms).
   - The balcony's "before" numbers include the level-load hitch, which happens before any blast.
9. **Data.** Every tuning value is in `PushableProp`'s data, set per kind in `table_push.tres`, `railing_push.tres` and `loose_prop_push.tres`. The groups are:
   - **Mass and friction**, **Limits** and **Knock**;
   - **Blast**: throw, lift, spin share, caps;
   - **Tumble**: bounce, friction, damping, the rest thresholds and time, the fall limit, the unstuck slide;
   - **Riders**: drop angle, rider speed cap;
   - **Landing sound**: minimum and full speed, volume range, cooldown, pitch;
   - **Chain hits**: tumble and knock speeds, pair window;
   - **Body**, **Ledge** and **Navigation**.

   Story 036's `blast_shove_speed`, `blast_spin_degrees` and `blast_spin_centre_share` are gone. The literals left in `table.gd` are zero-length guards and the ledge search's resolution, not gameplay values.
10. **Feel.** These are **motion and sound**, not checked by the build. Shots 01 and 05 show props in the air, mid-flip and falling. The probe counted 17 natural thuds from 9 tumbles, from 1.6 m/s at −17.7 dB to 8.3 m/s at 0 dB. A softer landing is quieter, none fire under 1.5 m/s, and a repeat inside the 0.12 s cooldown is dropped (probe 11.*). The thud is a placeholder (`assets/audio/sfx/props/prop_thud.wav`, generated).

## Open

- **Shot 03 is partial.** The story asked for "fallen bottles on the floor". The capture log counts 2 dropped bottles or bowls on the floor near the thrown tables (the other 2 landed on a bench), but they are small and dark at this resolution. One bottle in shot 03 stands on the upturned table. It is most likely a rider of the table underneath, poking through the upturned top: a table that lands on another table's riders does not push them off. Look for it in play.
- **The knock rule changed for lying tables.** On first touch, an enemy knocks a table off at 8 m/s, up to 12 (the parity pass, commit 34fab0d). A table tilted past 30°, or still tumbling, no longer takes that knock. Before, an enemy walking into a table lying on its side shot it off at about 12 m/s. It is now pushed at the enemy's walking speed (2.84 m/s, shot 08). Upright tables are knocked as before.
- **Prop43 falls out of the level** in the plaza sweep, once per 36 blasts. The cause is not found. The fall guard puts it back where its tumble started, so it is never lost, but the jump back would be visible if seen.
- **Jolt warning:** "job system exceeded the maximum number of jobs" prints once per 36-blast sweep. Jolt waits and goes on; no check failed. It was not seen in normal play-length captures.
- **Run to run, Jolt is not deterministic.** Where a table lands differs between runs: in shots 02 and 03 the right table ended upside down on a neighbour, while the probe's single throws often land it on its side. The checks hold over the whole sweep.
- **Railings fly far.** A railing blasted at the balcony edge landed 14.6 m away, near the middle of the plaza floor. A table at point blank rises 1.5 to 2 m. Both are set by the throw and lift values in the data, if it feels too strong in play.
- **Fallen bottles are loose.** Tumbling props pass through fallen bottles and bowls, the player can kick them, and corpses pass the balcony walls (layer 9 is only in a living enemy's mask). All were chosen to keep the change small.
- **The walls are only where dynamic railings are**, 31 strips above 4 m. A balcony edge that never had a railing has no invisible wall. It never had a railing to lose, so its old edge stays as it was.
- **Files outside the story's list:** `src/weapons/blast.gd` (a tumbling body counts as its prop; the reach and line of sight leave layer 9 out), `src/weapons/gun.gd` (the shot ray leaves layer 9 out), `src/player/player.tscn` (mask 257), `project.godot` (layer 9's name), and a new capture driver, `src/run/props_tumble_capture.gd`, in place of extending `grenade_capture.gd`.
- **Story 035 is not Done** (In Progress). This story builds on its grenade as it stands.
- **Engine check** (godot-specialist): no wrong, deprecated or changed API.
  - Two risks were fixed: per-frame allocations in the ground query, and the chain-hit pair window counted in real time instead of world time.
  - Four style points were fixed.
  - Not sourceable from `docs/engine-reference/godot/`, so the probe confirmed each one instead:
    - a paused tree stops Jolt and the 3D sound;
    - `Engine.time_scale` scales Jolt;
    - contact monitoring reports landings;
    - continuous collision detection keeps a fast thin railing from passing through floors;
    - the layer and mask pairing rule.

## Sign-off

- [x] Approved: a blast among the canteen tables looks like it threw them (jump, flip or roll by how close they were, clatter down and settle; no jitter, no endless wobble, no endless slide), by eye in play
- [x] Approved: on a balcony the railings topple and skid, and one blasted near the edge goes over and crashes to the floor below, by eye in play
- [x] Approved: a landing makes a thud, louder for a harder landing, by ear in play
- [x] Approved: the invisible balcony wall feels fair (no surprise stop where there is still a railing, no fall where one is gone)

**Approved by**: Abdul **Date**: 2026-12-13
