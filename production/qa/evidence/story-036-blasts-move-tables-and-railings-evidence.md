# Story 036: Grenade blasts shove canteen tables and plaza railings — evidence

> **Story**: `production/epics/last-dose/story-036-blasts-move-tables-and-railings.md`
> **Type**: Integration
> **Captured**: 2026-12-12, Godot 4.7.2 (official Linux build), Movie Maker 1280x720 under xvfb with the Compatibility renderer (software GL in the cloud container, so lighting and fog are not the Forward+ look of a Windows build). The canteen and a plaza balcony at 8.4 m.
> **Built by**: `/build-all-stories 36-38` (autonomous run); decisions in `production/session-logs/decision-log.md`.
> **Status**: signed off by Abdul on 2026-12-13, after playing on Windows.

## Screenshots

| Shot | File | Scene |
|---|---|---|
| Canteen, the grenade in flight between two tables (frame 68) | [01-canteen-before.png](story-036-blasts-move-tables-and-railings/01-canteen-before.png) | `src/run/game_grenade_props_canteen.tscn` |
| Canteen, the blast between them (frame 95): both tables already pushed apart | [02-canteen-mid-slide.png](story-036-blasts-move-tables-and-railings/02-canteen-mid-slide.png) | same scene |
| Canteen, the tables at rest, same view (frame 329) | [03-canteen-after-at-rest.png](story-036-blasts-move-tables-and-railings/03-canteen-after-at-rest.png) | same scene |
| Plaza west balcony (8.4 m), two railings meeting at the crosshair (frame 58) | [04-plaza-balcony-before.png](story-036-blasts-move-tables-and-railings/04-plaza-balcony-before.png) | `src/run/game_grenade_props_plaza.tscn` |
| Plaza, the blast smoke between the railings (frame 110) | [05-plaza-balcony-mid-slide.png](story-036-blasts-move-tables-and-railings/05-plaza-balcony-mid-slide.png) | same scene |
| Plaza, the railings at rest at the balcony edge (frame 329) | [06-plaza-balcony-after-at-edge.png](story-036-blasts-move-tables-and-railings/06-plaza-balcony-after-at-edge.png) | same scene |
| Canteen, an enemy walking up behind a blasted table (frame 200) | [07-enemy-before-push.png](story-036-blasts-move-tables-and-railings/07-enemy-before-push.png) | `src/run/game_grenade_props_enemy.tscn` |
| The enemy pushing that table toward the camera (frame 280) | [08-enemy-pushes-blasted-table.png](story-036-blasts-move-tables-and-railings/08-enemy-pushes-blasted-table.png) | same scene |

Probe: [probe.txt](story-036-blasts-move-tables-and-railings/probe.txt) (`.scratch/probes/p036.gd`, 208/208, run with `--fixed-fps 60`). Follow-up: [probe-followup.txt](story-036-blasts-move-tables-and-railings/probe-followup.txt) (`.scratch/probes/p036b.gd`, 3 of 4, see 4 and 6). Stamp: [stamp.txt](story-036-blasts-move-tables-and-railings/stamp.txt).

## Review notes per criterion

This is the build's own review, from the stills and the probe. A still cannot show motion, so slide, spin and stop are only partly visible here.

1. **The shove.** The probe measured the slide by distance from the blast, from the centre to the edge of the 5 m radius:
   - tables 2.86 m down to 0.31 m;
   - railings 3.47 m down to 0.39 m;
   - bins 3.99 m down to 0.47 m.

   The start speed is exactly the shove × falloff (7.5 / 8.5 / 9.0 m/s at the centre). A wall, a bench or a pillar between the blast and a prop leaves the prop unmoved. At radius 5 m, a prop 5.3 m away is left alone; at the Overdose radius 6.5 m, a prop 5.8 m away is shoved. In 01 → 03 the two tables either side of the blast end further apart; the right one is turned and closer to the camera.
2. **Upright.** Every probe case and both real-level sweeps record dy = 0 and tilt = 0. Spin follows the side of the blast. An off-centre blast spins harder (135 °/s) than a centred one (90 °/s, seeded sign). Spin is capped by the data.
3. **Several blasts.** A second blast adds to a sliding prop's velocity, up to the 12 m/s cap: 6.31 → 12.00, and a weaker one adds exactly its own shove. Two blasts slide a table 4.87 m against 2.86 m for one. A prop in its knock cooldown is still shoved.
4. **Stays in the level.** 14 blasts against a wall, a thin wall, a bench and a pillar, for a table and a railing: never inside geometry; stopped at the face within 2 cm; on the floor at rest.
   - At a balcony edge, 14 blasts: no corner ever passes the edge; the worst corner is 3 cm short. The probe covered a table, a railing, a bin, a turned railing and three railings side by side.
   - A straight shove at the edge stops 3.2-3.5 cm short.
   - A shallow shove slides along the edge.
   - Walking-speed pushes also stop at the edge, a new behaviour (see Open).
   - In the real levels (24 canteen blasts, 16 plaza blasts): no overlap with static geometry or other props; every prop stays inside the level bounds, ends on ground and comes to rest.
   - In 04 → 06 the two railings that met at the crosshair slid apart along the edge, about a panel's width each, and stand at the edge line; none went over.
   - Follow-up probe ([probe-followup.txt](story-036-blasts-move-tables-and-railings/probe-followup.txt), `.scratch/probes/p036b.gd`, 3 of 4 pass; re-run by the build and the same):
     - A table shoved at the real player stops 4.4 cm short of the player's capsule. It came within 1.2 mm, then bounced 4.2 cm back. 0 overlap ticks.
     - A table shoved at a real melee enemy (AI frozen) ends **0.4 mm inside** the enemy's capsule and bounces 1.6 mm. The probe's check (gap ≥ 0) **fails**. By p036's own overlap measure, the box shrunk by the 4 mm contact skin as for every wall, it has 0 overlap ticks. p036's wall checks allowed up to 19 mm. The build judged this met: an overlap inside the contact skin, which cannot be seen. See the decision log; yours to overrule.
5. **World time.** At time scale 0.5 the shove speed is the same, the slide takes exactly twice the physics ticks, and it goes the same distance (2.91 m against 2.86 m).
6. **Everything else.**
   - 07 → 08: an enemy walks up behind a table the blast moved, and pushes it toward the camera (the table is much larger and nearer in 08).
   - The probe checks that 24 of 32 bottles and bowls rode on tables that moved.
   - In the plaza, a blast that moved 3 railings made one navigation re-bake, not three, and the bake finished.
   - The specialist's story 021 regression gave the same melee-push numbers before and after.
   - Follow-up probe, the dive: in the real canteen, a blast moved table Prop10 2.86 m. The real player then dived at it from 2.5 m and went up onto it. The feet peaked 0.982 m over the footprint against a 0.957 m table top, and the dive ended on top of the table, never inside it.
   - Follow-up probe, the path: in the real plaza, a blast pushed railing Prop38 3.47 m in from the edge of the 16.8 m balcony. After the re-bake, six navigation paths between points either side of it all go around its new footprint, though each straight line crosses it.
     - The first two blasts slid railings along the edge, where one side of any line is the void, so no path could be asked for there.
7. **Frame time.** Headless whole-tick wall time while props slide:
   - canteen: average 1.36 ms, max 4.18 ms;
   - plaza: average 1.44 ms, max 5.33 ms.

   Both are under a 10 ms limit, but this is without a wave of enemies and without rendering. The specialist's story 021 regression (p021f) gave physics average 3.84 / max 14.6 ms with the change, against 3.28 / 11.4 on HEAD; the ledge rays are a likely cause, not isolated.
8. **Data.** The shove speed, spin, centre share and speed cap are in the new "Blast" group of `PushablePropData`, set per kind in `table_push.tres`, `railing_push.tres` and `loose_prop_push.tres`. The ledge drop, margin, probe radius and ground mask are in its "Ledge" group. `GrenadeData.prop_push_speed` is gone. Two constants stay in `table.gd`: `LEDGE_SEARCH_STEPS = 6` and `LEDGE_PROBES = 8`, the ledge search's resolution, not gameplay values.
9. **Feel.** 02 shows both tables already apart a few frames after the blast. The jump, slide, turn, slow-down and stop are **motion**, not checked.

## Open

- **Behaviour change:** enemies pushing at walking speed toward a balcony edge now stop the prop at the edge; before, nothing stopped it (it would hang in the air).
- **Story 035 is not Done** (In Progress). This story builds on its grenade as it stands.
- **Engine check** (godot-specialist): no wrong, deprecated or changed API; the shadowed `basis` parameter, ledge rays hitting other props and a missing null guard were fixed. Advisory, not fixed:
  - an untyped `Dictionary` in `grenade_capture.gd`;
  - `PushableProp.get_mass()` now unused;
  - `configure()` appends support points without clearing them.

  Not sourceable from `docs/engine-reference/godot/`: the `move_and_collide` and `KinematicCollision3D` signatures, the four-argument `PhysicsRayQueryParameters3D.create`, the `hit_*` defaults, and layer semantics under Jolt.
- **Captures:** the plaza "before" (04) is pitched higher than 05 and 06: the camera's yaw matches, its pitch does not. The enemy push is not the same from run to run. A re-run moved a different table, and the enemy stayed far back, so 07 and 08 come from the specialist's run on the final code (07:18-07:19, after every file's last change).

## Sign-off

- [x] Approved: a blast among the canteen tables looks like it threw them (jump, slide, turn, slow down, rest; no jitter, no wild spin, no endless slide), by eye in play
- [x] Approved: a blast on a balcony scatters the railings and they stop short of the edge without a visible snap, by eye in play
- [x] Approved: no visible frame drop with a blast among the tables during a full wave, and on a balcony of railings

Stories 039 and 037 later changed the push: blasted props now tumble, railings can go over the balcony edge, and slow motion is a zone. Those were signed off on their own docs. This sign-off is for the blast push as it plays now.

**Approved by**: Abdul **Date**: 2026-12-13
