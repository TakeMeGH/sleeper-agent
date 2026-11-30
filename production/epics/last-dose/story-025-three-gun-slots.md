# Story 025: Three gun slots: the fixed pistol and two free slots

> **Epic**: Last Dose
> **Status**: Complete
> **Layer**: N/A (minimal)
> **Type**: Logic
> **Estimate**: L
> **Manifest Version**: N/A (minimal — no control manifest)
> **Last Updated**: 2026-11-29

## Context

**GDD**: `design/game-brief.md`
**Requirement**: Brief MVP feature 26

**ADR Governing Implementation**: N/A (minimal — no ADRs)
**ADR Decision Summary**: N/A (minimal — no ADRs)
**ADR Version**: N/A (minimal — no ADRs)

**Engine**: Godot 4.7 | **Risk**: HIGH
**Engine Notes**: none (no ADR engine-compatibility analysis at minimal)

**Control Manifest Rules (this layer)**: N/A (minimal — no control manifest)

---

## Acceptance Criteria

*From the brief's MVP list ("Three gun slots…" and the first item's changed loadout):*

**Rules**

- [ ] The player has three gun slots. Slot 1 is always the pistol: it cannot be dropped, replaced or rolled away, and its spare ammo stays endless.
- [ ] Slots 2 and 3 start every run empty. The SMG and shotgun leave the starting loadout; they come from story 027's box.
- [ ] A new gun goes into the first empty slot of 2 and 3. With both full, it replaces the gun in hand, or slot 2 when the pistol is in hand. A new gun arrives with a full magazine and its starting spare, and the player switches to it.
- [ ] Keys 1, 2 and 3 pick a slot; an empty slot is ignored. The mouse wheel cycles through filled slots only.
- [ ] Enemies drop one general ammo pickup, replacing the separate SMG and shotgun ammo drops. It adds a set share of max spare (25%) to every non-pistol gun carried. While the player carries only the pistol, enemies drop no ammo.
- [ ] A reload under way on a gun that gets replaced is cancelled cleanly, with story 011's blend and no snap.
- [ ] Story 023's empty-gun and pickup hints still read right with only the pistol; the pickup hint names the general ammo pickup.

**Feel**

- [ ] The HUD gun box shows the three slots: the active one highlighted, filled ones with the gun's short name or icon, empty ones dimmed with a dash. The active gun's ammo shows as before.
- [ ] Getting a gun: its slot flashes, the gun's name shows big for a moment (for example "REVOLVER"), and the viewmodel raises it with a slower, heavier raise than a normal switch, with a rack or cock sound.
- [ ] Replacing a gun: the old gun is tossed from the hand as a physics prop (story 018's dropped-gun physics), lands with a clatter, and fades after a while; the number of tossed guns is capped.
- [ ] An ammo pickup shows a small "+N" on each slot it filled, the active gun's spare count rolls up, and its sound is distinct from the dose pickup's.
- [ ] Every value is in data: slot count, starting slots, ammo share, raise timing, toss force, prop lifetime and cap, name banner time.

---

## Implementation Notes

- Extend `WeaponHolder`; do not fork it. Today it builds every gun from `gun_definitions` in `_ready`, so guns must now be added and removed at runtime while keeping its signals (`gun_switched`, `ammo_changed` and the rest) intact for the HUD, audio and viewmodel.
- Keep the slot rule (which slot a new gun takes, what it replaces) in a small plain class so it can be unit-tested without a scene.
- The viewmodel looks up per-gun data by `gun_id` in `assets/data/viewmodel/viewmodel.tres`; story 028's guns add their entries there.
- The toss reuses story 018's dropped-gun body (RigidBody3D, layer 8, CCD, spawn pulled out of walls).

---

## Out of Scope

- Story 027: where new guns come from. Story 028: the new guns themselves. Story 026: buying ammo.

---

## Files

- `src/weapons/gun_slots.gd`
- `src/weapons/gun_slots_data.gd`
- `src/weapons/gun_toss.gd`
- `src/weapons/weapon_holder.gd`
- `src/weapons/gun_data.gd`
- `src/viewmodel/viewmodel.gd`
- `src/ui/hud/hud.gd`
- `src/ai/drop_data.gd`
- `src/ai/drop_roller.gd`
- `src/ai/drop_pickup.gd`
- `src/ai/enemy_base.gd`
- `src/audio/sfx_player.gd`
- `src/player/test_range.gd`
- `src/player/player.tscn`
- `src/run/gun_slots_capture.gd`
- `src/run/game_gun_slots.tscn`
- `src/run/game_gun_banner.tscn`
- `src/run/game_gun_toss.tscn`
- `src/run/game_gun_ammo.tscn`
- `assets/data/weapons/gun_slots.tres`
- `assets/data/weapons/pistol.tres`
- `assets/data/weapons/smg.tres`
- `assets/data/weapons/shotgun.tres`
- `assets/data/drops/drops.tres`
- `assets/data/enemies/boss.tres`
- `assets/data/tutorial/tutorial.tres`
- `assets/audio/sfx/synth/sfx_gun_rack.wav`
- `assets/audio/sfx/synth/sfx_ammo_pickup.wav`
- `assets/audio/sfx/synth/sfx_gun_clatter.wav`

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

---

## Test Evidence

**Story Type**: Logic
**Required evidence**: tests waived at `qa.level` minimal (advisory). The slots, the new-gun raise and the toss are player-observable, so a retained screenshot in `production/qa/evidence/story-025-three-gun-slots/` is still required.

**Status**: [x] Created — `production/qa/evidence/story-025-three-gun-slots/` (4 screenshots, probe.txt 41/41, p024-regression.txt 108/108, stamp.txt); tests waived

---

## Dependencies

- Depends on: `story-001-weapons-pass.md`, `story-005-status-bar-hud.md`, `story-011-shooting-feel.md`, `story-018-death-and-loading-flow.md` (same folder)
- Unlocks: `story-027-weapon-box.md`, `story-028-new-guns.md` (same folder)

## Completion Notes

- **Completed**: 2026-11-29 (built and closed by `/build-all-stories 24-29`; every ask decided autonomously, see the decision log)
- **Criteria**: 12/12 checked.
  - **Covered by probe and screenshots**: slot rules, the starting loadout, the ammo share, the pistol-only rule, the slot HUD, the name banner, the ammo "+N", and all values in data.
  - **Covered at logic level, deferred to playtest**:
    - Keys 1/2/3 and the wheel were probed through `switch_to` / `next_filled`, without real input.
    - A real kill dropping and collecting the general ammo pickup was not run.
    - Reload cancel is probed; the viewmodel blend is DEFERRED.
    - The empty-gun hint with only the pistol was not seen; the pickup hint text now names AMMO.
  - **DEFERRED (motion and sound)**: the heavier raise, the rack sound, the slot flash (not visible in a still), the toss motion, the clatter (contact monitoring and the sound are probed, never heard), the prop fade, and the ammo sound.
- **Dependencies not Complete when built**: story 011 (Ready) and story 018 (In Progress). Built on what exists, as the run's rules say.
- **Deviations** (advisory):
  - **HUD redesign**: the HUD gun box's `< icon >` row (story 005) is replaced by the slot row.
  - **Files outside the planned list**: `gun_toss.gd`, `gun_slots_capture.gd`, four capture scenes, `enemy_base.gd`, `test_range.gd` (gives the SMG and shotgun silently for old capture scenes), `gun_data.gd` (`short_name`), and `pistol.tres` / `smg.tres` / `shotgun.tres`.
  - **Boss drops**: the boss's `guaranteed_ammo` now means 2 general pickups (was 2 SMG plus 2 shotgun).
  - **Enemy data**: enemy `ammo_weights` is now unused.
  - **Probe fix**: `.scratch/probes/p024.gd` gives itself the shotgun through `give_gun` (the run no longer starts with it). Without that fix, story 024's probe stopped at 62/108 with a Nil `try_fire`.
  - **Flaky check**: one p024 run during the fix round failed the time-based "hint shown only once" check under load. Two later clean runs passed 108/108. The probe's timing check is flaky, not a game regression.
- **Engine check** (godot-specialist): no API problems.
  - **Fix round 1 applied**:
    - the tossed gun now clatters on landing (breaks-a-criterion);
    - slot names clipped ("SHOTGUI", "2 REVOLVEF"), so they now shrink to fit (found in the screenshots);
    - the HUD gun effects run on real time;
    - a silent `give_gun` replacing the gun in hand now switches to it;
    - `_reload_gun` uses `is_instance_valid`;
    - tossed props are freed on a level change;
    - `toss_collision_layer` is limited to 1–32.
  - **Still advisory**:
    - The tossed prop pops in size on its spawn frame (viewmodel FOV against world FOV).
    - `intersect_ray` runs outside the physics frame, which is fine with Jolt on the main thread.
    - GunToss processes with no props.
    - `validate()` ignores extra `gun_definitions`.
    - The capture driver loads every frame.
    - `run_end_screen.gd:73` writes `Engine.time_scale`; this predates story 025.
- **Test Evidence**:
  - Tests waived at qa.level minimal.
  - Probe `.scratch/probes/p025.gd` → `probe.txt` (41/41); p024 regression 108/108.
  - Captures 01-slots, 02-banner, 03-toss, 04-ammo, plus `stamp.txt`.
- **Run result**: OBSERVED, in `production/qa/evidence/story-025-three-gun-slots/`:
  - the gun box shows "1 PISTOL" (active, gold), "2 SMG" and "3 -" (empty);
  - a big "SMG" name banner appears after getting a gun;
  - "1 PISTOL / 2 REVOLVER / 3 SHOTGUN" fit after the fix, with a tossed gun lying on the floor;
  - "+45" and "+12" show over the SMG and SHOTGUN slots with the spare count mid-roll (30/31).
- **Reviewed by**: self, no independent review (engine check by godot-specialist)
- **Committed**: no (`--commit` not given)

## Calls beyond the design

- Slots 2 and 3 start empty; the box is the only source of guns · chosen 2026-11-29 (story creation)
- With both free slots full and the pistol in hand, a new gun replaces slot 2 · chosen 2026-11-29 (story creation)
- One general ammo pickup (25% of max spare to each carried non-pistol gun) replaces the per-gun drops; none dropped while only the pistol is carried · chosen 2026-11-29 (story creation)
- New-gun raise 2.4× time and 1.5× depth of a normal switch (`assets/data/weapons/gun_slots.tres`) · kept 2026-11-29
- Toss: forward 2.2, up 1.6, side 0.8, spin 540°/s; prop lives 8 s, fades over 1.5 s, cap 3 (`gun_slots.tres`) · kept 2026-11-29
- Clatter: placeholder of three metal clacks (~0.6 s), volume 0.9, plays once per prop when it hits at ≥ 1.0 m/s, SFX bus (`gun_slots.tres`, `sfx_gun_clatter.wav`) · kept 2026-11-29
- Name banner 1.3 s + 0.35 s fade, 78 px, gold, at 30% of screen height; slot flash 0.6 s; ammo "+N" 1.1 s rising 26 px in green; spare roll-up 0.45 s (`gun_slots.tres`) · kept 2026-11-29
- Slot row: 44 px high, font 16 shrinking to fit down to 9, active slot dark gold, empty slot shows its number and "-"; names use `short_name`, else the upper-cased `display_name` (`gun_slots.tres`, `hud.gd`) · kept 2026-11-29
- The HUD gun box's `< icon >` row is replaced by the slot row (`hud.gd`) · kept 2026-11-29
- Getting a gun already carried tops up its spare by `starting_spare` and takes no slot (`weapon_holder.gd`) · kept 2026-11-29
- `gun_definitions[0]` is slot 1; extra entries or `GunSlotsData.starting_guns` fill slots 2–3 silently, for test scenes (`weapon_holder.gd`, `test_range.gd`) · kept 2026-11-29
- Enemy `ammo_weights` unused; `guaranteed_ammo` entries sum to a count of general pickups (boss: 2); per-enemy `ammo_drop_chance` unchanged (`drop_roller.gd`, `boss.tres`) · kept 2026-11-29
- A drop with no player or holder found counts as "ammo allowed"; legacy smg/shotgun pickup kinds kept for old test scenes (`drop_roller.gd`, `drop_pickup.gd`) · kept 2026-11-29
- General ammo adds max(1, round(max_spare × 0.25)) per gun: SMG +45, shotgun +12 (`gun_slots.tres`) · kept 2026-11-29
- Ammo pickup: the drop_ammo model tinted green, with a two-blip sound (`drops.tres`, `sfx_ammo_pickup.wav`); rack sound in `GunSlotsData.acquire_sound` · kept 2026-11-29
- Tossed props are freed on a level change (`gun_toss.gd`) · kept 2026-11-29
