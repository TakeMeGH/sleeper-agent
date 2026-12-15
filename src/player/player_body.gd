class_name PlayerBody
extends Node3D
## A teammate's body (story 047 part B; D13: how players look). A child of RemotePlayer, driven by its getters and
## signals. It reuses the story 020 rig unchanged: an EnemyVisual built from PlayerBodyData.rig (one skin chosen in
## data, its own sub-resource so no enemy changes), with the skin tinted by the player's slot colour.
##
## - Locomotion: idle, walk or run from RemotePlayer.get_speed() (the rig's foot-matched blend); the body turns with the
##   yaw (RemotePlayer's own rotation).
## - Look pitch: PlayerPoseModifier bends PlayerBodyData.pitch_bones (the gun hangs from spine_b, so it follows).
## - Gun in hand: one enemy gun prop per player gun id (PlayerBodyData.gun_ids), swapped on gun_changed.
## - Shots: the rig's muzzle flash, and its upper-body attack clip (during which its aim turn points the barrel along
##   the look).
## - Dive: code-driven by phase. The body tips about its middle (dive_tilt_degrees, dive_pivot_lift), turns to its travel
##   direction and reaches both arms past the head (two-bone IK in PlayerPoseModifier). Locomotion holds idle.
## - Drinking or smoking: the left hand to the mouth while RemotePlayer.get_consuming_item() is set (IK, held).
## - Reload: the rig's reload pose.
## - Footsteps: the local player's footstep loop (AudioConfig) on an AudioStreamPlayer3D, faded in while walking above
##   AudioConfig.footstep_min_speed, pitched by speed; the landing sound when a dive lands.
## - Shots heard (story 049 part B2): each RemotePlayer.shot_heard plays that gun's shot take (AudioConfig's
##   GunAudioData: clip rotation, volume, pitch scale and variations, as the shooter hears it) on a small pool of
##   AudioStreamPlayer3D voices at the head (PlayerBodyData "Shots heard"). The tail, thump and Overdose layers are
##   the shooter's own only.
## It has no collider (players pass through each other) and is outside the "player" group.
## - Down (story 053, D4): set_down(true) lays the body where it stands (RemotePlayer.set_life), tipped about its middle
##   to PlayerBodyData.down_tilt_degrees over down_fall_seconds, the gun prop hidden; set_down(false) gets it back up
##   over down_rise_seconds. The name follows the head down.
## Time: like RemotePlayer, it runs on real time. Its blends, tilt and footsteps step by the frame time divided by
## Engine.time_scale, and the rig's own time scale is set to 1 / Engine.time_scale, so a local hitstop (shift_ability)
## or slow motion does not freeze the body while RemotePlayer keeps moving it.

const VISUAL_SCENE: PackedScene = preload("res://src/ai/enemy_visual.tscn")
const DATA_PATH: String = "res://assets/data/net/player_body.tres"
const AUDIO_CONFIG_PATH: String = "res://assets/data/audio/audio_config.tres"
## PlayerPoseModifier reach slots.
const SLOT_DIVE_RIGHT: int = 0
const SLOT_DIVE_LEFT: int = 1
const SLOT_CONSUME: int = 2

@export var data: PlayerBodyData
## The local player's audio settings (footstep loop, landing clip, bus, volumes).
@export var audio_config: AudioConfig

var _remote: RemotePlayer
var _pivot: Node3D
var _visual: EnemyVisual
var _skeleton: Skeleton3D
var _rig_modifier: EnemyPoseModifier
var _modifier: PlayerPoseModifier
var _tint_materials: Array[StandardMaterial3D] = []
var _color: Color = Color.WHITE
var _prop: Node3D
var _gun_index: int = -2
var _head_index: int = -1
var _tilt: float = 0.0
## Set from PlayerBodyData.dive_pivot_lift in _ready.
var _lift: float = 0.0
var _reach: float = 0.0
var _consume: float = 0.0
var _turn: float = 0.0
var _travel_yaw: float = 0.0
var _last_position: Vector3 = Vector3.ZERO
var _has_last_position: bool = false
var _steps: AudioStreamPlayer3D
var _landing: AudioStreamPlayer3D
var _step_level: float = 0.0
var _flashes: int = 0
## Story 049 part B2: the shot voices, the next one to cut when all play, shots played, and the no-repeat clip picks.
var _shot_voices: Array[AudioStreamPlayer3D] = []
var _next_shot_voice: int = 0
var _shots_heard: int = 0
var _last_shot_voice: AudioStreamPlayer3D = null
var _last_pick: Dictionary = {}
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
## Pitch share per configured pitch bone (parallel to the modifier's pitch bones).
var _pitch_shares: PackedFloat32Array = PackedFloat32Array()
## Story 053: down (set_down) and how far into the down pose the body is (0 standing, 1 lying).
var _down: bool = false
var _down_amount: float = 0.0


func _ready() -> void:
	if data == null:
		data = load(DATA_PATH) as PlayerBodyData
	if data == null:
		push_error("PlayerBody: %s is missing or not PlayerBodyData; using the built-in defaults." % DATA_PATH)
		data = PlayerBodyData.new()
	if audio_config == null:
		audio_config = load(AUDIO_CONFIG_PATH) as AudioConfig
	_lift = _phase_value(data.dive_pivot_lift, DiveState.Phase.IDLE, data.dive_pivot_height)
	_pivot = Node3D.new()
	_pivot.name = "DivePivot"
	add_child(_pivot)
	if data.rig == null:
		push_error("PlayerBody: PlayerBodyData.rig is not set; the teammate has no body")
	else:
		_visual = VISUAL_SCENE.instantiate() as EnemyVisual
		_pivot.add_child(_visual)
		_visual.setup(data.rig, data.body_height, data.shot_clip)
		_skeleton = _visual.get_skeleton()
		_collect_tint_materials()
		_apply_tint()
		_show_gun(&"")
		if _skeleton != null:
			_head_index = _skeleton.find_bone(String(data.head_bone))
			_rig_modifier = _skeleton.get_node_or_null("PoseModifier") as EnemyPoseModifier
			# Added after the rig's modifier and the hand attachment, so it works on their result.
			_modifier = PlayerPoseModifier.new()
			_modifier.name = "PlayerPoseModifier"
			_skeleton.add_child(_modifier)
			_configure_modifier()
	_apply_pivot()
	_build_audio()
	_remote = get_parent() as RemotePlayer
	if _remote != null:
		_remote.pose_updated.connect(_on_pose_updated)
		_remote.shots_fired.connect(_on_shots_fired)
		_remote.shot_heard.connect(play_shot)
		# Story 049: a short flinch for each hit the teammate took (the stagger clip enemies use).
		_remote.hits_taken.connect(func(_count: int) -> void:
			if _visual != null:
				_visual.play_stagger())
		_remote.gun_changed.connect(_show_gun)
		_remote.dive_phase_changed.connect(_on_dive_phase_changed)


## Tints the skin with the player's slot colour (PlayerBodyData.tint_strength of it). RemotePlayer calls it.
func set_slot_color(color: Color) -> void:
	_color = color
	_apply_tint()


## The tint multiplied into the skin now.
func get_tint() -> Color:
	var tint: Color = Color.WHITE.lerp(_color, data.tint_strength if data != null else 0.0)
	tint.a = 1.0
	return tint


## The head bone's position in the parent's (RemotePlayer's) frame, with the dive tilt; the standing height without a rig.
func get_head_local_position() -> Vector3:
	if _skeleton == null or _head_index < 0:
		return Vector3(0.0, data.body_height, 0.0)
	var head: Vector3 = _skeleton.global_transform * _skeleton.get_bone_global_pose(_head_index).origin
	var parent: Node3D = get_parent() as Node3D
	return parent.to_local(head) if parent != null else head


## Story 053 (D4): lays the body down (true) where it is, or gets it back up (false). RemotePlayer.set_life calls it.
func set_down(value: bool) -> void:
	_down = value
	_apply_gun_visibility()


## Story 053: true while set_down(true) is in force.
func is_down() -> bool:
	return _down


## The rig (EnemyVisual) of this body, or null.
func get_visual() -> EnemyVisual:
	return _visual


## Index into PlayerBodyData.gun_ids of the prop in hand (-1 = none).
func get_gun_prop_index() -> int:
	return _gun_index


## Pose weights now (probes): "tilt" degrees (dive and down together), "down" 0-1 (story 053), "reach" and "consume"
## 0-1, "footsteps" level 0-1.
func get_pose_state() -> Dictionary:
	return {"tilt": _shown_tilt(), "down": _down_amount, "reach": _reach, "consume": _consume, "footsteps": _step_level, "flashes": _flashes,
			"locomotion": _visual.get_locomotion_state() if _visual != null else &""}


func _on_pose_updated() -> void:
	if _remote == null:
		return
	# Real seconds, as RemotePlayer (Engine.time_scale is the local hitstop / slow motion).
	var real_rate: float = 1.0 / maxf(Engine.time_scale, 0.001)
	var delta: float = get_process_delta_time() * real_rate
	var speed: float = _remote.get_speed()
	var diving: bool = _remote.is_diving()
	var phase: int = _remote.get_dive_phase()
	if _visual != null:
		_visual.set_time_scale(real_rate)
		_visual.update_locomotion(0.0 if diving else speed)
		_visual.set_reloading(_remote.is_reloading() and not _down)
	# The dive goes where the player moves: the travel direction from the drawn positions.
	var here: Vector3 = _remote.global_position
	if _has_last_position and delta > 0.0:
		var moved: Vector3 = here - _last_position
		moved.y = 0.0
		if moved.length() > data.dive_travel_min_speed * delta:
			_travel_yaw = atan2(-moved.x, -moved.z)
	_last_position = here
	_has_last_position = true
	var turn_to: float = 0.0
	if diving and data.dive_face_travel and speed >= data.dive_travel_min_speed:
		turn_to = wrapf(_travel_yaw - _remote.get_yaw(), -PI, PI)
	_turn = lerp_angle(_turn, turn_to, minf(1.0, delta / data.dive_turn_seconds))
	rotation.y = _turn
	var k: float = minf(1.0, delta / data.dive_blend_seconds)
	_tilt = lerpf(_tilt, _phase_value(data.dive_tilt_degrees, phase, 0.0), k)
	_lift = lerpf(_lift, _phase_value(data.dive_pivot_lift, phase, data.dive_pivot_height), k)
	_reach = lerpf(_reach, _phase_value(data.dive_reach_weights, phase, 0.0), k)
	var down_seconds: float = data.down_fall_seconds if _down else data.down_rise_seconds
	_down_amount = move_toward(_down_amount, 1.0 if _down else 0.0, delta / maxf(down_seconds, 0.001))
	_apply_pivot()
	_consume = move_toward(_consume, 1.0 if _remote.is_consuming() else 0.0, delta / data.consume_blend_seconds)
	_update_aim()
	_update_modifier()
	_update_footsteps(delta, speed, diving)


func _update_aim() -> void:
	if _visual == null:
		return
	# The rig aims only while the shot clip plays (set_aim_point with aiming false), at a point along the look.
	var look: Vector3 = Vector3(0.0, 0.0, -1.0).rotated(Vector3.RIGHT, _remote.get_pitch())
	var origin: Vector3 = Vector3(0.0, data.aim_origin_height, 0.0)
	_visual.set_aim_point(_remote.global_transform * (origin + look * data.aim_distance), false)


func _update_modifier() -> void:
	if _modifier == null:
		return
	var upright: float = 1.0 - clampf(absf(_shown_tilt()) / maxf(data.pitch_upright_fade_degrees, 0.001), 0.0, 1.0)
	var aim_weight: float = _rig_modifier.aim_weight if _rig_modifier != null else 0.0
	var pitch: float = clampf(-rad_to_deg(_remote.get_pitch()), -data.pitch_max_degrees, data.pitch_max_degrees)
	# The rig's aim turn already points the gun while it shoots, so the lean steps back as it blends in.
	var lean: float = pitch * upright * (1.0 - aim_weight)
	for i: int in _pitch_shares.size():
		_modifier.set_pitch_degrees(i, lean * _pitch_shares[i])
	var frame: Basis = _body_basis()
	_modifier.set_reach(SLOT_DIVE_RIGHT, _to_world(frame, data.dive_reach_offset),
			_to_world(frame, data.dive_elbow_pole).normalized(), _reach)
	_modifier.set_reach(SLOT_DIVE_LEFT, _to_world(frame, _mirror(data.dive_reach_offset)),
			_to_world(frame, _mirror(data.dive_elbow_pole)).normalized(), _reach)
	# The left hand (the gun stays in the right); during a dive the reach wins.
	_modifier.set_reach(SLOT_CONSUME, _to_world(frame, data.consume_mouth_offset),
			_to_world(frame, data.consume_elbow_pole).normalized(), _consume * (1.0 - _reach))


# Resolves every bone the poses use once, after the rig is built (PlayerPoseModifier keeps the indices).
func _configure_modifier() -> void:
	var bones: PackedInt32Array = PackedInt32Array()
	_pitch_shares = PackedFloat32Array()
	for i: int in mini(data.pitch_bones.size(), data.pitch_shares.size()):
		bones.append(_skeleton.find_bone(data.pitch_bones[i]))
		_pitch_shares.append(data.pitch_shares[i])
	_modifier.configure_pitch(bones)
	_configure_reach(SLOT_DIVE_RIGHT, data.right_palm_bone, data.right_arm_bones, data.right_arm_bones[0] if data.right_arm_bones.size() > 0 else "")
	_configure_reach(SLOT_DIVE_LEFT, data.left_palm_bone, data.left_arm_bones, data.left_arm_bones[0] if data.left_arm_bones.size() > 0 else "")
	_configure_reach(SLOT_CONSUME, data.left_palm_bone, data.left_arm_bones, String(data.head_bone))


func _configure_reach(slot: int, palm: StringName, arm: PackedStringArray, anchor: String) -> void:
	if arm.size() < 3:
		push_error("PlayerBody: an arm chain needs 3 bones (upper arm, forearm, wrist end); reach %d is off" % slot)
		_modifier.configure_reach(slot, -1, -1, -1, -1, -1)
		return
	_modifier.configure_reach(slot, _skeleton.find_bone(String(palm)), _skeleton.find_bone(arm[0]),
			_skeleton.find_bone(arm[1]), _skeleton.find_bone(arm[2]), _skeleton.find_bone(anchor))


## The body frame in world space: the rig's own basis (the EnemyVisual faces -Z), so it follows the dive tilt and turn.
func _body_basis() -> Basis:
	return _visual.global_basis.orthonormalized() if _visual != null else global_basis.orthonormalized()


## Body frame (x right, y up the body, z the body's front) to a world vector through [param frame].
static func _to_world(frame: Basis, v: Vector3) -> Vector3:
	return frame.x * v.x + frame.y * v.y - frame.z * v.z


static func _mirror(v: Vector3) -> Vector3:
	return Vector3(-v.x, v.y, v.z)


func _update_footsteps(delta: float, speed: float, diving: bool) -> void:
	if _steps == null:
		return
	var walking: bool = _remote.is_on_floor() and not diving and speed > audio_config.footstep_min_speed
	var fade: float = audio_config.footstep_fade_in_seconds if walking else audio_config.footstep_fade_out_seconds
	_step_level = move_toward(_step_level, 1.0 if walking else 0.0, delta / maxf(fade, 0.001))
	if _step_level <= 0.0:
		if _steps.playing:
			_steps.stop()
		return
	_steps.volume_db = linear_to_db(maxf(audio_config.footstep_volume * _step_level, 0.0001)) + data.footstep_volume_offset_db
	_steps.pitch_scale = clampf(speed / data.footstep_reference_speed, data.footstep_pitch_min, data.footstep_pitch_max) \
			if walking else _steps.pitch_scale
	if not _steps.playing:
		_steps.play()


func _on_shots_fired(_count: int) -> void:
	if _visual == null:
		return
	if _visual.has_muzzle():
		_visual.show_muzzle_flash()
		_flashes += 1
	if data.shot_clip != &"":
		_visual.play_attack()


## Story 049 part B2: plays one shot of the gun [param gun_id] at the head, in 3D on the SFX bus: the gun's shot take
## with the shooter's pitch and volume rules. Silent for a gun with no shot sound. RemotePlayer.shot_heard calls it.
func play_shot(gun_id: StringName) -> void:
	if audio_config == null or _shot_voices.is_empty():
		return
	var gun_audio: GunAudioData = audio_config.get_gun_audio(gun_id)
	if gun_audio == null or gun_audio.shot_clips.is_empty():
		return
	var voice: AudioStreamPlayer3D = null
	for candidate: AudioStreamPlayer3D in _shot_voices:
		if not candidate.playing:
			voice = candidate
			break
	if voice == null:
		voice = _shot_voices[_next_shot_voice]
		_next_shot_voice = (_next_shot_voice + 1) % _shot_voices.size()
	var pitch: float = 1.0 + _rng.randf_range(-gun_audio.shot_pitch_variation, gun_audio.shot_pitch_variation)
	var factor: float = 1.0 + _rng.randf_range(-gun_audio.shot_volume_variation, gun_audio.shot_volume_variation)
	voice.stop()
	voice.stream = _pick_clip(gun_audio.shot_clips, gun_id)
	voice.pitch_scale = pitch * gun_audio.shot_pitch_scale
	voice.volume_db = linear_to_db(maxf(gun_audio.shot_volume * factor, 0.0001)) + data.shot_volume_offset_db
	var parent: Node3D = get_parent() as Node3D
	var head: Vector3 = get_head_local_position()
	voice.global_position = parent.to_global(head) if parent != null else to_global(head)
	voice.play()
	_last_shot_voice = voice
	_shots_heard += 1


## Story 049 part B2: shots played so far (probes).
func get_shots_heard() -> int:
	return _shots_heard


## Story 049 part B2: the voice of the last shot played, or null (probes read its stream, bus and position).
func get_last_shot_voice() -> AudioStreamPlayer3D:
	return _last_shot_voice


# One clip of a gun's takes, never the same one twice in a row (as SfxPlayer._pick).
func _pick_clip(clips: Array[AudioStream], key: StringName) -> AudioStream:
	var index: int = 0
	if clips.size() > 1:
		var last: int = _last_pick.get(key, -1) as int
		index = _rng.randi_range(0, clips.size() - 2)
		if index >= last and last >= 0:
			index += 1
	_last_pick[key] = index
	return clips[index]


func _on_dive_phase_changed(phase: int) -> void:
	if phase == DiveState.Phase.SLIDE and _landing != null and _landing.stream != null:
		_landing.play()


func _show_gun(gun_id: StringName) -> void:
	if _visual == null:
		return
	var index: int = data.gun_ids.find(gun_id)
	if index < 0:
		index = data.fallback_gun_index
	if index >= data.gun_props.size():
		index = -1
	if index == _gun_index:
		return
	_gun_index = index
	if _prop != null and is_instance_valid(_prop):
		_prop.get_parent().remove_child(_prop)
		_prop.queue_free()
	_prop = null
	if index < 0:
		return
	var position_value: Vector3 = data.gun_prop_positions[index] if index < data.gun_prop_positions.size() else Vector3.ZERO
	var rotation_value: Vector3 = data.gun_prop_rotations_degrees[index] \
			if index < data.gun_prop_rotations_degrees.size() else Vector3.ZERO
	var scale_value: float = data.gun_prop_scales[index] if index < data.gun_prop_scales.size() else 1.0
	_prop = _visual.attach_prop(data.gun_props[index], position_value, rotation_value, scale_value)
	_apply_gun_visibility()


func _apply_gun_visibility() -> void:
	if _prop != null and is_instance_valid(_prop):
		_prop.visible = not (_down and data.down_hide_gun)


# The rig's own per-spawn copy of the skin material (EnemyVisual gives each body its own), before the gun is attached.
func _collect_tint_materials() -> void:
	for node: Node in _visual.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance: MeshInstance3D = node as MeshInstance3D
		if mesh_instance == null or mesh_instance.mesh == null:
			continue
		for i: int in mesh_instance.mesh.get_surface_count():
			var material: StandardMaterial3D = mesh_instance.get_surface_override_material(i) as StandardMaterial3D
			if material != null and not _tint_materials.has(material):
				_tint_materials.append(material)


func _apply_tint() -> void:
	var tint: Color = get_tint()
	for material: StandardMaterial3D in _tint_materials:
		material.albedo_color = tint


# The tilt turns the body about its point dive_pivot_height up, which is held _lift above the teammate's position.
# Story 053: the down pose blends over both (eased in and out).
func _apply_pivot() -> void:
	if _pivot == null:
		return
	var turn: Basis = Basis(Vector3.RIGHT, -deg_to_rad(_shown_tilt()))
	var middle: Vector3 = Vector3(0.0, data.dive_pivot_height, 0.0)
	var lift: float = lerpf(_lift, data.down_pivot_lift, smoothstep(0.0, 1.0, _down_amount))
	_pivot.transform = Transform3D(turn, Vector3(0.0, lift, 0.0) - turn * middle)


# Degrees the body is tipped now: the dive tilt, blended into the down tilt (story 053).
func _shown_tilt() -> float:
	return lerpf(_tilt, data.down_tilt_degrees, smoothstep(0.0, 1.0, _down_amount))


func _build_audio() -> void:
	if audio_config == null:
		push_error("PlayerBody: no AudioConfig; the teammate makes no sound")
		return
	_steps = AudioStreamPlayer3D.new()
	_steps.name = "Footsteps3D"
	_steps.stream = audio_config.footstep_clip
	_steps.bus = audio_config.sfx_bus
	_steps.unit_size = data.footstep_unit_size
	_steps.max_distance = data.footstep_max_distance
	add_child(_steps)
	_landing = AudioStreamPlayer3D.new()
	_landing.name = "Landing3D"
	_landing.stream = audio_config.landing_clip
	_landing.bus = audio_config.sfx_bus
	_landing.unit_size = data.footstep_unit_size
	_landing.max_distance = data.footstep_max_distance
	_landing.volume_db = linear_to_db(maxf(audio_config.landing_volume, 0.0001)) + data.footstep_volume_offset_db
	add_child(_landing)
	_rng.randomize()
	for i: int in maxi(data.shot_voices, 1):
		var voice: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
		voice.name = "Shot3D%d" % i
		voice.bus = audio_config.sfx_bus
		voice.unit_size = data.shot_unit_size
		voice.max_distance = data.shot_max_distance
		voice.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		add_child(voice)
		_shot_voices.append(voice)


static func _phase_value(values: PackedFloat32Array, phase: int, fallback: float) -> float:
	return values[phase] if phase >= 0 and phase < values.size() else fallback
