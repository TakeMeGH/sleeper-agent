# Story 042: Projectile bullets: every bullet flies, can be seen, and slows inside a slow-motion zone — evidence

> **Story**: `production/epics/last-dose/story-042-projectile-bullets.md`
> **Type**: Integration (with a Feel criterion)
> **Captured**: 2026-12-13 with Godot 4.7.2 (official Linux build), Movie Maker at 1280x720 and 30 fps under xvfb, Compatibility renderer. This is software GL in the cloud container, so the light differs from a Windows Forward+ build. All shots are in the canteen with the tutorial off.
> **Built by**: /dev-story on 2026-12-13, at Abdul's request ("build the projectile bullets story"). Abdul approved the full changeset and the removal of the old tracer settings the same day.
> **Status**: built and checked; **the feel waits on Abdul's sign-off after playing** (below).

## What changed for the player

- **Every bullet flies.**
  - The player's pistol, SMG, shotgun (each pellet), revolver, assault rifle, LMG and marksman rifle all fire bullets now.
  - So do the enemies' pistol, shotgun (each pellet) and SMG, and the boss.
  - The grenade launcher, the bat and the ranged enemy's line-of-fire check are unchanged.
- **Speeds** (data):

  | Shooter | Out of a zone | Inside a zone |
  |---|---|---|
  | Player guns | 120 m/s | 36 m/s |
  | Marksman rifle | 200 m/s | 60 m/s |
  | Enemy guns | 60 m/s | 18 m/s |
- **Bullets fly straight, with no drop, and can't pass through anything.** Each physics tick sweeps the whole move.
- **A hit does exactly what the old ray did, when the bullet arrives.** That covers:
  - damage, pushback, armour, the Overdose pierce;
  - blood, sparks and bullet holes;
  - the hit marker, the kill hitstop, points and "+N";
  - the impact sounds.

  The shot sound, muzzle flash, recoil and ammo stay at the trigger pull.
- **Aim stays true.** Your bullet flies along the crosshair line. Its streak starts at the gun's muzzle and joins that line within 6 m.
- **Enemy shots can be dodged.**
  - An enemy aims where you are when it fires.
  - Sidestepping, superspeed or a dive can take you out of the bullet's path.
  - The hit arc shows where the shot came from.
  - Enemy bullets still never hurt enemies.
- **Bullets slow inside a slow-motion zone**, and your own zone slows your own bullets too. An enemy shot entering your zone crawls in as a short streak you can step away from.
- **Every bullet is a short bright streak.**
  - Its length is speed × 0.02 s, between 0.15 and 4 m, so a slowed bullet is a short streak.
  - Your bullets are warm white and enemy bullets orange.
  - An Overdosed gun's bullets are its pink.
- **No stray bullets.** A level change, death or restart removes every bullet in flight. The upgrade cards' pause holds them, and the kill hitstop slows them.

## Screenshots

| Shot | File | Scene |
|---|---|---|
| SMG, 4 shots, seen from 3 m aside: two long streaks in flight at 120 m/s, about 8.6 m apart (frame 42) | [01-player-bullets-in-flight.png](story-042-projectile-bullets/01-player-bullets-in-flight.png) | `src/run/game_bullets_player.tscn` |
| The same shots inside the player's own zone (scale 0.30): four short streaks at 36 m/s, about 2.4 m apart (frame 42) | [02-same-shot-slowed-in-own-zone.png](story-042-projectile-bullets/02-same-shot-slowed-in-own-zone.png) | `src/run/game_bullets_zone.tscn` |
| A pistol enemy's shot inside the player's zone, at 18 m/s. The player has stepped 2.5 m out of its path and watches it come in (frame 44) | [03-enemy-shot-slowed-in-zone.png](story-042-projectile-bullets/03-enemy-shot-slowed-in-zone.png) | `src/run/game_bullets_enemy.tscn` |
| Shotgun, first person: the 8 pellets leave the muzzle flash and spread toward the crosshair (frame 36) | [04-shotgun-pellets-in-flight.png](story-042-projectile-bullets/04-shotgun-pellets-in-flight.png) | `src/run/game_bullets_shotgun.tscn` |
| Overdosed assault rifle, first person: a pink streak at the crosshair, the pink glow on the rifle and the banner (frame 43) | [05-overdosed-tinted-bullets.png](story-042-projectile-bullets/05-overdosed-tinted-bullets.png) | `src/run/game_bullets_overdose.tscn` |
| The streak in each shot, enlarged | [06-streak-close-ups.png](story-042-projectile-bullets/06-streak-close-ups.png) | — |

- In each shot the tree is paused just after the frame is drawn, so the streaks are caught mid-flight.
- The enemy streak reads pale over the zone's grey grade; out of a zone it is orange.

**Capture logs.** `capture-<scene>.txt` has the `CAPTURE` lines: every bullet's position, speed × zone scale and time scale per physics frame, the movie frame, and the frame the pause took.

## Probe

`.scratch/probes/p042.gd`, run on the final code.
- The probe sets the physics rate to the measured frame rate, so the 30 and 144 runs really step bullets at 30 and 144 Hz.
- The `-phys60` runs keep the project's 60 Hz instead.

| Run | Result |
|---|---|
| 60 fps (includes perf) | 45 of 45, 0 SCRIPT ERROR ([probe-60.txt](story-042-projectile-bullets/probe-60.txt)) |
| 30 fps | 44 of 44 ([probe-30.txt](story-042-projectile-bullets/probe-30.txt)) |
| 144 fps | 44 of 44 ([probe-144.txt](story-042-projectile-bullets/probe-144.txt)) |
| 30 and 144 fps, physics kept at 60 Hz | 44 of 44 each ([probe-30-phys60.txt](story-042-projectile-bullets/probe-30-phys60.txt), [probe-144-phys60.txt](story-042-projectile-bullets/probe-144-phys60.txt)) |

| Check | Result (60 fps run) |
|---|---|
| No tunnelling through a 2 cm wall at 30 m | Pistol, marksman and a 2000 m/s bullet all end at z -29.99 (the wall's face) at 30, 60 and 144 Hz. An enemy behind the wall takes nothing |
| Same point as the old ray | 0.009 mm apart at 24.6 m; `shot_hit` comes 12 ticks (0.200 s) after the pull (24.6 m / 120 = 0.205 s) |
| Pierce (the eight story-032 checks) | [24.0], [16.8], [16.8]; the cap stops it before the 4th; a wall stops it; a LINE gun doesn't pierce; the armoured boss takes 7.2 and stops it; the Overdosed shotgun [8, 8, 8, 0] |
| Dead body, shot closing | A bullet into a dead body is not damageable; `shot_landed` fires once, after the last pellet ends |
| Hit context | Switching guns mid-flight still credits the firing gun (marksman push 2.50 with the SMG in hand); a gun tossed mid-flight still lands its bullet |
| Points | Two overlapping SMG shots pay twice; 8 pellet hits on one enemy pay once; the old `record_hit` + `close_shot` still pay |
| Dodging | A hit arrives 0.233 s after the pull at 14.6 m (flight 0.243 s, within a tick); 1.5 m sideways right after the pull = no hit; the arc's source is the enemy's position at the pull; an enemy in the path takes nothing |
| Zone speed and edge | 120.000 → 36.000 → 120.000 m/s (worst step error 0.0004 %); total travel exactly 200 m; enemy 60 → 18; the player's own zone slows the player's bullets |
| Pause and hitstop | 0 m moved over 5 paused ticks; `Engine.time_scale` 0.1 gives a 0.1000 step ratio |
| No stray bullets | Level change 15 → 0 with no hit after; run end 23 → 0; scene reload frees the old Bullets and the new one hits |
| Live cap | 300 fired, never above 256, oldest shots go first, all 30 shots land |
| Grenade (story 035 core) | The launcher fires a grenade and no bullet; the blast relays and closes with one shot id |
| Perf: plaza, wave-12 scaling | 13 enemies (4 pistol, 4 shotgun, 4 SMG, the boss) firing 180 bullets; the player fired the LMG for 5 s then the shotgun for 5 s. Average frame 2.2 ms, worst 5.6 ms, peak 30 live. **Headless: CPU only, no GPU cost** |

## Regressions

All on the final code ([folder](story-042-projectile-bullets/)):

| Story | Check | Result |
|---|---|---|
| 037 | Zones | 32 of 32 |
| 038 | Upgrade cards, real time | 84 of 86, 2 need a window: matches its retained result |
| 039 | Props | 65 pass, 2 not run (frame time needs xvfb), 0 fail |
| 040 | Doors | 24 pass, 0 fail |
| 041 | Sway | 26 of 26 |

- The 039 and 040 probes now wait for `shot_landed` after a shot, and 040 counts hits from the player's `hit_taken`.
- The story 032 and 035 probe scripts are no longer on disk. Their pierce and grenade rules are re-checked in p042 sections 3 and 8.
- Every run prints "N resources still in use at exit". A plain 600-frame game-scene run of the last commit (b991551) prints the same lines (sounds still playing at quit), so they are not from this story.

**Stamp.** [stamp.txt](story-042-projectile-bullets/stamp.txt).

## How it was built

- **One owner.** `src/weapons/bullets.gd` (`Bullets`, a node in `game.tscn`) holds every bullet. Scenes without one get one on the first shot.
  - **Stepping:** each physics tick it moves each bullet by speed × step × the zone scale at the bullet, and sweeps a ray over the move.
  - **Drawing:** one MultiMesh draws every streak.
  - **Clearing:** it clears on run end and on a level change.
  - **Live cap:** 256, set in data; the oldest bullet goes first.
- **Hits after the pull.**
  - `WeaponHolder.shot_landed(data, shot_id)` closes a trigger pull when its last bullet ends.
  - Points and the per-shot impact-sound caps now close on it, per pull, so overlapping shots stay apart.
  - While a hit is relayed, `get_hit_gun_data()`, `get_hit_pushback()` and the new `get_hit_shot_id()` answer for the bullet's own gun.
- **Overdose.**
  - The tracers are replaced by the tinted streak.
  - The exit blood of a pierce is spawned as the bullet goes through.
  - The six old tracer settings are removed, by Abdul's choice.
- **Enemies.**
  - `EnemyBase._fire_bullet` fires from the muzzle with today's aim.
  - `shot_fired()` no longer carries a hit result.
  - `fire_once()` returns the bullets launched.
  - The enemy tracer and its five settings are removed, and the muzzle flash stays.
- **Data.**
  - `bullet_speed`, `bullet_color` and `bullet_width` on every gun (`GunData`, `RangedGunData`).
  - `assets/data/weapons/bullet_look.tres` (`BulletLookData`): streak seconds, min and max length, muzzle-join distance, live cap, and the enemy fallback.
- **Engine check** (godot-gdscript-specialist, report only):
  - Nothing breaks a criterion and no 4.5–4.7 API change applies.
  - It found that a body moving onto a bullet's stopping point between ticks would be missed. Fixed: rays hit bodies they start inside, with the normal falling back to the bullet's direction. A throwaway check proved both cases.
  - Its other notes are listed below.

## Known limits (for Abdul's play)

- **Streak stepping.** Streaks are drawn where the last physics tick (60 Hz) left them, with no smoothing. On a 144 Hz screen they may step slightly, as the grenade already does.
- **Zone edge timing.** A bullet changes speed at a zone's edge within one physics tick, up to 2 m late at 120 m/s, as the grenade does.
- **Starting inside a prop.** A bullet that starts inside a solid prop, such as an enemy muzzle poking through a pillar, now stops there instead of passing through.
- **Low enemy shots.** Enemy shots leave the gun at about hip height and angle up to the chest, as the old ray did. Canteen tables now visibly stop some of them.
- **Old Overdose capture.** The story 032 capture `game_overdose_pierce_side.tscn` showed the old tracer, so it no longer shows a line.
- **Perf limits.** Perf was measured headless (CPU only). The 256-bullet cap was checked for count, not for frame time.

## Sign-off

The feel criterion: *"Out of a zone, shooting feels as immediate as today. Inside one, bullets crawl visibly, and dodging an enemy shot there feels like a movie moment."*

- [ ] Out of a zone, shooting feels as immediate as before
- [ ] Inside a zone, bullets crawl visibly
- [ ] Dodging a slowed enemy shot feels like a movie moment
- [ ] The streak look (colours, width, length) is right, or changes are listed below

**Approved by:** _______ **Date:** _______

Changes wanted:
