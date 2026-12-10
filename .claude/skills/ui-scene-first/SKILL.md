---
name: ui-scene-first
description: "Builds Godot UI with its layout in .tscn scenes the person can edit in the editor; scripts only update values. Anything spawned at runtime gets its own item scene. Use when making or changing a HUD, menu, panel, popup or other Control UI, or moving script-built UI into a scene."
argument-hint: "[new <what> | convert <script path>]"
user-invocable: true
allowed-tools: Read, Glob, Grep, Write, Edit, Bash, AskUserQuestion
model: sonnet
---

# UI Scene First

The person edits UI in the Godot editor. If a node can exist in a scene, it lives
in the scene. Scripts find nodes and change their values; they do not build layout.

## The rules

1. **Layout lives in the scene.** Every Control, container, label, icon and panel
   the player sees is a node in a `.tscn`. No `Control.new()` + `add_child()` for layout.
2. **Spawned UI has its own scene.** When the count is unknown at edit time (list
   rows, popups, damage numbers), make an item scene (`*_item.tscn`) and
   `instantiate()` it into a container that is itself a node in the parent scene.
   When the count is small and fixed, put every one in the scene and hide the unused.
   Optional: a placeholder instance in the container for the editor, freed in
   `_ready()` when `not Engine.is_editor_hint()`.
3. **Scripts reach nodes by `%UniqueName`** or an `@export` node reference. Never
   `$A/B/C` or `get_child(i)`: moving a node in the editor must not break the script.
4. **Custom drawing stays in code; the node stays in the scene.** A Control that
   uses `_draw()` gets `@tool` so it renders in the editor. Code that touches game
   state, signals, autoloads or other scenes sits behind `Engine.is_editor_hint()`.
5. **Positions that follow the game** (over an enemy, on a 3D point) are set in
   code. Only the position; the look stays in the scene.
6. **Scaling comes from the project.** Read the stretch settings in `project.godot`
   and use anchors and containers. A script that computes a scale factor or
   rebuilds on `size_changed` is layout that belongs in the scene.
7. **Style lives in a Theme `.tres`** (with type variations), not per-node
   overrides. Timing and behaviour values stay in the system's data `.tres`.
8. **Fixed animation goes in an AnimationPlayer** in the scene. A Tween in code
   only when the target is a runtime value (count up to N, punch on change).

Spawn order: `instantiate()` → `container.add_child(item)` → `item.setup(data)`.
`@onready` vars are null before `add_child`.

A piece that cannot follow these rules stays in code, and the report names it and why.

## Phase 1: What are we making

- `new <what>`: read its design (GDD, UX spec or brief) and the nearest existing
  UI scene for conventions.
- `convert <script>`: list every node the script builds and every value it sets at
  runtime. Run the game and save a **before** screenshot to `production/qa/evidence/`.
- No argument: ask which.

## Phase 2: Plan the tree

Write the scene tree: names, types, which nodes are `%Unique`, which are item
scenes, which need `@tool`, and what the script updates. Give the rule number for
each piece kept in code. Show it and get approval before writing anything.

## Phase 3: Build

Ask "May I write [file list]?" and wait for a yes.

- **Editor connected** (the godot-ai tools respond): build through them so the
  editor writes the scene.
- **Not connected:** hand-write the `.tscn` under `.claude/rules/scene-files.md`,
  then run `godot --headless --path . --import`. The report says the editor was
  not connected.

Item scenes first, then the parent scene, then scripts. In a conversion, delete
the build code the scene replaces.

## Phase 4: See it

1. Open the scene in the editor and screenshot it. All UI must be visible,
   custom-drawn parts included. Blank areas mean a missing `@tool`.
2. Run the game and save a screenshot to `production/qa/evidence/`
   (`.claude/docs/run-and-observe.md`). In a conversion, list every difference
   from the before shot.
3. Resize to a wide and a narrow window; nothing overlaps or leaves the screen.

A step that could not run is reported **NOT SEEN** with the reason, never as passed.

## Phase 5: Report

Files written · nodes in scene · pieces in code with their rule number ·
Phase 4 results, each SEEN or NOT SEEN · differences from the before shot.

Next step: `/code-review` on the scripts, or `/ux-review` if this screen has a UX spec.
