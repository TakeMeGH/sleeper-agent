# p050 probe-fix round (qa-tester), condensed by the orchestrator
Final runs on the code after the engine-check fixes: props-3 35/0, zones-5 42/0, time-5 32/0, late-3 17/0, solo-3 7/0;
0 script errors in every run. No threshold loosened. FAILs on the way were all probe faults:
- zones-3: the spot search asked for 13 m + 8 m clear; the canteen has none -> 7 m through, 7 m / 4.5 m to the sides;
  the host's baseline walk is the same path before any zone exists.
- zones-4: a teleport frame (the probe putting the host back at its start) in the speed window -> steps > 40 m/s are
  teleports (superspeed ~12 m/s).
- time-3/4: the client aimed at the enemy's spawn point; the still enemy stood 0.65 m off it (pushed off a prop) ->
  aims at the puppet where it stands; time-5 killed with 1 shot.
- round 1 (run1/): props-1 at-rest rows paired across the level change (keyed by visit+id now), the railing's
  one-frame floor dip; zones-1/2 and time-1 walks blocked by props (path check now includes props' layers, no props
  removed); late-1 snap logic.
Measured (final runs):
- Props moving (867 rows): position mean 0.0008 / max 0.0683 m; rotation 0.022 / 2.056 deg; collider 0.0008 / 0.0667 m
  (thresholds 0.05/0.25 m, 3/20 deg). At rest (6112 rows): max 0.0001 m, 0.000 deg, collider 0.0001 m (0.005 m, 0.5 deg).
- Nothing sent at rest: 115 records before and after a 3.5 s window on both machines; 424 sent / 424 received, 7 REST.
- Railing off the balcony: host fell 8.44 m, copy 8.435 m; rest y 0.0489 both.
- Balcony wall stops the client (-0.302 m along the railing line; wall centre plane 0.199 m).
- Client walks into a resting copy: 1.300 -> 0.351 m off the footprint, copy unmoved.
- Host table pushed at the client's teammate body: moved 0.849 m, stopped with its footprint 0.351 m from the body.
- Teammate body layer 1024 mask 0, 0.000 m from the RemotePlayer; enemy mask 259, player 769, shot 4294965487 exclude 1024.
- Riders: host 1 event, client 1 received, 1 applied.
- Slowed enemy (zones-5): 403/403 host frames at 0.300; puppet error mean 0.0002 / max 0.0116 m over 392 frames,
  enemy moved 5.00 m (0.10 / 0.35 m).
- Zone centre 0.0000003 m (client's zone) / 0.0000004 m (host's); owners right; answer 0.0175 s; effect 7.05 s then
  8.00 s cooldown; ends on both; cheat requests refused ORIGIN + RATE, client got 2 REFUSED.
- Bullets slowed to 0.300 on both (22 / 24 bullet-frames); grenades 0.300 (18 each).
- Teammate speed in another's zone (inside vs the same walk with no zone): host in client's zone x1.0014 (host) /
  x0.9990 (client); client in host's zone x0.9990 (client) / x0.9930 (host). time_scale_at for the teammate 1.0 on
  every inside frame (108 / 110).
- Superspeed: client 11.702 vs 6.493 m/s x1.8022 (want 1.80 +-5%); host sees x1.7965; enemy step unchanged
  (0.0583-0.0584 m/frame both); client bullet at exactly shot.speed (120 m/s, ratio 1.0000).
- Client's kill hitstop: client PlayerTime multiplier / view scale 0.050 (3 rows) while the walker puppet kept stepping
  (0.0581 vs 0.0580 m); host multiplier 1.000. Host's own kill 0.050 over 6 rows, walker kept stepping.
- Engine.time_scale exactly 1.0 on every physics frame: 713 client, 715 host. WorldTimeScale writes 0, online_writes 0,
  refused 0 on both.
- Voices: no player voice re-pitched (0 frames both); the ranged enemy's shot voice re-pitched 423 frames on each.
- Late: client loaded 8 s late; Prop3 knocked over and the host's zone placed 2.6 s after the host arrived; copy drawn
  lying at 0.00000 m / 0.000 deg on its first row; zone by catch-up for visit 1 (1.32 s left when checked).
- Solo: no PropSync / ZoneSync, TimeZones SOLO; table tumbles and rests (tilt 90); zone owned by the player; hitstop
  Engine.time_scale 0.05 with WorldTimeScale writes 2 (online_writes 0), back to 1.0.
- Every rejected/unknown packet counter (PlayerRoster, EnemySync, ShotSync, ZoneSync, PropSync) 0 on both machines in
  every run; PropSync hash_mismatches 0.
