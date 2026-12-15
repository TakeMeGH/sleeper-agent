class_name TimeZoneVoices
extends RefCounted
## Story 037: positional voices inside a slow-motion zone are pitched down, per voice, wherever the listener stands
## (TimeZones.voice_pitch_at at the voice's position). Every AudioStreamPlayer3D that enters the tree is tracked, so the
## sound sources need no change. A voice under a node in TimeZones.EXEMPT_GROUP (slot machine, buy stations) is never
## touched; a voice under the player is the caster's own and the caster's zone skips it.
## A source that sets its own pitch_scale later (a random pitch per shot) is respected: the new value becomes the base.
## Story 050 (D6): a voice under a teammate's body (RemotePlayer) is a player's voice too; online TimeZones skips every
## zone for a player (TimeZones.is_player), so no player's voice is ever pitched online (a teammate inside someone's
## zone sounds at full speed). Each machine pitches from the zones it holds (on a client, the host's mirrored ones).
## Solo is unchanged.

const PLAYER_GROUP: StringName = &"player"

## voice -> {&"base": float, &"applied": float} for voices currently re-pitched.
var _changed: Dictionary = {}
## Tracked voices in the tree -> the player node above each (or null), cached at registration. Exempt voices are never
## added; a voice leaving the tree is dropped.
var _voices: Dictionary = {}
var _tree: SceneTree


## Starts tracking every AudioStreamPlayer3D in tree and every one added later.
func attach(tree: SceneTree) -> void:
	if tree == null or _tree != null:
		return
	_tree = tree
	_tree.node_added.connect(_on_node_added)
	for node: Node in _tree.root.find_children("*", "AudioStreamPlayer3D", true, false):
		_on_node_added(node)


## Stops tracking (restores every pitch first).
func detach() -> void:
	restore_all()
	if _tree != null and _tree.node_added.is_connected(_on_node_added):
		_tree.node_added.disconnect(_on_node_added)
	_tree = null
	_voices.clear()


## Re-pitches every tracked voice from the zones (call once per physics frame).
func update(zones: TimeZones) -> void:
	if not zones.has_zones() and _changed.is_empty():
		return
	for voice: AudioStreamPlayer3D in _voices:
		var factor: float = zones.voice_pitch_at(voice.global_position, _voices[voice] as Node)
		_apply(voice, factor)


## Gives every re-pitched voice its own pitch back.
func restore_all() -> void:
	for voice: Variant in _changed.keys():
		if is_instance_valid(voice):
			var entry: Dictionary = _changed[voice]
			var v: AudioStreamPlayer3D = voice as AudioStreamPlayer3D
			if is_equal_approx(v.pitch_scale, entry[&"applied"] as float):
				v.pitch_scale = entry[&"base"] as float
	_changed.clear()


## Number of voices currently re-pitched (for probes).
func get_changed_count() -> int:
	return _changed.size()


func _apply(voice: AudioStreamPlayer3D, factor: float) -> void:
	var entry: Dictionary = _changed.get(voice, {})
	if entry.is_empty():
		if is_equal_approx(factor, 1.0):
			return
		entry = {&"base": voice.pitch_scale, &"applied": voice.pitch_scale}
		_changed[voice] = entry
	elif not is_equal_approx(voice.pitch_scale, entry[&"applied"] as float):
		# The source set a new pitch since the last frame: that is the new base.
		entry[&"base"] = voice.pitch_scale
	var base: float = entry[&"base"]
	if is_equal_approx(factor, 1.0):
		voice.pitch_scale = base
		_changed.erase(voice)
		return
	var pitch: float = maxf(base * factor, 0.01)
	if not is_equal_approx(voice.pitch_scale, pitch):
		voice.pitch_scale = pitch
	entry[&"applied"] = voice.pitch_scale


func _on_node_added(node: Node) -> void:
	var voice: AudioStreamPlayer3D = node as AudioStreamPlayer3D
	if voice == null or _voices.has(voice):
		return
	var walk: Node = voice
	var player_node: Node = null
	while walk != null:
		if walk.is_in_group(TimeZones.EXEMPT_GROUP):
			return
		if player_node == null and (walk.is_in_group(PLAYER_GROUP) or walk is RemotePlayer):
			player_node = walk
		walk = walk.get_parent()
	_voices[voice] = player_node
	voice.tree_exiting.connect(_on_voice_exiting.bind(voice), CONNECT_ONE_SHOT)


## A voice leaving the tree (freed or pooled away) stops being tracked and gets its own pitch back.
func _on_voice_exiting(voice: AudioStreamPlayer3D) -> void:
	_voices.erase(voice)
	if _changed.has(voice):
		var entry: Dictionary = _changed[voice]
		if is_equal_approx(voice.pitch_scale, entry[&"applied"] as float):
			voice.pitch_scale = entry[&"base"] as float
		_changed.erase(voice)
