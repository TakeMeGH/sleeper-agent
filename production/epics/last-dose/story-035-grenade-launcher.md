# Story 035: Grenade launcher: a Legendary gun whose grenades explode on impact

> **Epic**: Last Dose
> **Status**: Complete
> **Layer**: N/A (minimal)
> **Type**: Integration
> **Estimate**: L
> **Manifest Version**: N/A (minimal — no control manifest)
> **Last Updated**: 2026-12-13

## Context

**GDD**: `design/game-brief.md`
**Requirement**: Brief MVP feature 36 (added 2026-12-10)
*(Reference: the grenade launchers of Call of Duty: Zombies' mystery box, in spirit. The look, name and sounds are Last Dose's own.)*

**ADR Governing Implementation**: N/A (minimal — no ADRs)
**ADR Decision Summary**: N/A (minimal — no ADRs)
**ADR Version**: N/A (minimal — no ADRs)

**Engine**: Godot 4.7 | **Risk**: HIGH
**Engine Notes**: none (no ADR engine-compatibility analysis at minimal). The game has no projectile or explosion code yet: both are new.

**Control Manifest Rules (this layer)**: N/A (minimal — no control manifest)

---

## Acceptance Criteria

*From the brief's MVP list ("Grenade launcher…"):*

**Rules: the gun**

- [ ] A new player gun, the **grenade launcher**, with its own gun data. It is in the slot machine's pool only: never in the starting loadout, never carried by enemies.
- [ ] It is **T5 Legendary**, beside the LMG, and shares the orange tier colour. A pull that lands T5 picks the LMG or the launcher by weight, so at story 033's Tier Luck level 0 it never lands; it first becomes possible at Tier Luck level 1.
- [ ] Semi-automatic, a **6-round drum** loaded round by round (like the revolver and shotgun; a shot interrupts the reload). It uses limited spare ammo, filled by story 026's ammo crate, story 034's Max Ammo and winning it again at the machine.
- [ ] Heart-rate spread and tremor (story 002) bend the launch direction exactly as they bend a hitscan ray.
- [ ] Everything a carried gun does still works: switching, the slot row, tossing (story 025), the take and "UPGRADE" prompt (story 030).

**Rules: the grenade**

- [ ] Each shot launches one grenade that flies in an arc (a launch speed and gravity, in data). It is a visible object, not a hitscan ray.
- [ ] It explodes **on impact** with the first thing it touches: an enemy, a wall, the floor, a prop or a station. It never touches the player who fired it, pickups or triggers. If it touches nothing it explodes at the end of a maximum flight time.
- [ ] It flies on world time (story 016): in slow motion it slows down like enemies and physics; it is fired on player time like any other shot.
- [ ] It cannot pass through thin walls or enemies at speed: the whole path it travels each step is checked.
- [ ] A grenade already in flight still explodes and still pays points when its gun is switched, tossed or replaced. On a level change or restart, grenades in flight are removed without exploding.

**Rules: the blast**

- [ ] Every enemy within the **blast radius** takes one hit, however many colliders it has inside the radius.
  - Full damage inside an inner radius, falling off linearly to an edge fraction at the blast radius (values in data).
  - Walls and props block the blast: a target is hit only if a line from the blast centre reaches it. Other enemies do not block.
  - Each hit pushes the enemy away from the centre, scaled the same way as the damage.
  - Story 008's boss armour takes the hit as a normal hit.
- [ ] The blast pushes story 021's pushable props (tables) away from the centre.
- [ ] **Self-damage.** If the player who fired is within the radius and in line of the centre, the blast lowers their heart rate through the normal hit path, at the falloff damage × a self-damage factor (in data). The hit arc (story 015) points at the blast.
- [ ] Points (story 024): each enemy the blast hurts pays one hit, each one it kills pays a kill, and the heart bonus applies as for any shot.
- [ ] **Grades** (stories 030 and 032). Pair and line boost the blast damage and the spare, as for any gun. **Overdose** gives its damage, magazine (6 → 9) and spare boosts; piercing does not apply to grenades, and instead the blast radius grows by a factor in data.
- [ ] No gun beats every other gun at every range: up close, the launcher's own blast costs the player heart rate. The completion notes list its shots-to-kill on each enemy type (direct hit and at the blast's edge), next to story 028's table.

**Feel**

- [ ] **The shot**: a hollow, heavy thump; a strong single kick with a slow return (story 011's feel set); a puff of smoke at the muzzle instead of a big flash.
- [ ] **The flight**: the grenade is visible from the muzzle on, with a short smoke trail and a small blinking light, so the arc can be followed into the distance.
- [ ] **The blast**:
  - a bright flash and a light that fades, a fireball, smoke that hangs for a moment, and sparks and debris;
  - a scorch mark where it hit, which fades (with a cap on how many exist);
  - a camera shake by distance, felt beyond the blast radius;
  - a boom with a long tail: heavy and low up close, duller far away, and muffled in slow motion like other world sound (story 013).
- [ ] Enemies caught in the blast show the usual blood and are shoved away; the crosshair shows one hit marker per blast that hurt anything, and a kill marker if it killed.
- [ ] **Thrown bodies**: an enemy the blast kills is thrown up and away from the centre, tumbles once, lands and lies as a normal corpse. A kill at the edge still flies, lower. The boss is too heavy and falls where it stands. The throw speeds, the edge share and the tumble are in data.
- [ ] Its own model, viewmodel mount and grip: the arms hold it properly, nothing clips the near plane, it sits right through recoil. A reload motion that opens the drum and loads round by round, with reload sound parts timed to it.
- [ ] **At the machine**: its reel icon reads from 3–4 m and its silhouette is clearly different from the LMG's, since both sit on orange plates. The offer reads "LEGENDARY GRENADE LAUNCHER" (with " · PAIR", " · LINE" as for any gun), and the T5 sting plays.
- [ ] A short name for the HUD slot and the name banner ("LAUNCHER"), and the Overdose name "OVERDOSED GRENADE LAUNCHER".
- [ ] **Overdosed**: story 032's pulsing glow on the viewmodel, plus a grenade trail and a blast tinted in the Overdose colour.
- [ ] Every value is in data: the gun, the grenade's flight, the blast radii, damage, falloff, push and self-damage factor, the Overdose radius factor, the effects, sounds and shake.

---

## Implementation Notes

- **Projectile guns are opt-in.** Add an optional grenade resource to `GunData` (for example `projectile: GrenadeData`; null means hitscan). Every existing gun keeps `null` and does not change.
- **The shot.** In `Gun.try_fire`, a projectile gun spawns a grenade instead of calling `_fire_ray`. It uses the same spread and tremor on the direction, and reads damage through `get_damage()` so grade boosts apply. `pierce_count` is ignored for projectiles. Keep the blast radius factor on the `Gun` instance, never on the shared resource (story 030's rule for grades).
- **The grenade** is its own scene (`grenade.tscn`, editable in the editor). It moves itself in `_physics_process` on world time, and casts the segment it moved each step (ray or shape cast), so it cannot tunnel. It excludes the firing player's body.
- **The blast rule in a plain class** (for example `src/weapons/blast.gd`). Given a centre, the candidate bodies and a line-of-sight query, it returns each target's damage, direction and push. A probe can then check falloff, one hit per enemy, line of sight, self-damage and the Overdose radius without a scene.
- **Damage goes through the existing hit contracts**: `take_hit(damage, direction)` on enemies, and `take_hit(damage, direction, source_position)` on the player, so the heart rate and the hit arc already work.
- **Points and markers** must not depend on the gun still existing when the grenade lands (see the toss rule). Report blast hits through a signal on the grenade or the weapon holder, wired to what story 024's `shot_hit` feeds today.
- **The explosion** is its own scene (`explosion.tscn`) for the flash, light, particles, decal and sound. It frees itself (or is pooled) when done. Only one class writes `Engine.time_scale` (stories 006, 011, 016); the grenade and the explosion never do.
- **The machine needs only data**: a `WeaponBoxEntry` with tier 4 (T5) and a weight beside the LMG's 1.0. The reel icon renders from the world model, as story 030 does for every pool gun.
- **Model.** The project had no grenade launcher model (`assets/third_party/quaternius_ultimate_gun_pack/` holds 6 of the pack's models, none a launcher). At the person's request (2026-12-10) the build uses Quaternius's "Grenade Launcher" from Poly Pizza (CC0, https://poly.pizza/m/ZKvWhvu4tV), a revolving-drum launcher in the same flat-colour style, in `assets/third_party/quaternius_poly_pizza/` with its row in `assets/credits.md`.
- **Sounds.** The library has no explosion. Build the launch and the boom from the existing layers (pitch, layering, tails) until a real one is found, and say so in the completion notes.
- Tune in story 001's test range against story 019's enemy kinds, with groups of 3–5 enemies.

---

## Out of Scope

- Enemies with grenade launchers, or any enemy explosive.
- Other explosives: hand grenades, rockets, explosive barrels.
- Destructible walls or props; a blast opening story 029's doors.
- A cooking or bounce-and-fuse mode.
- A tutorial hint for the launcher.
- Physics ragdolls for thrown bodies (the body is thrown and tumbles as one piece; ragdolls stay story 020's).

---

## Files

- `assets/data/weapons/grenade_launcher.tres`
- `assets/data/weapons/grenade_launcher_grenade.tres`
- `src/weapons/grenade_data.gd`
- `src/weapons/grenade.gd`
- `src/weapons/grenade.tscn`
- `src/weapons/blast.gd`
- `src/weapons/explosion.gd`
- `src/weapons/explosion.tscn`
- `src/weapons/gun.gd`
- `src/weapons/gun_data.gd`
- `src/weapons/weapon_holder.gd`
- `assets/data/weapons/gun_feel.tres`
- `assets/data/weapons/gun_slots.tres`
- `assets/data/viewmodel/viewmodel.tres`
- `assets/data/audio/audio_config.tres`
- `assets/data/economy/weapon_box.tres`
- `assets/credits.md`
- `assets/third_party/quaternius_poly_pizza/Grenade_Launcher.glb` (model) and `assets/art/weapons/grenade_launcher/` (its four materials, swapped in at import)
- `src/viewmodel/viewmodel.gd`, `src/viewmodel/viewmodel_gun_data.gd` (the reload pose) and `src/player/test_range_gun_grenade_launcher_reload.tscn`
- `src/ai/enemy_base.gd`, `src/ai/enemy_data.gd`, `src/ai/enemy_visual.gd`, `assets/data/enemies/boss.tres` (thrown bodies)
- `src/player/test_range_gun_grenade_launcher.tscn`
- `.scratch/probes/p035.gd` (probe, not game code)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

---

## Test Evidence

**Story Type**: Integration
**Required evidence**: tests are waived at `qa.level` minimal (advisory). The gun, the grenade and the blast are player-observable, so retained screenshots are still required in `production/qa/evidence/story-035-grenade-launcher/`:
- the launcher in hand, and mid-recoil;
- a grenade mid-arc;
- a blast catching a group of enemies;
- the slot machine offering "LEGENDARY GRENADE LAUNCHER";
- the HUD slot with the launcher;
- an Overdosed launcher in hand.

Plus a probe (`probe.txt`) for the rules, and sign-off on the feel in `production/qa/evidence/story-035-grenade-launcher-evidence.md`.

**Status**: [x] Created: screenshots 01-08 (with 06b) and `probe.txt` (p035 95/95, with the shots-to-kill table and the seeded slot rates) in `production/qa/evidence/story-035-grenade-launcher/`; sign-off file `production/qa/evidence/story-035-grenade-launcher-evidence.md` (signed off by Abdul 2026-12-13); tests waived at qa.level minimal

---

## Dependencies

- Depends on: `story-028-new-guns.md`, `story-030-slot-machine.md`, `story-032-overdose-jackpot.md`, `story-033-slot-machine-luck-upgrades.md` (same folder)
- Also touches: stories 015 (hit arcs), 016 (world time), 021 (pushable props), 024 (points), 034 (Max Ammo)
- Unlocks: nothing

## Calls beyond the design

- T5 Legendary beside the LMG; never lands at Tier Luck level 0 · chosen by the user 2026-12-10
- Explodes on impact (no bounce or fuse) · chosen by the user 2026-12-10
- The player's own blast lowers their heart rate like an enemy hit · chosen by the user 2026-12-10
- A 6-round drum, loaded round by round · chosen by the user 2026-12-10
- Starting values, tune in playtest · chosen 2026-12-10 (story creation):
  - fire rate 1.4 shots/s, spread 0.5°, 0.65 s per round (3.9 s full), spare 12 (max 24);
  - launch speed 35 m/s, gravity 12 m/s², maximum flight 4 s;
  - blast radius 5 m, inner radius 1 m, centre damage 100, edge fraction 0.25, so a direct hit kills every normal enemy (30–50 health) and the boss takes about 10;
  - self-damage factor 0.3 (a blast at the player's feet lowers the heart rate by 30);
  - slot weight 1.0, beside the LMG's 1.0, so each takes half of T5 (1 % each at Tier Luck 1, 17.5 % each at level 4);
  - Overdose blast radius ×1.3.
- Piercing does not apply to grenades; Overdose grows the blast instead · chosen 2026-12-10 (story creation)
- Blast kills throw the body through the air (option A: a throw and a tumble, not ragdolls; the boss does not fly) · chosen by the user 2026-12-10
- Thrown-body starting values, tune in playtest · chosen 2026-12-10: 6.5 m/s up and 5 m/s out at the centre, 60 % of that at the edge (`launch_min_fraction`), 1 tumble, air drag 0.4/s; the boss's `blast_launch_scale` 0, every other enemy 1
- The model is Quaternius's "Grenade Launcher" from Poly Pizza (CC0) · chosen by the user 2026-12-10 ("search grenade launcher model and implement it")
- A grenade in flight outlives its gun and still pays points; a level change removes it without a blast · chosen 2026-12-10 (story creation)
- The smoke trail starts 0.07 s (about 2.5 m) out and the muzzle puff is small, so neither fills the view (`grenade.gd` `trail_delay_seconds`, `gun_feel.tres`) · kept 2026-12-13
- The grenade spawns 0.12 m right, 0.1 m down and 0.45 m forward of the camera; the blast centre is lifted 0.15 m (`grenade_launcher_grenade.tres`) · kept 2026-12-13
- Blast shake is full inside 4 m and felt out to 18 m (`grenade_launcher_grenade.tres`) · kept 2026-12-13
- A scorch lasts 10 s with a 2 s fade, at most 8 (`explosion.gd`) · kept 2026-12-13
- The Overdosed trail and blast are tinted magenta (`grenade.gd` tint) · kept 2026-12-13
- The reload leans and rolls the gun, the free hand loads from below and a drum spin ends it; the drum does not open (`viewmodel.gd`, `ViewmodelGunData.reload_pose_*`) · kept 2026-12-13
- The launch and boom stay synthesized placeholder sounds (`assets/audio/sfx/synth/sfx_grenade_*.wav`) · kept 2026-12-13

## Completion Notes
**Completed**: 2026-12-13 (closed with /story-done after Abdul's sign-off on 2026-12-13; verdict COMPLETE WITH NOTES)
**Criteria**: 26/26 passing (rules by `probe.txt`, p035 95/95, and the retained screenshots; superseded on purpose: slowing in slow motion by story 037, where grenades step by their zone's scale, and the table push by stories 036 and 039; the weight, boom, shake, blast, thrown bodies, reload motion, model fit and the placeholder sounds by Abdul's sign-off)
**Deviations** (advisory):
  - Planned `gun_slots.tres` was not changed: the short name lives in the gun data.
  - Also changed, beyond the planned files:
    - `points_earner.gd`, `sfx_player.gd`, `gun_feel.gd` and `overdose_feel.gd` take the blast's hits through the holder's relay;
    - `level_rotation.gd` frees grenades, explosions and scorches on a level change;
    - `alpha_texture_cache.gd` is new;
    - the primitive placeholder model was replaced by the Quaternius model and moved out of the project (`.scratch/retired/`);
    - the model's own colours read lavender and one-tone in game (a blue-grey body, 40 % metallic); its import now swaps in four matte materials in `assets/art/weapons/grenade_launcher/` (grey body, darker drum tubes, near-black barrel, wood grip), editable in the editor. A first matte-only import script was retired to `.scratch/retired/` with its `.uid`;
    - **the reload** (asked for 2026-12-10): the launcher has its own hand keys (`Key_gl_*`, it no longer shares the shotgun's). The gun leans while it reloads (new `ViewmodelGunData.reload_pose_*`: up 3 cm, 5 cm closer, 6° up, 10° left, rolled 24° right) to show the drum's lower left; the free hand takes a round from below, pushes it up into the drum, and at the end sweeps the drum to spin it before the gun settles back. Every other gun's reload pose is zero, so they do not move;
    - the arms rig hangs off the gun pivot, so the lean first swung the free upper arm into view at the left edge; the arms root now keeps its unleaned place while the gun leans (the hands still follow their targets);
    - the muzzle flash moved to the new barrel's tip (`gun_feel.tres`, `muzzle_offset`);
    - thrown bodies: `EnemyBase.launch_corpse` (flight with gravity and air drag, then the usual slide), `EnemyVisual.play_launch` (a tumble about the body's middle that ends in the lying pose), `EnemyData.blast_launch_scale` and `air_drag`, `GrenadeData` throw values;
    - the sounds are three synth wavs (`.scratch/gen_grenade_sounds.py`).
  - A grenade is parented to the holder's `grenade_parent`, or the current scene when it is unset (the player scene leaves it unset), so it outlives its gun.
  - **A HUD bug fixed on the way** (`src/ui/hud/hud.gd`): since the HUD scene rework (a60db29), long names overflowed their slot ("2 MARKSMA"). The fit measured the label, which grows to its text; it now measures the room in its cell and refits when the cell resizes.
  - **A blast bug fixed on the way** (`src/weapons/blast.gd`): one overlap query keeps 128 shapes, and the plaza has 134 level shapes within 5 m of the spawn, so a blast could miss enemies at random (the boss check failed in 2 of 7 runs). The query now repeats past the cap; 5 of 5 runs were clean after the fix.
  - Capture drivers: `slot_capture.gd` gained `want_gun`, `overdose_capture.gd` gained `gun` (both empty by default, so the old scenes are unchanged), and `grenade_capture.gd` is new. Capture scenes: `src/run/game_grenade_*.tscn`, `game_slot_grenade_launcher.tscn`, `game_overdose_launcher.tscn`.
  - The Overdosed slot label "2 LAUNCHER OD ★★" shrinks to the minimum font size (6) to fit, as any long name does.
  - The reload does not open the drum (the model is one mesh) and its sounds are the shotgun's shell parts; accepted with the sign-off.
  - `.scratch/probes/p035.gd` is gone (`.scratch` is gitignored); `probe.txt` is the record. It was captured on 2026-12-10, before stories 036-040; stories 037 and 039 re-ran their own regression probes on grenades.

**Shots-to-kill** (one target, damage per blast; story 028's format, from the probe):

  | Gun | melee | ranged_pistol | ranged_shotgun | ranged_smg | boss |
  |---|---|---|---|---|---|
  | launcher direct (≤1 m) | 1 / 0.0 s | 1 / 0.0 s | 1 / 0.0 s | 1 / 0.0 s | 9 / 5.7 s |
  | launcher at 3 m | 1 / 0.0 s | 1 / 0.0 s | 1 / 0.0 s | 1 / 0.0 s | 15 / 10.0 s |
  | launcher at the edge (5 m) | 2 / 0.7 s | 2 / 0.7 s | 2 / 0.7 s | 2 / 0.7 s | 36 / 25.0 s |
  | launcher Overdosed, direct | 1 / 0.0 s | 1 / 0.0 s | 1 / 0.0 s | 1 / 0.0 s | 5 / 2.9 s |
  | LMG (story 028) | 4 / 0.3 s | 3 / 0.2 s | 4 / 0.3 s | 3 / 0.2 s | 65 / 5.8 s |

  One grenade kills every normal enemy within 3 m, and groups die together. Against the boss, 9 direct hits take 5.7 s of firing but span two drums (6 + 3.9 s reload), so the LMG is the faster boss gun. Up close the launcher costs the player up to 30 bpm per blast (18.8 at 3 m, 7.5 at the edge).

**Test Evidence**: Integration, tests waived at qa.level minimal; retained evidence in `production/qa/evidence/story-035-grenade-launcher/`; sign-off in `production/qa/evidence/story-035-grenade-launcher-evidence.md` (Abdul, 2026-12-13)
**Reviewed by**: self, no independent review (solo mode: QL-TEST-COVERAGE and LP-CODE-REVIEW skipped)
