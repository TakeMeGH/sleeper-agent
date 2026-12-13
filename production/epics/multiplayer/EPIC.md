# Epic: Multiplayer (online co-op through Steam)

> **Status**: Not started
> **Source**: `design/game-brief.md`, MVP feature 43 "Online co-op" (added 2026-12-13); no GDDs or ADRs at `minimal`
> **Engine**: Godot 4.7 · GDScript · Forward+ · Jolt (3D) · high-level multiplayer (`SceneMultiplayer`)
> **Created**: 2026-12-13

## Goal

Two to four friends play a Last Dose run together online, on desktop through Steam. One player hosts and the others join from a Steam invite. Each player fights with their own heart, substances, guns and points against shared waves, in the same canteen and plaza. Solo play stays exactly as it is.

Abdul's choices (2026-12-13): online co-op for 2-4 players, desktop only, through Steam; merge to main first (done, b26abbb).

## Scope

The stories below, in this order. Story numbers continue the project's count (the last-dose epic ends at 043), so a number names one story in the whole project. Out of scope is the brief's own line: versus, split-screen, consoles, mobile, web and cross-store play, dedicated servers, voice and text chat (Steam's overlay has both), and host migration.

## What has to change: the whole list

Today the game assumes one player everywhere:
- `run/main_scene` starts a run with no menu, and there is no export preset;
- enemies keep one `_player` reference;
- `Engine.time_scale` freezes the whole game on a kill;
- the upgrade cards and the run end pause the whole tree;
- the tutorial is an autoload.

What multiplayer needs, grouped. The story that covers each item is in brackets.

1. **Steam on Godot 4.7** [044]
   - the GodotSteam GDExtension working in Godot 4.7.2 on Windows;
   - Steam starting with a development App ID;
   - the game still running solo when Steam is closed or missing.
2. **Session and menu** [045]
   - a main menu: Solo, Host, Join;
   - one session node that hosts or joins over a transport that can be swapped: ENet on one PC for development, Steam for play;
   - joins, leaves and the host leaving handled;
   - solo runs the same code with no peers.
3. **Steam lobbies and invites** [046]
   - a friends-only lobby of up to 4;
   - invites through the Steam overlay, and joining from an invite or a friend's "Join game";
   - the lobby's member list with Steam names, ready-up, and the host starting the run.
4. **Players in the world** [047]
   - each player spawned at the level's start, with their own camera, viewmodel, HUD, screen look and sounds;
   - each player's movement and aim sent to the others and smoothed;
   - teammates seen as third-person bodies (walking, diving, consuming, holding their gun), with a name over their head.
5. **Enemies and waves on the host** [048]
   - enemies, the wave spawner, the enemy doors, drops, the level exit and the level rotation decided by the host;
   - enemies shown on every screen (moving, animating, hit, dying, as bodies);
   - enemies targeting the nearest player they can reach;
   - waves growing with the player count.
6. **Shooting online** [049]
   - every bullet (story 042), grenade and blast decided by the host;
   - the shooter seeing their own shot at once;
   - hits, blood, impacts, points and the hit arcs on the right screens;
   - teammates' guns heard in 3D;
   - no friendly fire.
7. **Physics and time online** [050]
   - tables, railings and bins (stories 036 and 039) simulated by the host and shown smoothly everywhere;
   - slow-motion zones (story 037) placed through the host and seen by all;
   - the kill hitstop made local, so it never freezes the shared world.
8. **Each player's own heart and kit** [051]
   - heart rate, zones, the danger countdown, substances, Shift, superspeed, dive, guns, slots and ammo kept per player;
   - pickups going to whoever takes them;
   - Max Ammo filling everyone.
9. **The economy online** [052]
   - points per player;
   - the ammo crate, vending machine, slot machine (one player at a time, everyone sees it spin) and doors (one buys, all get it) checked by the host;
   - the upgrade cards picked per player with no pause.
10. **Down, revive and the run's end** [053]
    - a failing heart puts a player down, and teammates revive them;
    - a player who bleeds out watches a teammate and returns at the next wave;
    - the run ends when everyone is down;
    - a shared results screen and a restart;
    - level travel once every living player is at the exit.
11. **Co-op screens** [054]
    - a teammate panel on the HUD;
    - Esc opens a menu that does not pause online;
    - the tutorial off online;
    - messages for joins, leaves and lost connections.
12. **Build and playtest** [055]
    - a Windows desktop export that carries GodotSteam;
    - a run with 2, 3 and 4 players on separate PCs through Steam;
    - frame rate, bandwidth and lag measured;
    - a long run with no drift between screens.

## What Abdul does outside the code

- **Before release, not before building:**
  - a Steamworks partner account and an App ID for Last Dose (Steam Direct, paid per app);
  - until then, development uses a test App ID (story 044 confirms which).
- **To test invites:**
  - two Steam accounts on two PCs (a friend's PC counts);
  - Steam cannot show the same account in one lobby twice.
  - Day-to-day work runs two copies on one PC over ENet instead (story 045).
- **Playtesters:** friends for the 3 and 4 player runs (story 055).

## Facts not in the engine reference

The high-level API is in `docs/engine-reference/godot/modules/networking.md`: `ENetMultiplayerPeer`, `@rpc`, `MultiplayerSpawner`, `MultiplayerSynchronizer`, `SceneMultiplayer`. It lists no networking changes in 4.5-4.7.

**NOT SOURCEABLE: GodotSteam for Godot 4.7.2.** Neither GodotSteam nor a Steam multiplayer peer is covered by `docs/engine-reference/godot/`. A web search on 2026-12-13 found GodotSteam GDExtension builds listed for Godot 4.1 and 4.2, and a separate "Steam Multiplayer Peer" extension whose maintainer has paused it. It found no build confirmed for Godot 4.7. Until story 044 has checked this and written `docs/engine-reference/godot/plugins/godotsteam.md`, no story may use a Steam API. Stories 045 and 047-053 are built and tested over ENet, so this gap does not hold them up. Story 046 is blocked on it.

## Decisions to make before building

Proposed with a recommendation each. These are Abdul's to confirm or change. Until they are confirmed, stories 045-055 are **Blocked** on them; story 044 does not need them.

| # | Decision | Recommendation |
|---|---|---|
| D1 | Who runs the shared game | One player hosts on their PC and the others connect to them through Steam. No dedicated server. |
| D2 | When friends can join | In the lobby before a run. Joining a run already under way is a later story. |
| D3 | The host leaves | The run ends for everyone, with a message, back to the menu. No host migration. |
| D4 | A player's heart fails (pass out or heart attack) | They go down. A teammate revives them by holding F beside them for 3 s within 30 s, and the revived player is back at 80 bpm. A player who bleeds out watches a teammate until the next wave starts, then returns at 80 bpm with their guns and the run's starting substances. The run ends when every player is down or out at once. |
| D5 | Points | Each player earns and spends their own. A door bought by one opens for all. Max Ammo fills every player's guns. |
| D6 | What a slow-motion zone slows | Enemies, every bullet, grenades and props, never a player (no teammate is slowed). |
| D7 | The kill hitstop | Online, only the killer's own view and gun pause for it; the shared world never freezes. Solo stays as today. |
| D8 | Upgrade cards between waves | Each player picks their own. Online the game does not pause: the next wave waits for every pick, up to 20 s, then picks at random for anyone left. |
| D9 | Difficulty with more players | Enemies per wave × (1 + 0.5 per extra player), boss health × the player count, in data, tuned in playtest. |
| D10 | The slot machine | One player at a time, and the others see it spin. The gun goes to the player who pulled. Tier Luck and Line Luck are the machine's, so one player's purchase helps everyone. |
| D11 | The tutorial | Off online. Solo keeps it. |
| D12 | Friendly fire | Off: no bullet or blast from a teammate hurts a player. A player's own blast still lowers their own heart rate (story 035). |
| D13 | How players look to each other | The enemies' human rig (story 020) with its own player skin and colour per player, a name over the head, and a code-driven pose for the dive and consuming. Players pass through each other, so nobody blocks a doorway. |

## Stories

| # | Story | Type | Status | ADR |
|---|-------|------|--------|-----|
| 044 | Steam on Godot 4.7: GodotSteam checked, installed and starting | Integration | Ready | N/A |
| 045 | Main menu and the network session: solo, host and join, over ENet first | Integration | Blocked | N/A |
| 046 | Steam lobbies and invites | UI | Blocked | N/A |
| 047 | Players in the world: own view per player, teammates as bodies | Integration | Blocked | N/A |
| 048 | Enemies and waves run by the host | Integration | Blocked | N/A |
| 049 | Shooting online: bullets, grenades and hits run by the host | Integration | Blocked | N/A |
| 050 | Props, slow-motion zones and time online | Integration | Blocked | N/A |
| 051 | Each player's own heart, substances, abilities and pickups | Integration | Blocked | N/A |
| 052 | The economy online: points, buy stations, slot machine, doors and cards | Integration | Blocked | N/A |
| 053 | Down, revive, spectate, run end and level travel | Integration | Blocked | N/A |
| 054 | Co-op screens: teammate panel, no pause online, messages | UI | Blocked | N/A |
| 055 | Windows build with Steam and a 4-player playtest | Integration | Blocked | N/A |

Blocked = waiting on the decisions above (all but 044), and 046 also on story 044's Steam check. Each story names the decisions it needs.
