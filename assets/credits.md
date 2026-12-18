# Asset credits

Assets brought over from the Unity version of Last Dose (`fps-substance`) on 2026-11-25. The full per-file list,
with each file's Unity source, is `docs/port/unity-asset-inventory.md`. The Unity project's own credits file, with every
download date, trim and conversion, is kept at `docs/port/unity-reference/CREDITS-unity.md`.

## Made for this game

| Folder | Made by | Notes |
|---|---|---|
| `art/enemies/`, `art/levels/`, `art/props/`, `art/weapons/`, `art/textures/` | gankdroid | Enemy model and skins with their animations, the canteen, plaza and carpark, pickups and the held coffee and cigarette, the eight guns and the launcher's grenade (in the hands, in the slot machine and held by enemies), the slot machine's body, lever and two luck buttons, the vending machine with its coffee and cigarette panels, the ammo box and its lid, their textures |
| `art/ui/hud/` | TakeMeGH, gankdroid | HUD faces, digit glyphs, icons, pulse strip and bevel tile (TakeMeGH); the green frame's white bevel and the redrawn heart icon and pulse strip (gankdroid) |
| `audio/music/`, `audio/sfx/` | navisraditya (with TakeMeGH) | Combat and boss music; gunshots, consume, heart-rate, footstep, landing, enemy death and substance sounds |
| `audio/sfx/synth/`, `audio/sfx/placeholder/` | synthesised for this project by script | No recorded audio; no licence needed |

These are the team's own work. They are not CC0 unless the team says so.

## Fonts

| File | Font and author | Licence |
|---|---|---|
| `fonts/liberation_sans.ttf` | Liberation Sans (Red Hat), shipped with Unity TextMesh Pro | SIL Open Font License 1.1: the licence text `fonts/liberation_sans_ofl.txt` must ship with the game |
| `art/fonts/Jersey_10/Jersey10-Regular.ttf` | Jersey 10, The Soft Type Project Authors (https://github.com/scfried/soft-type-jersey); the HUD's font through `data/ui/hud_theme.tres` | SIL Open Font License 1.1: the licence text `art/fonts/Jersey_10/OFL.txt` must ship with the game |
| `art/fonts/Tiny5/` (16 static weights and 2 variable fonts) | Tiny5, The Tiny5 Project Authors (https://github.com/Gissio/font_tiny5); in the project, not used by the game yet | SIL Open Font License 1.1: the licence text `art/fonts/Tiny5/OFL.txt` must ship with the game |

## Third-party (all CC0 1.0, public domain)

No credit is required for CC0; it is given anyway. Licence: https://creativecommons.org/publicdomain/zero/1.0/

| Folder under `third_party/` | Pack and author | Source |
|---|---|---|
| `drillimpact_psx_first_person_arms/` | "PSX First Person Arms" v1.1.0 by Drillimpact | https://drillimpact.itch.io/psx-first-person-arms-free |
| `free_firearm_sound_library/` | "The Free Firearm Sound Library" by Ben Jaszczak, Brian Nelson, Kevin Heras and Matthew Nanney | https://opengameart.org/content/the-free-firearm-sound-library |
| `independent_nu_extreme_splatter/` | "2 wooden squish splatter sequences" by Independent.nu (Ljudbank), posted by qubodup | https://opengameart.org/node/2549 |
| `independent_nu_wet_squish/` | "8 wet squish, slurp impacts" by Independent.nu (Ljudbank), posted by qubodup | https://opengameart.org/content/8-wet-squish-slurp-impacts |
| `kenney_particle_pack/` | "Particle Pack" by Kenney Vleugels (kenney.nl) | https://kenney.nl/assets/particle-pack |
| `lfa_equipment_clicks/` | "equipment clicks III" by LFA | https://opengameart.org/content/equipment-clicks-iii |
| `quaternius_poly_pizza/` | "Grenade Launcher" by Quaternius, on Poly Pizza | https://poly.pizza/m/ZKvWhvu4tV ("Public Domain (CC0)"). `Grenade_Launcher.glb` (68,944 bytes, sha256 `405eeac7...fe5409c`) is the page's GLB file (`static.poly.pizza/bcbc44eb-76f2-4282-8817-7c81fa0d5eb4.glb`), downloaded 2026-12-10 for story 035, unchanged; its import swaps in the project's own materials (`assets/art/weapons/grenade_launcher/*.tres`). **Not used by the game since 2026-12-15** (stories 056-060 moved every gun to gankdroid's models); the files stay in the project until story 063 retires them |
| `quaternius_ultimate_gun_pack/` | "50+ LowPoly Guns" (Ultimate Gun Pack) by Quaternius | https://opengameart.org/content/low-poly-guns-pack (also https://quaternius.itch.io/50-lowpoly-guns, "CC0"). `Pistol_1.fbx`, `Shotgun_1.fbx` came over from Unity; `Revolver_3.fbx`, `AssaultRifle2_1.fbx`, `Bullpup_2.fbx`, `SniperRifle_4.fbx` (story 028: revolver, assault rifle, LMG, marksman; the pack has no LMG, so the LMG uses a bullpup) are from `FBX/` of `ultimate_gun_pack_by_quaternius.zip` (7,375,704 bytes), downloaded 2026-11-30, unchanged. **Not used by the game since 2026-12-15** (stories 056-060 moved every gun to gankdroid's models); the files stay in the project until story 063 retires them |
| `rubberduck_breaking_falling_hit/` | "75 CC0 breaking / falling / hit SFX" by rubberduck | https://opengameart.org/content/75-cc0-breaking-falling-hit-sfx |
| `springy_springo_gun_reload/` | "Gun reload sounds" by SpringySpringo | https://opengameart.org/content/gun-reload-sounds |
| `zer0sol_handgun_reload/` | "Handgun Reload Sound Effect" by zer0_sol | https://opengameart.org/content/handgun-reload-sound-effect |
| `zer0sol_shotgun_reload/` | "Shotgun Reload Sound effects" by zer0_sol | https://opengameart.org/content/shotgun-reload-sound-effects |

Several OpenGameArt sound packs shipped with no licence file of their own; their CC0 status rests on the source pages
above (the Unity credits file says which).

When you add an asset, add its row here.
