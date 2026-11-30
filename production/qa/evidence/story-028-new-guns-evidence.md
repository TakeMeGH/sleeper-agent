# Story 028: New guns: visual and feel evidence

> **Story**: `production/epics/last-dose/story-028-new-guns.md`
> **Type**: Visual/Feel
> **Captured**: 2026-11-30, Godot 4.7.2, windowed 1280x720 (Movie Maker, `.scratch/capture.sh`); 01-06 re-captured 2026-11-30 with the Quaternius models
> **Status**: signed off 2026-11-30 (feel, sound and grip on the placeholders; the real models after trying them)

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
6. **Own model, mount, grip, no clipping** (covered in stills). Each gun now has its own Quaternius model: `Revolver_3`, `AssaultRifle2_1` (M4), `Bullpup_2` (the pack has no LMG) and `SniperRifle_4`, in `assets/third_party/quaternius_ultimate_gun_pack/`. Each is turned barrel-forward (`model_fix_degrees` 0, 90, 0) and its grip is put where the reference gun's grip sits, so the existing hand pose holds it: the revolver on the pistol's grip (bottom y -0.069, scale 0.17), the rifle and LMG on the SMG's (bottom y -0.086, scales 0.16 and 0.15), the marksman's stock wrist on the shotgun's (scale 0.13). Muzzle offsets moved to each model's tip. Screenshots 01-06 show each gun in hand at the same angle and framing as the pistol, SMG and shotgun, with no near-plane clipping. The pack's colours are linear values the FBX importer reads as sRGB (near black); `src/editor/linear_albedo_post_import.gd` converts them at import, so the box and the tossed gun show them too.
7. **Reload motion and sounds** (partly). Revolver reuses the shotgun shell loop; the others reuse the SMG or pistol timeline. Sound parts are in data. Not captured in motion; by ear and hand: DEFERRED.
8. **Short name, HUD label, rarity, weight** (covered). Screenshots 01-06 show REVOLVER, RIFLE, LMG, MARKSMAN in the slot row.
9. **Every value in data** (covered). One small code change: `GunAudioData` and `SfxPlayer` gained `shot/tail/thump_pitch_scale` (default 1.0).

## Known gaps

- The LMG is a bullpup model (the pack has no LMG); it reads big and heavy but is not a belt-fed gun.
- The Quaternius grips are short for the arms' hand, so the guns are scaled up to fit it: the revolver is about 1.5x the pistol's length, and the rifles' stocks run off the lower right of the screen.
- The free hand's reload keys and the magazine/shell props were not refitted to the new models; reload motion is not captured.
- The grip was signed off on the placeholders; the hand on the new models is seen only in these stills.
- The weapon box shows the new models with their own colours (checked with a scratch capture driver, not retained); `assets/art/materials/gun_*.tres` (the old tints) are now unused.
- Revolver's reload keys are the shotgun's pump-finish timeline, and the pistol/shotgun reload sounds are reused: both are placeholders. Revolver insert cycle is 0.55 s, equal to its shell_load_time.
- Sounds are pitch and layer variants of the pistol, SMG and shotgun layers. Reload sounds reuse existing clips.
- Regressions: p024 108/108, p025 41/41, p026 68/72 (earlier run; 2 beyond the 2 known navmesh failures, not re-run), p027 47/49 after the fix round (2 known navmesh); p027's pool checks pass again. After the model swap: p028 41/41, p025 41/41, p027 47/49 (the same 2 navmesh failures).

## Sign-off

- [x] Approved: feel, sound and grip by hand and ear (TakeMeGH, 2026-11-30, at `/story-done`)
- [x] Real Quaternius models in place (TakeMeGH, 2026-11-30, tried in the game, then "commit it and close it")

Values the build chose (gun stats, box weights, sound recipes): kept by TakeMeGH, 2026-11-30. The model choices and fit were kept on the same "close it" after trying them. All are recorded on the story.
