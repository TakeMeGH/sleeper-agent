class_name PlayerPoseModifier
extends SkeletonModifier3D
## A teammate's code-driven poses on the story 020 rig (story 047 part B, D13). A child of the Skeleton3D added after
## the rig's own EnemyPoseModifier, so it works on the pose after the clips, the reload lean and the aim turn.
##
## 1. Look pitch: bends bones about the skeleton's X axis (the body's side axis; positive = forward, as
##    EnemyPoseModifier).
## 2. Reaches: a palm is moved toward a target (an anchor bone plus a world offset), and its arm chain (upper arm,
##    forearm, wrist end) is solved to it with an analytic two-bone IK, the elbow turned toward a pole. The palm is then
##    put where the wrist ends, so a target out of reach never pulls the hand off the arm. The rig's palms hang from
##    spine_b, not from the arms, so this is also what keeps the arms on the hands.
##
## PlayerBody resolves every bone index once (configure_pitch, configure_reach) after the rig is built; each frame it
## only changes the typed values in place (set_pitch_degrees, set_reach), so the pose allocates nothing per frame.

## Fixed reach slots, applied in index order. PlayerBody uses 0 = the right arm's dive reach, 1 = the left arm's dive
## reach, 2 = the left hand to the mouth.
const REACH_SLOTS: int = 3

var _pitch_bones: PackedInt32Array = PackedInt32Array()
var _pitch_degrees: PackedFloat32Array = PackedFloat32Array()
var _reach_palm: PackedInt32Array = PackedInt32Array([-1, -1, -1])
var _reach_upper: PackedInt32Array = PackedInt32Array([-1, -1, -1])
var _reach_lower: PackedInt32Array = PackedInt32Array([-1, -1, -1])
var _reach_end: PackedInt32Array = PackedInt32Array([-1, -1, -1])
var _reach_anchor: PackedInt32Array = PackedInt32Array([-1, -1, -1])
## World offset (metres) from the anchor bone, per slot.
var _reach_offset: PackedVector3Array = PackedVector3Array([Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])
## World direction the elbow points, per slot.
var _reach_pole: PackedVector3Array = PackedVector3Array([Vector3.DOWN, Vector3.DOWN, Vector3.DOWN])
var _reach_weight: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0])


## Sets the bones the look pitch bends (skeleton bone indices, parents first; -1 = missing, skipped). Their degrees
## start at 0.
func configure_pitch(bones: PackedInt32Array) -> void:
	_pitch_bones = bones
	_pitch_degrees.resize(bones.size())
	_pitch_degrees.fill(0.0)


## Degrees about the skeleton X axis (positive = forward) for the pitch bone at [param index] (configure_pitch order).
func set_pitch_degrees(index: int, degrees: float) -> void:
	if index >= 0 and index < _pitch_degrees.size():
		_pitch_degrees[index] = degrees


## Sets the bones of reach [param slot] (skeleton bone indices; any -1 turns the slot off). Its weight starts at 0.
func configure_reach(slot: int, palm: int, upper: int, lower: int, end: int, anchor: int) -> void:
	if slot < 0 or slot >= REACH_SLOTS:
		return
	_reach_palm[slot] = palm
	_reach_upper[slot] = upper
	_reach_lower[slot] = lower
	_reach_end[slot] = end
	_reach_anchor[slot] = anchor
	_reach_weight[slot] = 0.0


## The target of reach [param slot] this frame: [param offset] (world, metres) from its anchor bone, the elbow toward
## [param pole] (world direction), blended in by [param weight] 0-1 (0.001 or less = off).
func set_reach(slot: int, offset: Vector3, pole: Vector3, weight: float) -> void:
	if slot < 0 or slot >= REACH_SLOTS:
		return
	_reach_offset[slot] = offset
	_reach_pole[slot] = pole
	_reach_weight[slot] = weight


## The weight of reach [param slot] (probes).
func get_reach_weight(slot: int) -> float:
	return _reach_weight[slot] if slot >= 0 and slot < REACH_SLOTS else 0.0


func _process_modification() -> void:
	var skeleton: Skeleton3D = get_skeleton()
	if skeleton == null:
		return
	for i: int in mini(_pitch_bones.size(), _pitch_degrees.size()):
		var index: int = _pitch_bones[i]
		var angle: float = _pitch_degrees[i]
		if index < 0 or absf(angle) < 0.01:
			continue
		var pose: Transform3D = skeleton.get_bone_global_pose(index)
		skeleton.set_bone_global_pose(index, Transform3D(Basis(Vector3.RIGHT, deg_to_rad(angle)) * pose.basis, pose.origin))
	var to_skeleton: Basis = Basis.IDENTITY
	var have_basis: bool = false
	for slot: int in REACH_SLOTS:
		var weight: float = clampf(_reach_weight[slot], 0.0, 1.0)
		if weight <= 0.001:
			continue
		var palm: int = _reach_palm[slot]
		var upper: int = _reach_upper[slot]
		var lower: int = _reach_lower[slot]
		var end: int = _reach_end[slot]
		var anchor: int = _reach_anchor[slot]
		if palm < 0 or anchor < 0 or upper < 0 or lower < 0 or end < 0:
			continue
		if not have_basis:
			to_skeleton = skeleton.global_basis.inverse()
			have_basis = true
		var target: Vector3 = skeleton.get_bone_global_pose(anchor).origin + to_skeleton * _reach_offset[slot]
		var palm_pose: Transform3D = skeleton.get_bone_global_pose(palm)
		var goal: Vector3 = palm_pose.origin.lerp(target, weight)
		_solve_two_bone(skeleton, upper, lower, end, goal, to_skeleton * _reach_pole[slot])
		var wrist: Vector3 = skeleton.get_bone_global_pose(end).origin
		skeleton.set_bone_global_pose(palm, Transform3D(palm_pose.basis, wrist))


## Bends the elbow so the chain spans the distance to [param goal], turns the upper arm so the wrist lands on it, then
## twists the chain about the shoulder-goal line so the elbow points toward [param pole] (skeleton space).
static func _solve_two_bone(skeleton: Skeleton3D, upper: int, lower: int, end: int, goal: Vector3, pole: Vector3) -> void:
	var a: Transform3D = skeleton.get_bone_global_pose(upper)
	var b: Transform3D = skeleton.get_bone_global_pose(lower)
	var c: Transform3D = skeleton.get_bone_global_pose(end)
	var la: float = a.origin.distance_to(b.origin)
	var lb: float = b.origin.distance_to(c.origin)
	var to_goal: Vector3 = goal - a.origin
	if la <= 0.0 or lb <= 0.0 or to_goal.length() <= (la + lb) * 0.001:
		return
	var span: float = clampf(to_goal.length(), absf(la - lb) + (la + lb) * 0.001, (la + lb) * 0.999)
	# 1. The elbow: rotating the forearm about n = ba x bc by +angle opens the elbow.
	var ba: Vector3 = (a.origin - b.origin).normalized()
	var bc: Vector3 = (c.origin - b.origin).normalized()
	var current: float = ba.angle_to(bc)
	var wanted: float = acos(clampf((la * la + lb * lb - span * span) / (2.0 * la * lb), -1.0, 1.0))
	var n: Vector3 = ba.cross(bc)
	if n.length() < 0.0001:
		n = bc.cross(pole.normalized())
	if n.length() < 0.0001:
		n = bc.cross(Vector3.RIGHT if absf(bc.x) < 0.9 else Vector3.UP)
	skeleton.set_bone_global_pose(lower, Transform3D(Basis(n.normalized(), wanted - current) * b.basis, b.origin))
	# 2. The upper arm: turn the shoulder-wrist line onto the shoulder-goal line.
	c = skeleton.get_bone_global_pose(end)
	var reach_now: Vector3 = (c.origin - a.origin).normalized()
	var reach_goal: Vector3 = to_goal.normalized()
	var axis: Vector3 = reach_now.cross(reach_goal)
	if axis.length() > 0.00001:
		a = skeleton.get_bone_global_pose(upper)
		skeleton.set_bone_global_pose(upper, Transform3D(Basis(axis.normalized(), reach_now.angle_to(reach_goal)) * a.basis, a.origin))
	# 3. The pole: twist about the shoulder-goal line so the elbow points toward the pole.
	a = skeleton.get_bone_global_pose(upper)
	var elbow: Vector3 = skeleton.get_bone_global_pose(lower).origin - a.origin
	var elbow_side: Vector3 = elbow - reach_goal * elbow.dot(reach_goal)
	var pole_side: Vector3 = pole - reach_goal * pole.dot(reach_goal)
	if elbow_side.length() > la * 0.01 and pole_side.length() > 0.0001:
		var twist: float = elbow_side.signed_angle_to(pole_side, reach_goal)
		skeleton.set_bone_global_pose(upper, Transform3D(Basis(reach_goal, twist) * a.basis, a.origin))
