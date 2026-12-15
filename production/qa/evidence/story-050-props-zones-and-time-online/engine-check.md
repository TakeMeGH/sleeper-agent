# Story 050 engine check (godot-gdscript-specialist, report only, no runs) — condensed
APIs: stable 4.x forms, not in the 4.5-4.7 breaking/deprecated lists. send_bytes/peer_packet, PackedByteArray
encode/decode LE, Quaternion s16 packing, AnimatableBody3D sync_to_physics moved in _physics_process (priority 100,
after props at -10), layer 1024 = layer_11, mask 0. Mixed reliable/unreliable on channel 0 handled in _accept_record.
Every Engine.time_scale write goes through WorldTimeScale. Solo gates verified. Wrap handling right.
Findings (none certain blockers; 1-3 recommended):
1 risk prop_sync.gd:386, :490 typed local assigned before is_instance_valid (freed-instance error) -> check first.
2 risk prop_sync.gd:199 _on_level_loaded not gated on _active (copies left frozen after session end); disconnect
  rotation/roster signals in _on_session_ended/_exit_tree.
3 risk prop_sync.gd:341-346 teammate body enabled before moved (one step at a stale spot; big implied velocity);
  _add_teammate_body copies the local player's current shape (dive shape if mid-dive).
4 bug minor prop_sync.gd:543 integer division without @warning_ignore (parse warning).
5 risk low prop_sync.gd:644-653 rider catch-up flag ignored (late client sees riders drop 0.15 s + latency late).
6 risk low prop_sync.gd:614, :557 _ready_visit not masked & 0xFFFF; _stamp_diff_seconds sign flip after ~59.6 h.
7 style prop_sync.gd:705 hardcoded interval * 1.5 -> PropSyncData.
8 risk verify: transform sync drops scale; level_base.gd:333 _wrap_pushable gives world.basis; warn if not orthonormal.
9 risk low: nav bake geometry_collision_mask in canteen.tscn:34 / plaza.tscn:36 include bit 1024; safe now (teammate
  bodies are not under the NavigationRegion); add & ~1024 in the editor, do not hand-edit.
10 style: zone_sync.gd:533/:336 every EnemySync LEVEL_READY resend triggers a full zone catch-up (gate on visit per
  peer); zone_sync.gd:624 a zone kind not in zone_kinds goes out as 0 and clients reject it (log on host).
11 design question: clients cannot push props by walking (copies refuse; teammate capsule only blocks). Solo is the
  same: "the player is blocked by it but never pushes it" (table.gd header). Not a gap.
12 style: ZoneSync CLIENT_TAKES and *_SIZE constants lack ##; Variant member access in prop_sync get_moving_count/track.
