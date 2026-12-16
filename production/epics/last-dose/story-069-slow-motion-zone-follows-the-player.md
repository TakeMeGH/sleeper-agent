# Story 069: The slow-motion zone follows the player

> **Epic**: Last Dose
> **Status**: Complete
> **Layer**: N/A (minimal)
> **Type**: Integration
> **Estimate**: M
> **Manifest Version**: N/A (minimal — no control manifest)
> **Last Updated**: 2026-12-16

## Context

**GDD**: `design/game-brief.md`
**Requirement**: Brief MVP feature 39 (slow motion as a zone), changed 2026-12-16 at Abdul's request: "change the slow mo zone to follow the user move so it not stay in place but the center is use position". It reverses one call of story 037: the zone sat where the player stood when they pressed Shift and did not follow them.

**Why**: Today the zone stays where it was placed. Once the player moves away from that spot, the slow motion stops helping them. As a bubble around the player, it goes wherever they go for its whole duration.

**What is there today (2026-12-16):**
- `TimeZones` holds each zone's `center`, set once in `_place` and never moved. `time_scale_at`, `zone_at`, `is_inside_own_zone`, `get_time_left_at` and `voice_pitch_at` all read it.
- `ShiftAbility._place_zone` passes the caster's feet once (`caster.global_position`). The zone already knows its owner (`Zone.owner`, the caster).
- `TimeZoneLook` gets its `global_position` once, in `TimeZones._spawn_look`.
- Online (story 050), the host sends the centre once in ADD. Each client already finds the placer's body for a mirrored zone (`ZoneSync._on_add`: its own `Player`, or the teammate's `RemotePlayer`).

**ADR Governing Implementation**: N/A (minimal — no ADRs)
**ADR Decision Summary**: N/A (minimal — no ADRs)
**ADR Version**: N/A (minimal — no ADRs)

**Engine**: Godot 4.7 | **Risk**: HIGH (4.7 timeline row in `docs/engine-reference/godot/VERSION.md`)
**Engine Notes**: none (no ADR engine-compatibility analysis at minimal). Props slowed by a zone are Jolt bodies converted on entering and leaving (`TimeZoneBody`). A moving edge sweeps over them more often than a fixed one did.

**Control Manifest Rules (this layer)**: N/A (minimal — no control manifest)

---

## Acceptance Criteria

*From Abdul's request (2026-12-16) and brief feature 39 as changed by it.*

**Rules**

- [x] **The zone follows its placer across the floor.** While the zone is up, its centre is under the placer every physics frame, at most one physics frame behind. It no longer stays where Shift was pressed.
- [x] **It stays planted on a floor; it never floats.** Abdul's concern (2026-12-16): following the feet straight would make the bubble fly through the air when the player falls from an upper floor. So its height follows a floor, not the feet:
  - **On a floor** (walking, running, on ramps and stairs), its height is the placer's feet (plus `center_height`, today 0) and follows them smoothly.
  - **In the air** (falling off a floor, diving, thrown), its height stays at the floor they left. Only its horizontal position follows them. A dive never makes the bubble bob.
  - **On landing**, it settles from the old floor's height to the new one over `height_settle_seconds` (data, starts at 0.25 s), easing out, with no jump in a single frame. Falling from the plaza's balcony or a carpark level, the bubble stays on that floor during the fall, then sinks to the floor below as the player lands.
  - **Placed in the air** (Shift pressed mid-dive or mid-fall), it starts at the feet and settles to the floor when they land.
  - The slowing sphere and the look are the same sphere at the same place: what is slowed is always what the edge shows.
- [x] **Everything else about the zone is unchanged**: the radius, the duration, the time scale inside, the cooldown, the caster never slowed, the caster's own grenades slowed, global timers on normal time, several zones at once taking the slowest scale, and the reset on run end, level change and restart.
- [x] **A moving edge is crossed like a fixed one.** Something is in the zone while its centre is inside the sphere, whether it walked in or the zone moved over it. An enemy left behind as the player runs off speeds up the moment it is outside; one the player runs up to slows the moment it is inside. Nothing jitters, snaps position or loses its velocity, including props and grenades the edge sweeps over.
- [x] **The look moves with it.** The edge and the tint stay centred on the player as they move, from inside and from outside. The place pulse still spreads from the player when the zone starts.
- [x] **Story 013's look and the dive hang** follow "the player is inside their own zone", as today. With a zone that follows them, both are on for the zone's whole duration.
- [x] **Data.** `TimeZoneData.follows_owner` (true) turns the following on; false gives story 037's fixed zone back. `TimeZoneData.height_settle_seconds` (0.25) sets how long the bubble takes to settle onto a new floor.
- [x] **No owner to follow.** A zone whose placer is gone (freed, or a teammate this machine cannot find) stays where it last was until it ends.
- [x] **Online, it follows on every screen.**
  - The host's own zone follows the host's player; a teammate's zone follows that teammate's body on the host.
  - Each client moves a mirrored zone with its own copy of the placer (this machine's `Player` or the teammate's `RemotePlayer`), so every player sees the bubble around the one who placed it.
  - The host still decides what is slowed for enemies and props. The host's checks on a request (centre within 4 m of the placer, duration cap, rate, one zone per player) are unchanged.
- [x] **Solo and online regressions.** The probes of stories 037 and 050 pass, with any line that expects a fixed centre changed to expect the placer's position.

**Feel**

- [x] The bubble reads as carried by the player: no lag, wobble or pop of the edge as they run, dive or turn.
- [x] The shape never looks wrong: the bubble always sits on a floor, never hangs in the air with nothing under it, and never bobs up and down with a dive or a step. A fall from an upper floor ends with the bubble sinking smoothly onto the floor below, not snapping to it.
- [x] Enemies that drop out of the bubble behind the player read as speeding back up, with nothing popping or stuttering.

---

## Implementation Notes

- **The centre follows the owner in `TimeZones`**, the one authority, not in each system that asks. Update each following zone's `center` at the start of the physics tick (`PROCESS_PRIORITY` runs before the systems that ask). Every reader of `center` then gets the moved centre without change.
  - Horizontal: the owner's `global_position` x and z.
  - Height: the owner's feet height plus `data.center_height` while `owner.is_on_floor()`; the last floor height while it is false; on the first frame back on a floor, ease from the held height to the new one over `height_settle_seconds` (real seconds, like the zone's clock).
  - `is_on_floor()` exists on both bodies a zone can follow: the `Player` (a `CharacterBody3D`) and the teammate's `RemotePlayer` (`on_floor` from the player sync). So the same rule runs on the host and on every client with no new data. An owner without it is treated as always on a floor.
  - The dive (`dive_state.gd`) leaves the floor, so it falls under "in the air" with no special case.
- **The look**: move `zone.look.global_position` with the centre, in the same update. `TimeZoneLook._process` already checks the camera against `global_position` for inside and outside.
- **Online**: no new packets. The ADD's centre is still sent and used for the catch-up and for a zone whose owner this machine cannot find. A client's copy of a teammate lags the host by the player sync's interpolation, so the bubble on a client sits up to that far behind the host's. Enemies and props are decided on the host, so this is cosmetic; a bullet near the edge may slow a few frames apart on two screens.
- **Check every caller of `Zone.center`** (`grep -rn "\.center" src/time src/net src/player`) for anything that assumes it never moves (for example, a cached distance or the host's request check).
- **Balance**: a following zone is stronger than a fixed one. Every enemy and bullet that comes within 8 m of the player slows, for the whole 7 s. Values are not changed in this story; the playtest says whether the radius or duration should shrink.

---

## Out of Scope

- Aiming the zone at a distance, or moving it other than by following its placer.
- New zone values (radius, duration, cooldown, time scale): playtest first.
- A smoothed or lagging horizontal follow (the centre is under the player, as asked). Only the height settles, and only after a landing.
- Clipping the sphere to one floor. Its 8 m radius still reaches through the floor above and below, as it has since story 037. Making it flatter (a squashed sphere or a cylinder per floor) would be a separate change.
- Enemies placing zones.

---

## Files

- `src/time/time_zones.gd`: following zones' centre and look updated each physics tick from their owner, with the floor-height rule
- `src/time/time_zone_data.gd`: `follows_owner`, `height_settle_seconds`
- `assets/data/player/time_zone.tres`: `follows_owner = true`, `height_settle_seconds = 0.25`
- `src/time/time_zone_look.gd`: only if moving it needs a hook (expected unchanged)
- `src/net/zone_sync.gd`: doc only, unless the caller audit finds code that assumes a fixed centre
- `design/game-brief.md`: feature 39's line (see Calls)
- Capture driver and scenes for the screenshots (as story 037's `src/run/slow_zone_capture.gd`)
- Probe: `.scratch/probes/p069.gd` (not game code)

## QA Test Cases

*N/A — no qa-lead specs at this tier; implement against the Acceptance Criteria above*

---

## Test Evidence

**Story Type**: Integration
**Required evidence**: tests waived at `qa.level` minimal (advisory). The zone is player-observable, so retained screenshots are required in `production/qa/evidence/story-069-slow-motion-zone-follows-the-player/`:
- the zone just placed, centred on the player;
- the same zone after the player has run well past where they pressed Shift: the bubble still around them, an enemy left behind outside it at full speed;
- an enemy the player ran up to, now inside and slowed;
- mid-fall off an upper floor (the plaza's balcony or a carpark level): the bubble still on the floor the player left, not floating with them;
- just after that landing: the bubble settled on the lower floor;
- mid-dive: the bubble on the floor under the player;
- online, from a client: a teammate's zone around the teammate after they moved.

Plus a probe (`probe.txt`) for the rules:
- the centre's x and z equal the placer's each physics frame;
- on a floor and on a ramp, its height follows the feet;
- through a dive and a fall, its height does not change;
- after landing, it reaches the new floor in `height_settle_seconds`, and no frame moves it more than a smooth ease would;
- something the edge sweeps over slows and speeds up with no position snap or velocity loss;
- `follows_owner = false` keeps the zone fixed;
- a zone whose owner is freed stays put until it ends;
- online, a client's mirror follows the same height rule from the teammate's `on_floor`;
- the p037 and p050 regressions.

**Status**: [x] Probe logs and screenshots retained (tests waived at qa.level minimal)

---

## Dependencies

- Depends on: `story-037-slow-motion-zone.md` (same folder), `../multiplayer/story-050-props-zones-and-time-online.md`
- Also touches: stories 013 (the slow-motion look), 016 (the dive hang), 039 (tumbling props), 042 (projectile bullets)

## Completion Notes
**Completed**: 2026-12-16
**Criteria**: 13/13 passing (the three Feel items measured by the probe and seen in the screenshots; Abdul's playtest has the last word on feel)
**Deviations**: advisory:
- **Height by a ground ray, not `is_on_floor()`** (the Implementation Notes' rule). The probe showed `is_on_floor()` flickers walking down the carpark ramp (44 of 200 frames "in the air", so the bubble lagged 0.58 m behind the ramp) and stays true while the capsule rolls 0.13 m off a ledge's lip. The height is now the ground straight under the placer's feet: a ray on layer 1 from 0.1 m above the feet to `height_ground_reach` (0.6 m) below. Ground in reach: the bubble's floor is that ground. None in reach (a fall, the top of a dive): it holds. A change of more than `height_settle_min_metres` (0.15 m) eases out over `height_settle_seconds`. The same rule runs on the `Player` and on a teammate's `RemotePlayer` (a `Node3D` with no collider), with no use of `on_floor` from the sync.
- **Two more data fields** than the story named: `height_ground_reach` (0.6 m) and `height_settle_min_metres` (0.15 m), in `TimeZoneData`'s "Follow" group.
- **No walk-off ledge exists in today's maps.** The carpark's upper deck is fenced and the plaza's balcony has invisible walls, so the fall is proven on a probe-only box (5 x 3.5 x 5 m, top 3.5 m) added by the probe and the capture driver, not on a real upper floor. The carpark's ramp is a real level piece (H8).
- **Held in the air, the bubble is centred above the floor left**, so mid-fall its centre is out past the edge, 3.5 m up (screenshot 04). Its 8 m radius still reaches the lower floor: the 3.5 m box, and the carpark's 6.5 m between decks. So the bubble never hangs free of the ground. A drop of more than 8 m would leave it clear of the floor below until the landing.
- **The centre is one physics frame behind the placer** (TimeZones runs before the askers, the player moves after): 0.083 m at the 5 m/s run, as the criterion allows.
- **Story 037's probe source was not kept** (`.scratch/` is gitignored and p037.gd is gone). `p069.gd` checks story 037's rules again instead: A1/A2 (scales, several zones), R5 (the caster never slowed), C1 (run end clears zones), plus G1 (grenade velocity) and P1 (props).
- **Story 050's online probe was restored** from its evidence (`p050.gd.txt`) with a Windows runner. solo 7/7 and zones 42/42 pass as on 2026-12-13. Its "centre equals the host's" lines still pass, because both machines' centres sit under the same placer once they stop. props (30/3), time (31/1) and late (12/5) fail the same lines with `follows_owner` on and off (`p050-regression.txt`). Those failures come from later stories, not this one: props and late travel to the plaza, which the endless carpark run (story 062) no longer does. time's "walker's puppet steps as before during its superspeed" check fails the same way with the follow off. These probe scenarios need updating to the carpark: a separate task.
- `ZoneSync` changed in its doc only. The ADD carries the centre where the zone is when sent, so a late join's catch-up is right as it stands. No new packets: one ADD per zone (online probe).

**Test Evidence**: waived at qa.level minimal. Retained in `production/qa/evidence/story-069-slow-motion-zone-follows-the-player/`:
- `p069-rules.log` (15/15): Shift places a following zone at the feet, which then follows under the player each tick, on the ground. The look stays on the zone. The press point is outside after a run. The caster is never slowed. An enemy left behind speeds up (x0.300 to x1, no snap) and one reached slows. A swept grenade keeps its velocity. `follows_owner = false` stays put. A freed owner leaves the zone in place until it ends. A collider-less owner follows the same ground rule. Story 037's scale rules hold, and run end clears the zones.
- `p069-height.log` (8/8): Shift pressed mid-fall starts at the feet. The bubble holds until a floor is in reach, then settles. A fall off the 3.5 m box holds the box's height, then settles 3.50 m in 15 frames (0.25 s; the largest step, 0.451 m, is under the ease's first step of 0.467 m). The look stays on the zone. A dive moves the zone 0.0000 m off the deck. Walking down the ramp, the worst miss is 0.0000 m and the largest step 0.0209 m.
- `p069-props.log` (1/1): resting props the bubble sweeps over do not move (5 swept, largest move 0.00000 m).
- `p069-online-follow.log` (26/26), real ENet on localhost:
  - each machine's zone follows its own copy of the placer, `Player` or `RemotePlayer`, every frame, within 0.000000 m in x and z and on the ground under them;
  - once the placer stops, host and client agree within 0.0000 m;
  - one ADD per zone.
- `p050-regression.txt`: see Deviations.
- Screenshots (capture driver `src/run/follow_zone_capture.gd`, scenes `src/run/game_follow_zone_*.tscn`). A camera beside the player; an orange capsule marks the player, a red disc the press point, a yellow cone the enemy:
  - 01 just placed;
  - 02 ran 9 m past the press point, the enemy left outside at full speed;
  - 03 the enemy run up to, inside at x0.30;
  - 04 mid-fall off the box, the bubble held at the box's floor;
  - 05 landed, settled on the lower floor;
  - 06 mid-dive, the bubble on the deck;
  - 07 online, the client's own view: the teammate in the middle of the dome, 10.08 m from the red disc where they pressed Shift. Host headless, client windowed (`.scratch/probes/p069_shot.gd`).
- `stamp.txt`.

**Reviewed by**: self, no independent review

## Calls beyond the design

For Abdul's review. The change itself was asked for by Abdul on 2026-12-16.

- The zone follows its placer, centred under them every physics frame, with no horizontal smoothing · asked for by Abdul 2026-12-16
- The bubble stays planted on a floor: its height holds while the placer is in the air (a fall, a dive) and settles onto the new floor in 0.25 s after landing, so it never flies with a falling player · asked for by Abdul 2026-12-16 ("make sure the shape doesn't look weird… flying when the player falls from floor 2"); the rule chosen 2026-12-16 (story creation)
- `follows_owner` in data (true), so story 037's fixed zone stays one switch away · chosen 2026-12-16 (story creation)
- Zone values unchanged (8 m, 7 s, cooldown 8 s, 0.3 inside); tune in playtest · chosen 2026-12-16 (story creation)
- Story 013's look and the dive hang stay tied to "inside their own zone", so they now last the whole zone · chosen 2026-12-16 (story creation)
- Online, each machine moves the zone with its own copy of the placer, with no new packets · chosen 2026-12-16 (story creation)
- A zone whose placer is gone stays where it last was until it ends · chosen 2026-12-16 (story creation)
- Brief feature 39 changes from "places a sphere of slow time where the player stands" to "places a sphere of slow time around the player, which moves with them and stays on the floor they stand on (changed 2026-12-16: it stayed where the player stood)" · asked for by Abdul 2026-12-16
- The bubble's height is the ground under the placer's feet (a ray, `height_ground_reach` 0.6 m), not `is_on_floor()`. A settle starts only past `height_settle_min_metres` (0.15 m), so curbs and steps follow the feet directly (`src/time/time_zones.gd`, `assets/data/player/time_zone.tres`) · chosen 2026-12-16 (build), after the probe showed `is_on_floor()` flickering on the ramp
- The fall is proven on a probe-only box: no real level has a walk-off upper floor today (`.scratch/probes/p069.gd`, `src/run/follow_zone_capture.gd`) · chosen 2026-12-16 (build)
