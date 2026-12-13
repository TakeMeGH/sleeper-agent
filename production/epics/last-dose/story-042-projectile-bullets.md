# Story 042: Projectile bullets: every bullet flies, can be seen, and slows inside a slow-motion zone

> **Epic**: Last Dose
> **Status**: Complete
> **Layer**: N/A (minimal)
> **Type**: Integration
> **Estimate**: L
> **Manifest Version**: N/A (minimal — no control manifest)
> **Last Updated**: 2026-12-13

## Context

**GDD**: `design/game-brief.md`
**Requirement**: Brief MVP feature 42 (added 2026-12-13); it replaces the hitscan rays of feature 1.

**Why**: Abdul's request (2026-12-13): "make the bullet instead of ray its works like projectile so it can get slow motion inside the slow motion area". Abdul chose **everyone's** bullets: the player's and the enemies'.

**ADR Governing Implementation**: N/A (minimal — no ADRs)
**ADR Decision Summary**: N/A (minimal — no ADRs)
**ADR Version**: N/A (minimal — no ADRs)

**Engine**: Godot 4.7 | **Risk**: HIGH (4.7 timeline row in `docs/engine-reference/godot/VERSION.md`)
**Engine Notes**: none (no ADR engine-compatibility analysis at minimal). Today every bullet is an instant ray:
- the player's in `Gun._fire_ray` (pellets, spread, the Overdose pierce, armour, dead bodies);
- the enemies' in `EnemyBase._fire_ray` (from the muzzle, `LAYER_WORLD` only, so enemy shots pass through enemies). The 0.06 s line drawn by `EnemyVisual.show_shot` is the only tracer.

The grenade (story 035) is already a projectile that steps by its zone's scale (story 037). Physics is Jolt.

**Control Manifest Rules (this layer)**: N/A (minimal — no control manifest)

---

## Acceptance Criteria

*From the brief's MVP list ("Projectile bullets…", added 2026-12-13) and Abdul's choices (2026-12-13):*

**Rules**

- [x] **Every bullet is a projectile.**
  - **Player guns**: the pistol, SMG, shotgun (each pellet), revolver, assault rifle, LMG and marksman rifle.
  - **Enemy guns**: the ranged pistol, shotgun (each pellet) and SMG, and the boss's SMG.
  - **Unchanged**: the grenade launcher (already a projectile), the melee bat, and the ranged enemy's line-of-fire check, which is a decision, not a bullet, and stays a ray.
- [x] **Flight.** A bullet flies in a straight line at its gun's speed, with no drop. Each physics tick it sweeps from where it was to where it is, so it never passes through a wall, a prop or an enemy at any speed or frame rate. It ends at its gun's range (`max_range`, `shot_range`), measured in its own travel, or on a hit.
- [x] **A hit does what a hit does today, when it lands.** At impact, a bullet does everything the ray does today:
  - damage, pushback, armour, the Overdose pierce (up to its cap, with the after-first multiplier);
  - blood, sparks and bullet holes, hit and kill feedback, the hitstop, points and the "+N" pop;
  - the tutorial's hit hints.

  The shot sound, muzzle flash, recoil, ammo use and fire rate stay at the trigger pull. A bullet that reaches a body that is already dead counts as today's dead-body hit.
- [x] **The player's aim stays true.** A player bullet flies along the crosshair's line, so against a still target it hits the point today's ray would hit, at any range. The visible bullet leaves the gun's muzzle and joins that line within a short distance (data), so close shots still hit what is under the crosshair.
- [x] **Enemy bullets can be dodged.**
  - An enemy aims where the player is when it fires, not where the player will be, with its spread as today.
  - A bullet hits the player only if the player is in its path when it arrives. Sidestepping, superspeed or a dive can take the player out of it.
  - A hit lowers the heart rate as today, and the hit arc shows the side the bullet came from.
  - Enemy bullets still pass through enemies and never hurt them.
- [x] **Bullets slow in a slow-motion zone.** Inside a zone, a bullet moves at its speed × the zone's scale (`TimeZones.time_scale_at`), and only while inside. It slows and speeds up at the edge, and its own speed and remaining range are kept.
  - The player's bullets slow inside the player's own zone too, like the grenade (story 037).
  - An enemy shot entering a zone around the player can be seen coming and side-stepped.
- [x] **Every bullet can be seen.** It is a short bright streak along its travel, longer when faster, so a slowed bullet reads as a slow, short streak. Each gun's streak colour and width are in data, and an Overdosed gun's bullets take its tint.
- [x] **No stray bullets.** A level change, death and restart remove every bullet in flight without a hit, and pausing (the upgrade cards) holds them where they are. The kill hitstop slows them with everything else.
- [ ] **It keeps the frame rate.** With the LMG and the shotgun at full rate, plus every ranged enemy of a late wave firing, the plaza holds 60 fps.
  - Bullets are pooled, and the live count has a cap (data); the oldest bullet is removed first.
  - The probe logs the peak live count and the frame time.
- [x] **Every value is in data**: each gun's bullet speed, the muzzle-join distance, the streak look per gun, and the live cap. Starting speeds (tune in play):
  - player guns 120 m/s, the marksman rifle 200 m/s;
  - enemy guns 60 m/s.

  Inside a zone at its 0.3 scale, those become 36, 60 and 18 m/s.

**Feel**

- [x] Out of a zone, shooting feels as immediate as today. Inside one, bullets crawl visibly, and dodging an enemy shot there feels like a movie moment.

---

## Implementation Notes

- **One owner of every bullet:** a `Bullets` node in `game.tscn` (group `bullets`), like `TimeZones`. It holds the live bullets, steps them in `_physics_process`, runs the sweeps and draws the streaks, for example one `MultiMeshInstance3D`. Both `Gun` and `EnemyBase` ask it to spawn a bullet. A later multiplayer build can then run it on the host alone (multiplayer epic).
- **The sweep:** an `intersect_ray` from the last position to the new one, with each shooter's current masks and excludes:
  - for the player: `Gun._fire_ray`'s mask (not the interact, people-barrier and player-barrier layers);
  - for enemies: `LAYER_WORLD`.

  The pierce loop (`_collect_bodies`, `skip`) moves into the bullet's own state.
- **Signals:** `Gun.shot_hit` keeps its signature but fires at impact. `WeaponHolder` relays it as today, so `gun_feel`, `overdose_feel`, `sfx_player`, `points_earner` and `tutorial_host` need no change beyond the later timing. Check each one for code that assumes the hit comes in the same frame as `shot_fired`. `EnemyBase.shot_fired(hit_player)` must fire at the pull with no hit result; check who reads `hit_player`.
- **The muzzle join:** the logical bullet starts at the camera on the crosshair line, and only the streak is drawn from the muzzle. The viewmodel draws in its own camera (layer 20), so take the muzzle's screen point, project it into the world camera, and blend the streak's start onto the logical line over the join distance.
- **The zone scale:** step with `delta × TimeZones.time_scale_at(position)`, the way `grenade.gd` does. Bullets have no owner exclusion, so `exclude_owner` is null.
- **The enemy tracer:** `EnemyVisual.show_shot` and its tracer pool are replaced by the bullet streak, and the muzzle flash stays.

---

## Out of Scope

- Bullet drop, ricochets, shooting through walls, and bullets hitting bullets.
- Enemies leading a moving player.
- Friendly fire between enemies.
- Changes to damage, fire rate or the shots-to-kill tables. Only the travel time is new.
- Multiplayer. The multiplayer epic hands the `Bullets` node to the host.

---

## Files

- New: `src/weapons/bullets.gd` (+ `.uid`), `src/weapons/bullet_look_data.gd` (+ `.uid`), `assets/data/weapons/bullet_look.tres`
- `src/weapons/gun.gd`, `gun_data.gd`, `weapon_holder.gd`, `gun_feel.gd`, `overdose_feel.gd`, `overdose_feel_data.gd`
- `src/economy/points_earner.gd`, `src/audio/sfx_player.gd`, `src/viewmodel/viewmodel.gd`
- `src/ai/enemy_base.gd`, `ranged_enemy.gd`, `enemy_visual.gd`, `enemy_visual_data.gd`, `ranged_gun_data.gd`
- `assets/data/weapons/`: `pistol.tres`, `smg.tres`, `shotgun.tres`, `revolver.tres`, `assault_rifle.tres`, `lmg.tres`, `marksman_rifle.tres`, `overdose_feel.tres`
- `assets/data/enemies/`: `ranged_pistol.tres`, `ranged_shotgun.tres`, `ranged_smg.tres`, `boss.tres`
- `src/run/game.tscn` (the `Bullets` node), `src/run/overdose_capture.gd` (a removed tracer setting)
- New capture: `src/run/bullets_capture.gd` (+ `.uid`), `src/run/game_bullets_{player,zone,enemy,shotgun,overdose}.tscn`
- `.godot/global_script_class_cache.cfg`

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

---

## Test Evidence

**Story Type**: Integration
**Required evidence**: tests are waived at `qa.level` minimal (advisory). Bullets are player-observable, so retained screenshots are required in `production/qa/evidence/story-042-projectile-bullets/`:
- player bullets in flight out of a zone;
- the same shot inside the player's zone, slowed;
- an enemy shot approaching the player inside a zone;
- a shotgun's pellets in flight;
- an Overdosed gun's tinted bullets.

Also needed:
- a probe (`probe.txt`) for the rules:
  - no tunnelling through a thin wall at 30 and 144 fps;
  - a still target hit at the same point as the old ray;
  - pierce, armour and dead bodies;
  - a dodged enemy shot;
  - the speed inside and outside a zone, with its edge;
  - no bullets left after a level change, death and restart;
  - the peak live count and the frame time in a late plaza wave;
- the regression probes of stories 032 (pierce), 035 (grenade) and 037 (zones) still passing;
- sign-off on the feel in `production/qa/evidence/story-042-projectile-bullets-evidence.md`.

**Status**: [x] Created: `production/qa/evidence/story-042-projectile-bullets/` (screenshots 01-06, 5 capture logs, `probe-60.txt` 45/45, `probe-30.txt` and `probe-144.txt` 44/44, the two 60 Hz-physics runs 44/44, regression probes 037-041, `stamp.txt`) and `production/qa/evidence/story-042-projectile-bullets-evidence.md` (feel signed off by Abdul on 2026-12-13)

---

## Dependencies

- Depends on: `story-001-weapons-pass.md`, `story-008-enemies-and-waves.md`, `story-011-shooting-feel.md`, `story-037-slow-motion-zone.md` (same folder)
- Also touches: stories 015 (hit arcs), 019 (enemy guns), 023 (the tutorial's hit hints), 024 (points), 028 (the new guns), 032 (Overdose pierce), 035 (grenade, unchanged)

## Calls beyond the design

Kept as built: Abdul closed the story on 2026-12-13 ("okey mark these as done") with this list in the story; they were not asked one by one. The streak length in the "Streak look" line was later changed by Abdul (the "Streak length after Abdul's play" line).

- Every bullet, the player's and the enemies', is a projectile · chosen by Abdul 2026-12-13
- The player's own bullets slow inside the player's own zone, as the grenade does · chosen 2026-12-13 (story creation)
- Starting speeds: player guns 120 m/s, marksman rifle 200 m/s, enemy guns 60 m/s; tune in play · chosen 2026-12-13 (story creation)
- Enemies aim where the player is, never ahead of them, so moving and diving dodge shots · chosen 2026-12-13 (story creation)
- No bullet drop, and enemy bullets still never hurt enemies · chosen 2026-12-13 (story creation)
- Remove the old Overdose tracer settings (6) and the enemy tracer settings (5); the bullet streak replaces both · chosen by Abdul 2026-12-13 (build)
- Streak look: player bullets `Color(1, 0.9, 0.6)` at 0.025 m, enemy bullets `Color(1, 0.5, 0.3)` at 0.035 m, an Overdosed gun's bullets its Overdose colour; length = speed × zone scale × 0.02 s, between 0.15 and 4 m and never longer than the distance flown; muzzle join 6 m; live cap 256 (`assets/data/weapons/bullet_look.tres`, the gun `.tres` files) · chosen 2026-12-13 (build)
- Points and the per-shot impact-sound caps close a trigger pull when its last bullet ends (new `WeaponHolder.shot_landed`), kept apart per pull so overlapping shots pay separately · chosen 2026-12-13 (build)
- A hit is credited to the gun that fired the bullet, even after a switch, and a tossed gun's bullet still lands (`WeaponHolder` hit context, `get_hit_shot_id`) · chosen 2026-12-13 (build)
- The Overdose exit blood of a pierce is spawned as the bullet goes through, not after the shot (`overdose_feel.gd`) · chosen 2026-12-13 (build)
- A body that moves onto a bullet between ticks is hit (rays hit from inside); a bullet that starts inside a solid prop stops there (`bullets.gd`) · chosen 2026-12-13 (build)
- A zone's speed change applies per physics tick (up to one tick late at the edge), and streaks are drawn at the physics rate without smoothing, both as the grenade does (`bullets.gd`) · chosen 2026-12-13 (build)
- `EnemyBase.shot_fired()` carries no hit result, `fire_once()` returns the bullets launched, and `_fire_ray` is renamed `_fire_bullet` (`enemy_base.gd`, `ranged_enemy.gd`) · chosen 2026-12-13 (build)
- Streak length after Abdul's play: 0.005 s of travel (0.6 m at 120 m/s), at most 1 m, at least 0.15 m (`bullet_look.tres`; it was 0.02 s, 2.4 m, at most 4 m) · chosen by Abdul 2026-12-13 (after play, from a 4-way comparison)
- Fix after Abdul's play: a bullet that flew its whole range in open space could stop a hair past it and never end, hanging in the air (every gun's range is a whole number of 60 Hz ticks, so float sums land on the boundary); it now ends within 1 mm of its range (`Bullets.RANGE_EPSILON`) · found 2026-12-13 (Abdul's report, reproduced by `.scratch/probes/p042r.gd`)

## Completion Notes
**Completed**: 2026-12-13 (closed on Abdul's "okey mark these as done")
**Criteria**: 10/11 passing, 1 deferred
- The rules: the probe, 45 of 45 at 60 fps and 44 of 44 at 30 and 144 fps, before and after the range fix, and screenshots 01-08.
- The feel: signed off by Abdul on 2026-12-13.
- Deferred, "It keeps the frame rate": the probe's late plaza wave (13 enemies firing 180 bullets, the LMG then the shotgun) ran at 2.2 ms a frame on average and 5.6 ms at worst, with 30 bullets live at peak. That was headless, CPU only. The 60 fps on a real GPU is checked in play.
**Deviations** (advisory):
- Story 032's capture `game_overdose_pierce_side.tscn` showed the old tracer, so it no longer shows a line.
- The story 032 and 035 probe scripts are no longer on disk. Their pierce and grenade rules are re-checked in p042 sections 3 and 8.
- Abdul's sign-off came after the follow-up (the shorter streak and the range fix) was reported. No replay of that build is recorded.
- Seen on the way: one 312 ms frame the first time a revolver was taken from the weapon box, under software GL in the container. It was not measured on Windows. If it shows in play, preloading the box's guns would remove it.
**Test Evidence**: Integration; tests waived at qa.level minimal. Run: OBSERVED, `production/qa/evidence/story-042-projectile-bullets/`:
- screenshots 01-09 and 5 capture logs;
- `probe-60.txt`, `probe-30.txt`, `probe-144.txt`, the two 60 Hz-physics runs and the three `-after-fix` runs;
- `followup-probes.txt`: p042r 13/16 before the fix, 16/16 after; the real-time weapon-box run 2/4 before, 4/4 after;
- regression probes 037-041, `stamp.txt` and `stamp-followup.txt`.

At close, `stamp.txt` shows `bullets.gd`, `bullet_look_data.gd` and `bullet_look.tres` changed: the follow-up changed them, and `stamp-followup.txt` covers them with shots 07 and 08 captured again. It also shows `src/ai/enemy_base.gd` changed by story 043. The after-fix probe runs include that change.
**Reviewed by**: self, no independent review (solo mode); engine check by godot-gdscript-specialist, no 4.5-4.7 API change applies, its missed-body finding fixed; no engine check on the range fix (two comparisons against a tolerance)
**Sign-off**: Abdul pulled and played the build on Windows. They asked for a shorter streak (option B) and reported a bullet freezing in the air. After both were fixed and reported, they wrote "okey mark these as done" on 2026-12-13.
