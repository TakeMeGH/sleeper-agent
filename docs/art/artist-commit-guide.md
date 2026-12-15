# What to commit: a note for the artist

One page. Read it before each commit to the `art` branch.

Building a map? Use the level kit: `docs/art/level-kit-guide.md`.

## Commit these

- **Your art** under `assets/art/`: `.glb`, `.fbx`, textures, and the `.import` file Godot makes next to each one.
- **The PNGs Godot pulls out of a GLB** (for example `Pistol_sa_texture_pistol.png`). The game uses them: the enemies' guns use `Pistol_sa_texture_pistol.png` through `assets/art/materials/enemy_guns_a.tres`. Keep their names.
- **Your level scenes**, for example `src/levels/carpark.tscn`.
- **New `.uid` files** that Godot makes next to new scripts or resources. Never edit or delete one.

## Do not commit these

- **`assets/data/` files you did not mean to change.** Opening a scene makes the editor re-save data files. In the `art` merge, 16 of them came back re-saved, and some lists were written as `null`. That would have emptied them in the game. Put them back before you commit (see below).
- **`project.godot`, `src/run/game.tscn` and other game scenes**, unless we agreed on the change first.
- **Working files**, such as UV layout sheets (`Grenade Launcher.png`) or `.blend` files. Keep them outside the project folder. Anything inside it is imported and goes into the build.

## Before every commit

1. Run `git status`.
2. For each file you did not mean to change, put it back: `git restore <file>`.
3. Look at what is left with `git diff --stat`. It should be only your art, its `.import` files and your level.

## When you make a gun or a level

- **Guns:** export facing the same way and at the same size as the ones in the game now. If you change either, tell us: each gun's place in the hand is tuned to it. A part that should move on its own, like the launcher's drum or a magazine, must be its own object, with its origin on the point it turns or slides on.
- **Levels:** a mesh gets a collider only when its node, or the node above it under `NavigationRegion3D`, is in the `generated_collision` group. Floors, walls and ramps need it. Enemies walk on the navmesh that Godot builds from these meshes. A gap or a low beam (for example a gate's barrier arm lower than 1.75 m) splits it, and enemies on the other side can't reach the player.
