# Game Brief: Sleeper Agent

**One-sentence pitch:** A first-person shooter against endless waves of armed humans on one map you open up area by area, where your heart is the clock (changed 2026-12-15: it was waves across levels in rotation): coffee drives your heart rate up and cigarettes drag it down, each zone gives you an edge (slow motion when calm, superspeed when racing), and the run lasts until you pass out or have a heart attack.

## Core loop
- Fight waves of human enemies (bat-wielding brawlers, gunmen who take a firing spot, and an armoured boss with an SMG) in first person, starting with only a pistol. Hits and kills earn points that buy ammo, coffee, cigarettes, doors to new areas and pulls of a slot machine that hands out the other guns (changed 2026-12-03; it was a weapon box). The waves never end and keep getting harder, on one map with no exit; opening its areas brings more space, more machines and more enemies (changed 2026-12-15: it was three waves a level, then an exit to the next level).
- Steer your heart rate: hold coffee or a cigarette in your free hand to push it up or down; the longer you hold, the faster it moves. Left alone it keeps falling, and every enemy hit knocks it lower.
- Play the zone you are in: a slow heart steadies your aim and unlocks slow motion; a racing heart speeds you up, shakes your aim and unlocks superspeed. Dive to dodge. When you fall, the results show how long you lasted, and you start again.

## Player goal & fail state — what "working" looks like
- Push each run further (more time, kills or waves): every run starts with the same pistol, points and substances; the slot machine adds luck, skill decides the rest.
- The run ends when heart rate stays under 10 for 5 seconds in a row (you pass out), or over 190 for 5 seconds in a row (heart attack). There is no health: enemy hits lower the heart rate. Nothing carries over between runs.

## MVP — what must exist to be the game
- First-person hitscan guns: the pistol (semi-automatic, endless spare ammo) from the start; the SMG (a full-automatic pistol) and shotgun (spread, strong pushback, no damage falloff) from the weapon box (changed 2026-11-29; they were available from the start). Every gun but the pistol uses limited spare ammo, from the ammo crate, the slot machine and the boss's Max Ammo drop (changed 2026-12-03; enemies used to drop ammo). Firing an empty gun reloads it. (Since 2026-12-13 bullets fly as projectiles instead of hitscan rays; see "Projectile bullets" below.)
- The gun is held in the right hand and the substance in the left; consuming is shown in first person.
- One map, endless waves (changed 2026-12-15; it was two levels, the canteen and the plaza, in rotation, three waves a visit, then an exit): the map is the carpark, designed by the team's artist. There is no exit and no travel; the waves keep getting harder until the heart gives out, and the boss still comes every 4 waves. Online co-op plays the same map. The canteen and plaza leave the game once a run in the carpark works.
- Three human enemy types in escalating waves: melee with a baseball bat; ranged (runs to a firing spot, shoots only with a clear line of fire, reloads); a boss with an SMG who walks around in heavy armour that absorbs part of each hit until it breaks.
- No health: an enemy hit lowers the heart rate by an amount set by the hit's damage.
- Heart rate with five zones: under 10, pass out after 5 s; 10–60, slower, steady aim, slow motion available; 60–100, normal; 100–190, faster, aim tremor, superspeed available; over 190, heart attack after 5 s. Each run starts at 80, and the rate keeps falling (3 bpm per second) at every rate.
- Two substances, coffee (raises heart rate) and cigarette (lowers it), consumed by holding (hold Q for coffee, E for a cigarette): slow at first, faster the longer you hold. Each coffee or cigarette lasts a few seconds of holding; each run starts with a few of each, and killed enemies drop more.
- Shift: slow motion (10–60) or superspeed (100–190), lasting a few seconds, then a cooldown.
- Space: dive in the direction you are moving (dash, leap, fall until you land, slide, get up), film-style; you can shoot while diving.
- Run-end screen with time survived, wave, kills, session best and how the run ended; restarts the run.
- HUD: an old-school status bar along the bottom with five boxes — coffee and cigarette counts; heart rate with its zone, a pulse trace and the danger countdown; a face that gets more battered as the heart rate nears either danger limit; the enemies left in the wave with the wave number and time survived; the gun slots with the active gun's ammo; and the points balance (added 2026-11-29). The 3D view sits above the bar.
- Shooting feel: recoil, muzzle flash, impacts, blood on hits, and hit and kill feedback; first-person arms with a reload animation.
- Audio: gunshot and impact sounds; coffee, cigarette and heart-rate sounds; background music that crossfades.
- Ability screen feel: slow motion gets a strong colour grade and muffled audio; superspeed a warm, high-contrast look and a wider field of view.
- Heart-rate vignette and field of view: white and wider as the rate climbs (up to +20° at 190), black and narrower as it falls; the vignette pulses near 10 and 190.
- Hit direction and danger on the crosshair: arcs around the crosshair show where a hit came from, and the danger countdown also shows under the crosshair.
- Slow-motion player edge: in slow motion the player runs on their own faster time (reload, fire, animations, consuming), the dive hangs in the air longer, and both abilities last longer; enemies and physics stay on world time.
- The dive clears obstacles: the leap goes over canteen tables and benches, and a low edge met in the air lifts the player over it instead of stopping the dive.
- Enemy variety: enemies spawn in groups at one spawn point, and ranged enemies carry a pistol, a shotgun or an SMG, each firing its own way, chosen by the wave mix.
- Human enemy models with animations and weapon props.
- Enemies push tables aside and never pass through them.
- Death and loading flow: on death the view collapses (knees buckle, the view falls to the floor, the gun drops), fades to black with a tip from a list, then shows the results; black fades cover level loads and restarts.
- Tutorial in the gameplay: a safe opening before wave 1 (heart rate kept away from danger), one hint at a time with a box around the HUD part it explains, hints the first time key moments happen (zones, danger, hits, empty gun, pickups, the dive); skippable by holding Tab; taught again each launch, nothing saved.
- Level art: the canteen and plaza art from the Unity version, rebuilt in Godot — models, textures and audio brought over (`docs/port/unity-asset-inventory.md`), the 38 URP materials and the screen looks rebuilt as Godot materials and environment (the Unity version wrote no shaders of its own).
- Points (added 2026-11-29, as are the next five): a run starts with 500; hits and kills pay points, multiplied when the heart rate rides near a danger limit (×1.5 at 30–60 and 100–170, ×2 under 30 or over 170); points carry across levels and reset on restart. Gains and spends are felt: a counter that rolls, "+N" pops by the crosshair coloured by the bonus, ticks and a cash sound.
- Three gun slots: slot 1 is always the pistol; slots 2 and 3 start empty and take guns from the slot machine. A new gun fills an empty slot, otherwise replaces the gun in hand (slot 2 when the pistol is in hand), and the old one is tossed away. (The general ammo pickup was replaced by Max Ammo on 2026-12-03.)
- Buy stations, hold F to buy: an ammo crate (fills the gun in hand) and a vending machine (coffee and cigarettes), one of each per level, easy to find, with buy, refuse and spend feedback.
- Weapon box: one per level; for points it rolls a random gun from a weighted pool (SMG, shotgun and the new guns; never the pistol or a gun already carried): a light column marks it, the roll cycles and slows to land, rarer guns land with a hotter glow and a bigger sting, and the gun is offered for a few seconds. (Its random roll was replaced by the slot machine on 2026-12-03, below.)
- Four new guns from the box: revolver, assault rifle, LMG and marksman rifle, each with its own role, recoil, sound, model and reload.
- Doors to new areas: the map is split into areas (changed 2026-12-15; it was one or two barred areas per level). The run starts in one with the pistol, and the gates or debris to the others are bought with points. Enemies spawn only in opened areas, nearest to the player first. An opened area adds space and enemy spawn points and stays open for the run; it opens with weight (a gate rolling up or a barricade breaking, a light shake, lights coming on). The carpark's areas and what goes in each are in `docs/art/carpark-placement.md`.
- Slot machine (added 2026-12-03, as are the next four; it replaces the weapon box's roll): 3 reels × 3 rows of gun icons, and the gun with the most icons wins. The guns sit in five tiers (Common: SMG and revolver; Uncommon: shotgun; Rare: assault rifle; Epic: marksman rifle; Legendary: LMG), each with a colour. Lines of the winner (the 3 rows and 2 diagonals) boost it: two side by side make a pair, three make a line, and each raises its damage and the ammo it comes with. Every box gun can show, carried or not: winning a carried gun refills it and keeps the better boost.
- Slot machine feel: the lever pulls; the reels spin and stop one by one with clunks; the last reel teases with a heartbeat when a line is still possible; a highlight counts the winner's icons cell by cell; each line lights up with a rising chime and the grade pops; higher tiers land with bigger stings.
- Overdose: a rare jackpot (two or more lines) Overdoses the gun, in the spirit of Pack-a-Punch: double damage, a bigger magazine, more spare ammo, shots that pierce enemies, a glow that pulses with the heart, and a new name.
- Slot machine upgrades, bought at the machine for the run: Tier Luck makes better tiers likelier (a low-level machine can't give Legendary, the top level can't give Common) and Line Luck makes lines and the jackpot likelier.
- Max Ammo: enemies no longer drop ammo; a Max Ammo power-up, dropped only by the boss and on every boss kill (changed 2026-12-19; other enemies had a 2% chance per kill), fills every carried gun's spare, with a banner and a sting, and vanishes if it is left.
- Grenade launcher (added 2026-12-10): a Legendary gun from the slot machine; its grenades arc and explode on impact, hurting every enemy in the blast, and the player's own blast lowers their heart rate.
- Grenade blasts shove props (added 2026-12-12; real physics since 2026-12-12): a blast throws the canteen's tables and the plaza's railings and bins away from it with real physics: they can tip, flip and tumble, land on any side and come to rest, and never leave the level. A blast can throw a railing or bin over a balcony edge to the floor below; an invisible wall keeps the player and enemies from falling through the gap.
- Upgrade cards between waves (added 2026-12-12): when a wave is cleared, three upgrade cards appear and the player picks one (heart, substances, abilities, movement, guns or points); upgrades level up to 3, last for the run and reset on restart.
- Slow motion as a zone (added 2026-12-12; it replaces the whole-game slow motion of the Shift, ability-look and slow-motion-edge lines above): Shift in the slow zone places a sphere of slow time around the player, which moves with them and stays on the floor they stand on (changed 2026-12-16: it stayed where the player stood). Only what is inside slows, and the player who placed it never does. A clear edge and a tint inside show where it is. One authority decides what is slowed, so a later multiplayer build could hand that to a server; multiplayer itself stayed out of scope until 2026-12-13 (online co-op, below).
- Enemy doors (added 2026-12-12): an enemy door stays open until every enemy that came through it is out, so none moves or shoots behind a closed door; the player can never go through an enemy door, open or closed.
- Gun sway (added 2026-12-13): the gun in the hands lags behind a turn and catches up, tilts into a strafe and bobs while walking; the view and the aim stay steady.
- Projectile bullets (added 2026-12-13; they replace the hitscan rays of the first line): every bullet, the player's and the enemies', flies at its gun's speed and can be seen in flight. Inside a slow-motion zone it slows like everything else, so an enemy's shot can be dodged there.
- Online co-op (added 2026-12-13): 2 to 4 players play a run together online, on desktop through Steam (lobbies and invites); one player hosts. Each player has their own heart, substances, guns and points. It is built as its own epic, `production/epics/multiplayer/`, and solo play stays as it is.
- Power switch (added 2026-12-15, as are the next four): a fuse box in a far area. Turning it on lights up the map and wakes the machines that need power.
- Heart machines (perks): about four machines, each needing power and each in a different area. Each sells one perk that lasts the run and is tied to the heart. The final set is picked in their design step; candidates: the danger countdown lasts longer, enemy hits lower the heart rate less, cigarettes work faster, coffee works faster, faster reload.
- Wall guns: a set gun bought off a wall for a fixed price; buying it again refills its ammo. Wall guns are the common guns; the rare ones stay in the slot machine.
- Overdose station: deep in the map, needs power. It Overdoses the gun in hand for points. A slot-machine jackpot still Overdoses too.
- Moving slot machine: not decided. In the spirit of the moving box, the slot machine would move to another fixed spot after a few uses, and its light column would show where it went.

## Out of scope — not building this
- Multiplayer other than online co-op through Steam on desktop (co-op moved into scope 2026-12-13): no versus, split-screen, consoles, mobile, web or cross-store play, and no dedicated servers.
- More than 2 substances, or tolerance (heart-rate zones replace it).
- More than one map (the carpark; changed 2026-12-15, it was the two levels, canteen and plaza) or the three enemy types; zombies (replaced by humans on 2026-11-14; the enemies stay human in the endless-waves direction).
- More than the eight guns (pistol, SMG, shotgun, and the revolver, assault rifle, LMG and marksman rifle added 2026-11-29, and the grenade launcher added 2026-12-10).
- Permanent upgrades, unlocks, save files, and any currency that lasts past a run (removed 2026-11-12; in-run points added 2026-11-29).
- Base building, brewing or crafting.
- Story, cutscenes and a full settings menu.

## Build order
1. Weapons pass: auto-reload, spare ammo, shotgun, SMG.
2. Heart rate, its zones and the two substances held to consume. The riskiest part: playtest it here.
3. Two-handed viewmodel and consuming in first person; heart-rate HUD.
4. Shift ability and the dive.
5. Human enemies: melee, ranged, boss, and the wave mix.
6. Port parity: feel and audio, death flow, enemy variety, level art, tutorial.
7. In-run economy: points and the heart bonus, gun slots, buy stations, the weapon box, new guns, doors. Playtest the prices here.
8. The slot machine: tiers and lines, its feel and sound, Overdose, the luck upgrades, and Max Ammo in place of enemy ammo drops. Playtest the rates and the ammo supply here.
9. Gun sway and projectile bullets (added 2026-12-13). Playtest the bullet speeds in and out of slow-motion zones here.
10. Online co-op through Steam (added 2026-12-13), in the multiplayer epic's order. Playtest with 2, 3 and 4 players here.
11. Endless waves on one map (added 2026-12-15, as are the next four): the run stays in the carpark, its areas switch on their spawn points when opened, its gates are bought, and the artist gets a level kit (drop-in doors, spawn markers and machine spots, with a short guide). The carpark's placements are in `docs/art/carpark-placement.md`. Playtest the wave pace and the gate prices here.
12. Power switch and heart machines. Pick the final perks in their design step.
13. Wall guns.
14. Overdose station.
15. Moving slot machine, if it is decided.

---
**Who it's for / what they feel:** Fans of run-based arena shooters who want white-knuckle resource juggling and the "one more run" itch of beating their best time.

**Art & audio direction:** Gritty low-poly, desaturated; a racing heart jitters the screen and pounds in the audio, a slow heart hazes and muffles it; heartbeat-driven tension audio.

**Reference game:** Endless wave-survival modes such as Call of Duty: Zombies, with the slow motion and shootdodge dive of Max Payne.
