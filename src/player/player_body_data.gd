class_name PlayerBodyData
extends Resource
## How a teammate looks and sounds on this machine (story 047 part B; D13: the enemies' human rig with a player skin
## and colour, a name over the head, code-driven poses, and players pass through each other). Loaded from
## res://assets/data/net/player_body.tres by PlayerBody and PlayerNameTag (children of RemotePlayer).
##
## Frames used below: "body frame" vectors are x = the body's right, y = up the body, z = the body's front (the way the
## teammate faces), in metres. Dive phases index the DiveState.Phase enum: IDLE, DIVE_LAUNCH, AIRBORNE, SLIDE, GET_UP.

@export_group("Rig")
## The story 020 rig (EnemyVisual) settings for a teammate: the skin (one, chosen with forced_skin_index), materials,
## clips, locomotion thresholds, the reload pose, the aim turn and the muzzle flash. Its own sub-resource, so tuning it
## never changes an enemy.
@export var rig: EnemyVisualData
## Height in metres the rig is fitted to (the player's standing body, as the placeholder capsule).
@export_range(1.0, 2.5, 0.01) var body_height: float = 1.8
## Clip played on the upper body when the teammate fires (the rig's attack one-shot; while it plays the rig's aim turn
## points the barrel along the look). &"" = only the muzzle flash.
@export var shot_clip: StringName = &"enemy_attack_pistol_001"
## Height (m above the feet) of the point the look and the shot aim from (about the chest).
@export_range(0.5, 2.0, 0.01) var aim_origin_height: float = 1.4
## Metres ahead along the look of the point the rig's aim turn points the barrel at while the shot clip plays.
@export_range(1.0, 50.0, 0.5) var aim_distance: float = 10.0

@export_group("Slot colour")
## Share of the slot colour multiplied into the skin's albedo (0 = the plain skin, 1 = the skin times the full colour).
## The four slot colours (SessionData.slot_colors) tell the teammates apart and from the enemies' untinted skins.
@export_range(0.0, 1.0, 0.01) var tint_strength: float = 0.75

@export_group("Guns in hand")
## Player gun ids (GunData.gun_id, as in player_sync.tres gun_ids) that have a prop; the arrays below are parallel.
@export var gun_ids: Array[StringName] = []
## Enemy gun prop (story 020 art) shown for each gun id.
@export var gun_props: Array[PackedScene] = []
## Prop position in the hand bone's frame (as RangedGunData.hand_position).
@export var gun_prop_positions: PackedVector3Array = PackedVector3Array()
## Prop rotation in the hand bone's frame, degrees (as RangedGunData.hand_rotation_degrees).
@export var gun_prop_rotations_degrees: PackedVector3Array = PackedVector3Array()
## Prop scale factor (as RangedGunData.hand_scale; above 1 for the longer guns drawn with a shorter prop).
@export var gun_prop_scales: PackedFloat32Array = PackedFloat32Array()
## Index into gun_ids shown while the gun is unknown (&"", or an id not listed); -1 = empty hand.
@export var fallback_gun_index: int = 0

@export_group("Bones")
## Bones the look pitch bends (about the body's side axis), parents first.
@export var pitch_bones: PackedStringArray = PackedStringArray(["spine_b", "head"])
## Share of the look pitch each pitch bone takes (the gun hangs from spine_b, so its share is how far the gun follows).
@export var pitch_shares: PackedFloat32Array = PackedFloat32Array([0.7, 0.3])
## Most degrees the look pitch bends the body in total (either way).
@export_range(0.0, 90.0, 1.0) var pitch_max_degrees: float = 70.0
## Dive tilt (degrees) at which the look-pitch lean has faded out: it fades linearly from full when upright to none at
## this tilt (90 = lying flat), so a diving body does not bend its spine to the look.
@export_range(1.0, 180.0, 1.0) var pitch_upright_fade_degrees: float = 90.0
## The head bone (the name follows it; the hand goes to the mouth from it).
@export var head_bone: StringName = &"head"
## Left arm chain: upper arm, forearm, wrist end (solved to the left palm).
@export var left_arm_bones: PackedStringArray = PackedStringArray(["arm_a_L", "arm_b_L", "arm_b_L_end"])
@export var left_palm_bone: StringName = &"palm_L"
## Right arm chain (the gun hand): upper arm, forearm, wrist end.
@export var right_arm_bones: PackedStringArray = PackedStringArray(["arm_a_R", "arm_b_R", "arm_b_R_end"])
@export var right_palm_bone: StringName = &"palm_R"

@export_group("Dive pose")
## Degrees the whole body tips forward, per dive phase (IDLE, DIVE_LAUNCH, AIRBORNE, SLIDE, GET_UP). 90 = lying flat.
@export var dive_tilt_degrees: PackedFloat32Array = PackedFloat32Array([0.0, 40.0, 80.0, 88.0, 35.0])
## The body point (metres above the feet) the tilt turns about; it stays over the teammate's position.
@export_range(0.0, 2.0, 0.01) var dive_pivot_height: float = 0.9
## Height (metres above the teammate's position) of that point, per dive phase. Lying on the floor (SLIDE) the body's
## middle is about a body's thickness up.
@export var dive_pivot_lift: PackedFloat32Array = PackedFloat32Array([0.9, 0.85, 0.55, 0.2, 0.7])
## Weight (0-1) of the arms reaching forward past the head, per dive phase.
@export var dive_reach_weights: PackedFloat32Array = PackedFloat32Array([0.0, 0.6, 1.0, 1.0, 0.2])
## Where the right palm reaches in the dive, from the right shoulder, body frame (mirrored in x for the left).
@export var dive_reach_offset: Vector3 = Vector3(0.12, 0.5, 0.2)
## Direction the right elbow points in the dive, body frame (mirrored in x for the left).
@export var dive_elbow_pole: Vector3 = Vector3(0.3, 0.0, 1.0)
## Seconds to blend most of the way into a new phase's pose.
@export_range(0.01, 1.0, 0.01) var dive_blend_seconds: float = 0.1
## True: in a dive the body turns to the direction it travels (a dive goes where the player moves, not where they look).
@export var dive_face_travel: bool = true
## Horizontal speed (m/s) below which the travel direction is not trusted (the body keeps the look's heading).
@export_range(0.0, 5.0, 0.05) var dive_travel_min_speed: float = 1.0
## Seconds to turn most of the way to the travel direction.
@export_range(0.01, 1.0, 0.01) var dive_turn_seconds: float = 0.08

@export_group("Down pose")
## Story 053 (D4): a downed teammate lies where they fell. Degrees the whole body tips about dive_pivot_height
## (positive = forward onto the face, as the dive; negative = back onto the back), and its gun prop is hidden.
@export_range(-180.0, 180.0, 1.0) var down_tilt_degrees: float = -88.0
## Height (metres above the teammate's position) of the pivot point while lying (about a body's thickness).
@export_range(0.0, 2.0, 0.01) var down_pivot_lift: float = 0.2
## Seconds the body takes to fall into the down pose, and to get back up (revived), eased in and out.
@export_range(0.05, 3.0, 0.05) var down_fall_seconds: float = 0.6
@export_range(0.05, 3.0, 0.05) var down_rise_seconds: float = 0.8
## True: the gun prop is hidden while down (the player dropped their gun).
@export var down_hide_gun: bool = true

@export_group("Consuming pose")
## Where the left palm goes while drinking or smoking: from the head bone, body frame (in front of the mouth).
@export var consume_mouth_offset: Vector3 = Vector3(0.0, 0.05, 0.13)
## Direction the left elbow points while the hand is at the mouth, body frame.
@export var consume_elbow_pole: Vector3 = Vector3(-0.5, -1.0, 0.3)
## Seconds the hand takes to reach the mouth or come back.
@export_range(0.01, 1.0, 0.01) var consume_blend_seconds: float = 0.25

@export_group("Footsteps")
## Horizontal speed (m/s) at which the footstep loop plays at its recorded pace: the local player's walk speed
## (PlayerController.move_speed 5.0). The local player has no step distance; its footsteps are one loop
## (AudioConfig.footstep_clip) faded in above AudioConfig.footstep_min_speed, and a teammate uses the same.
@export_range(0.5, 20.0, 0.1) var footstep_reference_speed: float = 5.0
## Lowest and highest pitch scale of the loop (speed / reference speed, clamped).
@export_range(0.25, 1.0, 0.01) var footstep_pitch_min: float = 0.8
@export_range(1.0, 4.0, 0.01) var footstep_pitch_max: float = 1.3
## Decibels added to AudioConfig.footstep_volume (and landing_volume) for a teammate.
@export_range(-40.0, 12.0, 0.5) var footstep_volume_offset_db: float = 0.0
## AudioStreamPlayer3D unit_size: metres within which the steps are at full volume.
@export_range(0.1, 50.0, 0.1) var footstep_unit_size: float = 4.0
## AudioStreamPlayer3D max_distance: beyond this many metres the steps are silent.
@export_range(1.0, 200.0, 1.0) var footstep_max_distance: float = 30.0

@export_group("Shots heard")
## Story 049 part B2: the teammate's shots, each the gun's own shot take (AudioConfig.get_gun_audio: clip, volume,
## pitch scale and variations, as the shooter hears it) on one of this many AudioStreamPlayer3D voices at the body's
## head. A full pool cuts its oldest voice.
@export_range(1, 16, 1) var shot_voices: int = 4
## AudioStreamPlayer3D unit_size: metres within which a teammate's shot is at full volume.
@export_range(0.1, 100.0, 0.1) var shot_unit_size: float = 8.0
## AudioStreamPlayer3D max_distance: beyond this many metres a teammate's shot is silent.
@export_range(1.0, 500.0, 1.0) var shot_max_distance: float = 80.0
## Decibels added to the gun's shot volume for a teammate's shot.
@export_range(-40.0, 12.0, 0.5) var shot_volume_offset_db: float = 0.0

@export_group("Name over the head")
## Story 054: the theme whose default font the name uses (the HUD theme, so the name reads like the teammate panel's).
## Only the font is taken: the name's size and outline stay name_font_size and name_outline_size below (world-space
## font pixels at name_pixel_size, not the theme's screen pixels). Null, or a theme without a default font = the
## Label3D's own default font.
@export var name_theme: Theme
## Metres between the head bone and the name.
@export_range(0.0, 1.0, 0.01) var name_offset: float = 0.35
@export_range(8, 256) var name_font_size: int = 48
## Outline width in font pixels.
@export_range(0, 64) var name_outline_size: int = 14
@export var name_outline_color: Color = Color(0.0, 0.0, 0.0, 1.0)
## Metres per font pixel at close range (48 px is then 0.24 m tall).
@export_range(0.0005, 0.05, 0.0001) var name_pixel_size: float = 0.005
## Beyond this many metres from the camera the name keeps its on-screen size (it grows with the distance, so it stays
## readable across the level); nearer it keeps its world size.
@export_range(0.5, 100.0, 0.5) var name_constant_size_distance: float = 6.0
## Most the name grows (times its close-range size).
@export_range(1.0, 50.0, 0.5) var name_max_scale: float = 8.0
## Share of its current size the name's distance scale must move by before its pixel_size is changed (changing it
## rebuilds the text mesh, so it is not done for every small step).
@export_range(0.0, 0.5, 0.005) var name_resize_threshold: float = 0.02
## Render priority of the name's text (the outline draws one below), so it draws over other transparent things.
@export_range(-128, 127) var name_render_priority: int = 10

@export_group("Name behind walls")
## The name draws through walls (no depth test); while a wall is between the camera and the head it fades to this alpha.
@export_range(0.0, 1.0, 0.01) var name_occluded_alpha: float = 0.3
## Seconds between two wall checks (a ray from the camera to the head).
@export_range(0.02, 2.0, 0.01) var name_check_interval_seconds: float = 0.1
## Seconds the fade between visible and occluded takes.
@export_range(0.01, 2.0, 0.01) var name_fade_seconds: float = 0.25
## Physics layers that count as walls for the check (the local player's own body is always excluded).
@export_flags_3d_physics var name_occlusion_mask: int = 1
