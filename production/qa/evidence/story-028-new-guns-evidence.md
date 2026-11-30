# Story 028: New guns: visual and feel evidence

> **Story**: `production/epics/last-dose/story-028-new-guns.md`
> **Type**: Visual/Feel
> **Captured**: 2026-11-30, Godot 4.7.2, windowed 1280x720 (Movie Maker, `.scratch/capture.sh`)
> **Status**: waiting on sign-off

## Screenshots

| Shot | File | Scene |
|---|---|---|
| Revolver held | [01-revolver.png](story-028-new-guns/01-revolver.png) | `src/player/test_range_gun_revolver.tscn` |
| Assault rifle held | [02-assault-rifle.png](story-028-new-guns/02-assault-rifle.png) | `src/player/test_range_gun_assault_rifle.tscn` |
| LMG held | [03-lmg.png](story-028-new-guns/03-lmg.png) | `src/player/test_range_gun_lmg.tscn` |
| Marksman rifle held | [04-marksman.png](story-028-new-guns/04-marksman.png) | `src/player/test_range_gun_marksman.tscn` |
| LMG mid-burst (91/100 left, hit marker) | [05-lmg-firing.png](story-028-new-guns/05-lmg-firing.png) | `src/player/test_range_gun_lmg_firing.tscn` |
| HUD slot row: PISTOL / LMG / REVOLVER | [06-slots.png](story-028-new-guns/06-slots.png) | `src/player/test_range_gun_slots.tscn` |

Probe: [probe.txt](story-028-new-guns/probe.txt) (41/41). Stamp: [stamp.txt](story-028-new-guns/stamp.txt).

## Shots to kill (close range, every pellet hits, `.scratch/probes/p028.gd`)

| Gun | melee 50 | ranged_pistol 35 | ranged_shotgun 50 | ranged_smg 30 | boss 600 + 300 armour |
|---|---|---|---|---|---|
| pistol | 2 | 2 | 2 | 2 | 36 |
| smg | 5 | 3 | 5 | 3 | 75 |
| shotgun | 1 | 1 | 1 | 1 | 8 |
| revolver | 2 | 1 | 2 | 1 | 23 |
| assault rifle | 3 | 2 | 3 | 2 | 45 |
| LMG | 4 | 3 | 4 | 3 | 65 |
| marksman | 1 | 1 | 1 | 1 | 12 |

Roles: shotgun wins at point blank, marksman one-shots at range with a 5-round magazine, revolver is burst-per-shot with a round-by-round reload, the rifle is the accurate mid-range stream, the LMG trades damage per shot for a 100-round magazine and a 5.5 s reload.

## Review notes per criterion

1. **Four guns, data, in the box, not carried by enemies** (covered). `assets/data/weapons/{revolver,assault_rifle,lmg,marksman_rifle}.tres`; pool entries in `weapon_box.tres`; none in the starting loadout; enemy data untouched.
2. **Roles and shots-to-kill table** (covered, above).
3. **Limited spare, general ammo pickup and crate** (covered by probe: add_general_ammo stays under max_spare; fill_spare_in_hand reaches max_spare).
4. **Hits, points, heart-rate aim effects the same** (covered). The marksman now has a 0.25 degree base spread so the heart-rate spread multiplier applies to it. No code special-cases these gun ids (grep of `src`: only the legacy drop-pickup kinds `smg`/`shotgun`).
5. **Own recoil, kick, shake, flash, shot sound** (partly). Values are in `gun_feel.tres` and `audio_config.tres`; the LMG kick climbs by its per-shot kick up to a high cap (6.5 deg) and recovers over 0.9 s, using the existing accumulator, no code. Sound and feel by ear and hand: DEFERRED.
6. **Own model, mount, grip, no clipping** (partly). Screenshots 01-06 show each gun held with no near-plane clipping. Models are placeholders (the existing enemy FBXs, rescaled). Tints are now emission-based (blue-steel revolver, green rifle, orange-red LMG, tan marksman), so the guns read apart in first person; the emission flattens the texture detail.
7. **Reload motion and sounds** (partly). Revolver reuses the shotgun shell loop; the others reuse the SMG or pistol timeline. Sound parts are in data. Not captured in motion; by ear and hand: DEFERRED.
8. **Short name, HUD label, rarity, weight** (covered). Screenshots 01-06 show REVOLVER, RIFLE, LMG, MARKSMAN in the slot row.
9. **Every value in data** (covered). One small code change: `GunAudioData` and `SfxPlayer` gained `shot/tail/thump_pitch_scale` (default 1.0).

## Known gaps

- Quaternius models not used (the full pack is not downloaded); placeholders stay open for the model criterion.
- Tints are flat colour washes; real models replace them.
- Revolver reads as a large slab raised high; a real revolver model and grip pass are needed.
- Revolver's reload keys are the shotgun's pump-finish timeline, and the pistol/shotgun reload sounds are reused: both are placeholders. Revolver insert cycle is 0.55 s, equal to its shell_load_time.
- Sounds are pitch and layer variants of the pistol, SMG and shotgun layers. Reload sounds reuse existing clips.
- Regressions: p024 108/108, p025 41/41, p026 68/72 (earlier run; 2 beyond the 2 known navmesh failures, not re-run), p027 47/49 after the fix round (2 known navmesh); p027's pool checks pass again.

## Sign-off

- [ ] Approved: feel, sound and grip by hand and ear (name, date)
- [ ] Real Quaternius models in place (name, date)
