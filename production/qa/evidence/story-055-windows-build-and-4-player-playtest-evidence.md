# Story 055: Windows build with Steam and a 4-player playtest: evidence (partial)

> **Story**: `production/epics/multiplayer/story-055-windows-build-and-4-player-playtest.md`
> **Captured**: 2026-12-15, Godot 4.7.2 (official Linux build) with the Windows export templates 4.7.2.stable.

## The Windows build (cloud part)

- `export_presets.cfg`: one preset, "Windows Desktop (development)", Windows x86_64.
  - It embeds the pack in the exe and keeps a console wrapper.
  - It leaves out `production`, `docs`, `design`, `tests`, `tools`, `prototypes`, `studio-tests` and `.claude`.
  - It uses Direct3D 12, as `project.godot` does.
  - It writes to `build/windows/SleeperAgent.exe` (git ignores `build/` and `*.exe`).
- `--export-debug` and `--export-release` both finish with no export errors. Each export puts GodotSteam's Windows DLL for its mode and `steam_api64.dll` next to the exe:
  - debug: `SleeperAgent.exe` (114 MB), `SleeperAgent.console.exe`, `libgodotsteam.windows.template_debug.x86_64.dll`, `steam_api64.dll`;
  - release: `SleeperAgent.exe`, `libgodotsteam.windows.template_release.x86_64.dll`, `steam_api64.dll`.
- The exe can't be run in the cloud (Linux), so "starts through Steam, reaches the menu" and "plays solo without Steam" are not seen on this build. Without Steam, solo already works from the editor build (story 044).
- To make the build on your PC: open the project, Project > Export > Windows Desktop (development), Export Project. Godot needs the 4.7.2 export templates (Editor > Manage Export Templates).

## Playtest, frame rate, network use, drift, lag

Not done. The only record is Abdul's report that a 4-player Steam game with 3 friends went fine: `production/qa/playtest-2026-12-15-coop.md`.
