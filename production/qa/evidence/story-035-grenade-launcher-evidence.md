# Story 035: Grenade launcher — evidence

> **Story**: `production/epics/last-dose/story-035-grenade-launcher.md`
> **Type**: Integration
> **Captured**: 2026-12-10, Godot 4.7.2, windowed 1280x720 (Movie Maker, `.scratch/capture.sh`). The test range for the launcher in hand; the plaza for everything else.
> **Status**: signed off by Abdul on 2026-12-13, after playing the game on Windows, with the placeholder launch and boom sounds as they are. A real explosion sound can still replace them later (see the end). The model is Quaternius's "Grenade Launcher" (Poly Pizza, CC0) since 2026-12-10, in project colours; 01-05 and 07-10 show it.

## Screenshots

| Shot | File | Scene |
|---|---|---|
| The launcher in hand, the HUD slot "2 LAUNCHER", 6/12 | [01-in-hand.png](story-035-grenade-launcher/01-in-hand.png) | `src/player/test_range_gun_grenade_launcher.tscn` |
| Mid-recoil, 3 frames after the shot: the kick and the muzzle puff | [02-recoil.png](story-035-grenade-launcher/02-recoil.png) | `src/run/game_grenade_recoil.tscn` |
| A grenade mid-arc, 14 frames after the shot (aimed 6° up) | [03-mid-arc.png](story-035-grenade-launcher/03-mid-arc.png) | `src/run/game_grenade_arc.tscn` |
| A blast on three enemies, 5 frames in: flash, fireball, sparks, blood, the kill marker, "+180" | [04-blast-group.png](story-035-grenade-launcher/04-blast-group.png) | `src/run/game_grenade_blast.tscn` |
| The slot machine offering "LEGENDARY GRENADE LAUNCHER", its icons lit on the reels | [05-slot-offer.png](story-035-grenade-launcher/05-slot-offer.png) | `src/run/game_slot_grenade_launcher.tscn` |
| HUD slots: launcher, marksman (the fit fix), Overdosed launcher | [06-hud-slot.png](story-035-grenade-launcher/06-hud-slot.png) | crops of 01, 06b and 07 |
| The marksman slot after the fit fix (full frame) | [06b-marksman-slot.png](story-035-grenade-launcher/06b-marksman-slot.png) | `src/player/test_range_gun_marksman.tscn` |
| An Overdosed launcher in hand: the glow, 9/60, "2 LAUNCHER OD" | [07-overdosed.png](story-035-grenade-launcher/07-overdosed.png) | `src/run/game_overdose_launcher.tscn` |
| An Overdosed blast, tinted in the Overdose colour | [08-overdosed-blast.png](story-035-grenade-launcher/08-overdosed-blast.png) | `src/run/game_grenade_overdose_blast.tscn` |
| Three blast kills in the air 26 frames after the blast, upside down mid-tumble | [09-thrown-bodies.png](story-035-grenade-launcher/09-thrown-bodies.png) | `src/run/game_grenade_flying.tscn` |
| 09 enlarged ×2 around the bodies | [09b-thrown-bodies-zoom.png](story-035-grenade-launcher/09b-thrown-bodies-zoom.png) | crop of 09 |
| The reload, 34 frames in: the gun leaned, the hand pushing a round up into the drum | [10-reload-load.png](story-035-grenade-launcher/10-reload-load.png) | `src/player/test_range_gun_grenade_launcher_reload.tscn` |
| The finish, 46 frames in: the hand sweeping the drum | [10b-reload-spin.png](story-035-grenade-launcher/10b-reload-spin.png) | same scene |
| The whole reload, frames 44-112 (crops) | [10c-reload-sequence.png](story-035-grenade-launcher/10c-reload-sequence.png) | same scene, every frame recorded |

Probe: [probe.txt](story-035-grenade-launcher/probe.txt) (p035 95/95, with the shots-to-kill table, the seeded slot rates and the thrown-body checks).

## Review notes per criterion

These are the build's own review, from the stills and the probe. Motion and sound cannot be seen in a still.

1. **The gun.** The probe checks the data (semi-auto, 6-round drum loaded round by round, spare 12 of 24), the pool entry (T5 index 4, weight 1.0 like the LMG), the seeded pull rates (0 % at Tier Luck 0, 1.05 % at level 1 beside the LMG's 1.03 %, 17.5 % at level 4), the tremor bending the launch (3.000° for a 3° tremor), the crate and Max Ammo filling to 24, and the grades (pair 125, line 150, Overdose 200 damage with a 9-round magazine and ×1.3 radius).
2. **The grenade.** The probe checks the arc (35 m/s, gravity 12, within 0.3 m of the formula), the impact on a wall, a 2 cm wall at 20 m not tunnelled through, the 4 s cap (tested at 0.5 s), world time in slow motion (×0.25), the shooter excluded, a muzzle already past a wall going off at once, a grenade outliving its tossed gun and still paying, and a level change freeing grenades without a blast. Pickups are distance checks with no collider, triggers are Areas (the grenade's ray skips Areas), and interact volumes are masked out, so it cannot hit them.
3. **The blast.** The probe checks the falloff (1 → 0.25), one hit for a two-collider target, a wall blocking and other targets not, a blast at the feet doing full damage, the Overdose radius reaching 6 m, a table shoved away, the boss's armour taking 70 of 100 (30 to health), self-damage 100 × falloff × 0.3 with the blast centre as the hit arc's source, and in the game scene two melee enemies killed by one grenade paying one payout of two kills (120).
4. **The shot (02).** The view kicks, the drum and barrel lift, and a small smoke puff stays at the muzzle. The thump is a synthesized placeholder, **not heard** in review.
5. **The flight (03).** The grenade is a small bright dot near the crosshair with sparse trail puffs; the trail starts 0.07 s (about 2.5 m) out so it never fills the view. The blinking light is **motion**, not checked.
6. **The blast (04, 08).** An orange flash lights the floor and the enemies' legs, a fireball and sparks rise at their feet, blood hits the two outer enemies, and the kill marker and "+180" show. 08 shows the Overdosed blast tinted magenta. The scorch is under the fireball at 5 frames; the smoke hang, shake and boom are **feel**, not checked.
7. **The machine (05).** "LEGENDARY GRENADE LAUNCHER" in orange over the machine, the launcher's icons lit white on the reels, pointing right like the other guns. Its silhouette (fat drum, short barrel) differs from the LMG's long body. The T5 sting is **not heard**.
8. **Names.** The probe checks the offer labels (plain, "· PAIR", "· LINE", "LEGENDARY OVERDOSED GRENADE LAUNCHER") and the short name "LAUNCHER" ("OVERDOSED LAUNCHER" on the banner). 06 shows the slot.
9. **Overdosed (07, 08).** The pulsing glow (a still shows one moment of it), 9 in the magazine, 60 max spare, and the tinted blast.
10. **The model (01, 02, 05, 07).** In hand: barrel, front sight, drum with its chambers and the receiver read from the side; it is turned 12° toward the screen centre about the grip, so the receiver does not hide the drum, and the grip stays in the hand. 02: the barrel lifts on the kick, and the puff comes from the barrel's end (the muzzle flash moved there). 05: the reel icons point right like the other guns (grip lower left, drum, barrel right), and the machine top shows the model in the legendary orange. Its colours are the project's own materials: a neutral grey body (measured 70, 70, 80 in the test range, was a lavender 58, 59, 78), darker drum tubes, a near-black barrel and a wood grip (hidden under the hand in these views). It renders matte, like the pack's other guns.
11. **Thrown bodies (09, 04).** All three blast kills are in the air, upside down at the top of their flip; at 5 frames (04) they are already leaving the floor. The probe checks the rise (1.50 m peak), the landing, 3.2 m further out, and a dead boss staying put. The arc and the landing are **motion**, not checked.
12. **The reload (10, 10b, 10c).** The gun leans up and rolls right to show the drum's lower left; the free hand drops out of view to the pouch, comes back with a round (the red box), pushes it up into the drum (10), and at the end sweeps across the drum (10b) before the gun settles. The two hands no longer overlap, and no arm enters the view at the left edge. The drum does not swing open: the model is one mesh. Timing and sound are **motion**, not checked.

## Fixes made during the build

- **Blasts could miss enemies in the plaza.** One physics overlap query returns at most 128 shapes, and the plaza has 134 level shapes within 5 m of the spawn. The boss check failed in 2 of 7 runs because of it, and 5 of 5 runs were clean after the fix. `Blast` now repeats the query, excluding bodies already read, until a batch comes back short. The probe checks that all 201 bodies come back among 200 boxes; with the old single query, both that check and the boss check fail.
- **Long gun names overflowed their HUD slot** ("2 MARKSMA", "2 LAUNCHEF"). The fit code measured the label, which grows to its text, instead of the room in the cell. Since the HUD scene rework (a60db29), it measures the cell, and it refits when the cell resizes. This also fixes the marksman and revolver.
- The placeholder's world model pointed left on the reels; its entry turns it 180°, which the Quaternius model needs too.
- The first Quaternius mount (0.36 scale) filled the right of the screen and showed only the receiver's back; it is now 0.24, held 4 cm further out and turned 12°.
- The reload first loaded under the receiver, where the gun hand's fingers are: both hands overlapped and the round was hidden. It now loads into the drum's front half.
- The lean first swung the free upper arm into view at the left edge (the arms rig hangs off the gun pivot). The arms root now keeps its unleaned place while the gun leans.
- The smoke trail first filled the middle of the screen right after the shot; it now starts about 2.5 m out, and the muzzle puff is smaller and fades faster.

## Open

- **The sounds.** The launch and the two booms are synthesized placeholders (`.scratch/gen_grenade_sounds.py`, seed 35). The tail and the thump reuse the shotgun's layers.
- **The reload.** Its own motion now (12); the drum still does not swing open (one mesh), and the sounds are the shotgun's shell parts at 0.65 s per round.
- **Feel sign-off**: given by Abdul on 2026-12-13: the shot's weight, the boom, the shake by distance, the blast, the thrown bodies and the reload in motion, and the model's size, angle and colours in hand.

## Sign-off

- [x] Approved — art/feel, with the placeholder sounds (Abdul, 2026-12-13)
