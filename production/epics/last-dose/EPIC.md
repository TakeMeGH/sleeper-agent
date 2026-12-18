# Epic: Last Dose

> **Status**: Not started
> **Source**: `design/game-brief.md` (no GDDs or ADRs at `minimal`)
> **Engine**: Godot 4.7 · GDScript · Forward+ · Jolt (3D)
> **Created**: 2026-11-25

## Goal

A first-person shooter against waves of armed humans where your heart is the clock: coffee raises your heart rate, cigarettes lower it, each zone gives an edge (slow motion when calm, superspeed when racing), and the run lasts until you pass out or have a heart attack.

## Scope

The brief's MVP list, in its Build order. Out of scope is the brief's own list: multiplayer, more than 2 substances, more than 2 levels / 3 enemy types / 8 guns, permanent upgrades, unlocks and save files, crafting, story and a full settings menu.

Stories 011–023 cover the port-parity items (brief MVP features 12–24), added 2026-11-25 from the Unity version's later stories. The brief's *Art & audio direction* is covered by stories 012–014.

Stories 024–029 cover the in-run economy (brief MVP features 25–30), added 2026-11-29: points with a heart bonus, three gun slots, buy stations, the weapon box, four new guns and doors to new areas. Each story carries its own feel criteria.

Stories 041–043, added 2026-12-13: gun sway, projectile bullets (brief MVP features 41 and 42), and a bug story for the plaza floor fall. Online co-op (brief MVP feature 43) moved into scope the same day and is its own epic, `production/epics/multiplayer/`.

Stories 056–063, added 2026-12-15: the artist's work from the `art` branch (merged 0b83a64). The eight guns go into the hands (056–059, pistol first) and into the world (060). The carpark level is made playable (061), and its place in the run waits on Abdul's decision (062, blocked). The old gun models are then retired (063). Numbers continue after the multiplayer epic's 055. The artist's note on what to commit: [`docs/art/artist-commit-guide.md`](../../../docs/art/artist-commit-guide.md).

This is a Godot port of a game already built in Unity. The Unity version is a reference for behaviour, not code to translate.

## Stories

| # | Story | Type | Status | ADR |
|---|-------|------|--------|-----|
| 001 | Weapons pass: first-person view, pistol, SMG, shotgun | Logic | Complete | N/A |
| 002 | Heart rate, five zones, passing out and heart attack | Logic | Complete | N/A |
| 003 | Coffee and cigarette, held to consume | Logic | Complete | N/A |
| 004 | Two-handed viewmodel and consuming in first person | Visual/Feel | Complete | N/A |
| 005 | Status-bar HUD | UI | Complete | N/A |
| 006 | Shift: slow motion and superspeed | Logic | Complete | N/A |
| 007 | Dive | Visual/Feel | Complete | N/A |
| 008 | Human enemies and the wave mix | Logic | Complete | N/A |
| 009 | Canteen and plaza levels, waves, exit and rotation | Integration | Complete | N/A |
| 010 | Run-end screen and restart | UI | Complete | N/A |
| 011 | Shooting feel: recoil, flash, impacts, blood, hit feedback, arms | Visual/Feel | Complete | N/A |
| 012 | Audio: guns, impacts, substances, heart rate, footsteps, music | Visual/Feel | Complete | N/A |
| 013 | Ability screen feel: slow-motion and superspeed look | Visual/Feel | Complete | N/A |
| 014 | Heart-rate vignette and field of view | Visual/Feel | Complete | N/A |
| 015 | Hit direction arcs and danger countdown on the crosshair | UI | Complete | N/A |
| 016 | Slow-motion player edge | Integration | Complete | N/A |
| 017 | The dive clears obstacles | Visual/Feel | Complete | N/A |
| 018 | Death and loading flow: collapse, fades, tip | Visual/Feel | Complete | N/A |
| 019 | Enemy variety: group spawns and ranged gun variants | Logic | Complete | N/A |
| 020 | Human enemy models and animations | Visual/Feel | Complete | N/A |
| 021 | Enemies push tables aside | Integration | Complete | N/A |
| 022 | Canteen and plaza art, asset port and shaders | Visual/Feel | Complete | N/A |
| 023 | Tutorial in the gameplay | Integration | Complete | N/A |
| 024 | Points: earning, the heart bonus and the points feel | Logic | Complete | N/A |
| 025 | Three gun slots: the fixed pistol and two free slots | Logic | Complete | N/A |
| 026 | Buy stations: ammo crate and vending machine | Integration | Complete | N/A |
| 027 | The weapon box: a random gun for points | Integration | Complete | N/A |
| 028 | New guns: revolver, assault rifle, LMG, marksman rifle | Visual/Feel | Complete | N/A |
| 029 | Doors to new areas in the canteen and plaza | Integration | Complete | N/A |
| 030 | The slot machine: gun tiers, the most icons win, lines boost the gun | Integration | Complete | N/A |
| 031 | Slot machine feel and sound: the pull, the spin, the count and the lines | Visual/Feel | Complete | N/A |
| 032 | Overdose: the rare jackpot that upgrades the gun | Integration | Complete | N/A |
| 033 | Slot machine upgrades: Tier Luck and Line Luck | Integration | Complete | N/A |
| 034 | Max Ammo: a rare power-up replaces enemy ammo drops | Integration | Complete | N/A |
| 035 | Grenade launcher: a Legendary gun whose grenades explode on impact | Integration | Complete | N/A |
| 036 | Grenade blasts shove canteen tables and plaza railings | Integration | Complete | N/A |
| 037 | Slow motion as a zone: a bubble of slow time instead of slowing the whole game | Integration | Complete | N/A |
| 038 | Upgrade cards between waves: pick one of three | Integration | Complete | N/A |
| 039 | Blasted props tumble with real physics, and railings can fall off the balcony | Integration | Complete | N/A |
| 040 | Enemy doors stay open until their enemies are out, and the player never goes through | Integration | Complete | N/A |
| 041 | Gun sway: the gun lags behind a turn, tilts into a strafe and bobs while walking | Visual/Feel | Complete | N/A |
| 042 | Projectile bullets: every bullet flies, can be seen, and slows inside a slow-motion zone | Integration | Complete | N/A |
| 043 | Bug: an enemy spawned at the plaza's north end can fall through the floor | Integration | Complete | N/A |
| 056 | Pistol: the artist's model in first person | Visual/Feel | In Progress | N/A |
| 057 | SMG and shotgun: the artist's models in first person | Visual/Feel | In Progress | N/A |
| 058 | Revolver, assault rifle, LMG and marksman rifle: the artist's models in first person | Visual/Feel | In Progress | N/A |
| 059 | Grenade launcher and its grenade: the artist's models | Visual/Feel | In Progress | N/A |
| 060 | Guns in the world: the slot machine, the tossed gun and the enemies' guns | Visual/Feel | In Progress | N/A |
| 061 | Carpark: a scene that loads and plays | Integration | In Progress | N/A |
| 062 | Carpark: its place in the run | Integration | Complete | N/A |
| 063 | Retire the old gun models and tidy the art files | Config/Data | In Progress | N/A |
| 064 | Endless waves: a curve that holds past wave 20 | Logic | Complete | N/A |
| 065 | Areas: spawn points and firing spots switch on with their area | Integration | Complete | N/A |
| 066 | Buyable gates: the artist's gate as an area door | Integration | Complete | N/A |
| 067 | A level kit for the artist | Integration | Complete | N/A |
| 068 | The carpark as the endless map: areas, gates and placements | Integration | In Progress | N/A |
| 069 | The slow-motion zone follows the player | Integration | Complete | N/A |
| 070 | The debug panel: F1 opens pages of cheats and tunable values | UI | Complete | N/A |
| 071 | Merge the art branch: the green HUD, two pixel fonts and the textured slot machine | Integration | Complete | N/A |
| 072 | The artist's new HUD faces and white heart: faces by heart-rate band, the heart in the zone colour | UI | Complete | N/A |
