extends RefCounted

const HUMAN_LEGS := [[&"ThighL", &"ShinL", &"FootL"], [&"ThighR", &"ShinR", &"FootR"]]
const HUMAN_ARMS := [[&"UpperArmL", &"ForearmL", &"HandL"], [&"UpperArmR", &"ForearmR", &"HandR"]]
const CAT_LEGS := [
	[&"FrontUpperL", &"FrontLowerL", &"FrontPawL"],
	[&"FrontUpperR", &"FrontLowerR", &"FrontPawR"],
	[&"RearUpperL", &"RearLowerL", &"RearPawL"],
	[&"RearUpperR", &"RearLowerR", &"RearPawR"],
]
const CAT_WALK_OFFSETS: Array[float] = [0.75, 0.25, 0.0, 0.5]
const CAT_TROT_OFFSETS: Array[float] = [0.5, 0.0, 0.0, 0.5]

var skeleton: Skeleton3D
var bones: Dictionary = {}
var human_body_changed := true
var _rest: Dictionary = {}
var _local_rest: Dictionary = {}
var _lengths := PackedFloat32Array()
var _segment_axes := PackedVector3Array()
var _parents := PackedInt32Array()
var _basis := Basis.IDENTITY
var _inverse_basis := Basis.IDENTITY
var _idle_human_pose := false
var _idle_free_arms := false
var _targets: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var _foot_bases: Array[Basis] = [Basis.IDENTITY, Basis.IDENTITY]
var _limb_roots: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var _limb_parent_bases: Array[Basis] = [Basis.IDENTITY, Basis.IDENTITY, Basis.IDENTITY, Basis.IDENTITY]
var _phase := 0.0
var _blend := 0.0
var _direction := Vector3.FORWARD
var _breath := 0.0
var _world_step := Vector3.ZERO
var _step_distance := 0.0
var _pace_speed := 0.0
var _phase_step := 0.0
var _contacts: Dictionary = {}
var _contact_phases: Dictionary = {}


func _init(model: Node3D) -> void:
	var found := model.find_children("*", "Skeleton3D", true, false)
	if found.is_empty():
		return
	skeleton = found[0] as Skeleton3D
	for i: int in range(skeleton.get_bone_count()):
		var name := skeleton.get_bone_name(i)
		var rest := skeleton.get_bone_rest(i)
		bones[name] = i
		_rest[name] = skeleton.get_bone_global_rest(i)
		_local_rest[name] = rest
		_lengths.append(rest.origin.length())
		_segment_axes.append(rest.origin.normalized())
		_parents.append(skeleton.get_bone_parent(i))


func reset() -> void:
	_phase = 0.0
	_blend = 0.0
	_pace_speed = 0.0
	_idle_human_pose = false
	human_body_changed = true
	_direction = Vector3.FORWARD
	_contacts.clear()
	_contact_phases.clear()
	if skeleton != null:
		skeleton.reset_bone_poses()


func turn(name: StringName, euler: Vector3) -> void:
	skeleton.set_bone_pose_rotation(bones[name], Quaternion.from_euler(euler))


func shift(name: StringName, offset: Vector3) -> void:
	var rest: Transform3D = _local_rest[name]
	skeleton.set_bone_pose_position(bones[name], rest.origin + offset)


func pose(name: StringName) -> Transform3D:
	return skeleton.get_bone_global_pose(bones[name])


static func human_cycle(speed: float) -> float:
	return lerpf(1.23, 1.94, smoothstep(1.9, 4.7, speed))


static func feline_cycle(speed: float, size: float) -> float:
	return lerpf(1.04, 1.53, smoothstep(1.55, 3.25, speed / size)) * size


func _sample(movement: Vector3, delta: float) -> float:
	_breath = fposmod(_breath + delta * 2.7, TAU)
	_world_step = Vector3(movement.x, 0.0, movement.z)
	if _world_step.length_squared() > 0.65 * 0.65:
		_world_step = Vector3.ZERO
		_contacts.clear()
		_contact_phases.clear()
	_basis = skeleton.global_basis
	_inverse_basis = _basis.inverse()
	var local := _inverse_basis * _world_step
	local.y = 0.0
	_step_distance = local.length()
	var measured := _step_distance / maxf(delta, 0.001)
	# Physics movement can arrive only on every other render frame.
	_pace_speed = lerpf(_pace_speed, measured, 1.0 - exp(-12.0 * delta))
	_blend = move_toward(_blend, minf(_pace_speed / 0.82, 1.0), delta * 7.3)
	if measured > 0.06:
		_direction = local.normalized()
	elif _pace_speed < 0.08:
		_contacts.clear()
		_contact_phases.clear()
	return _pace_speed


func _advance_cycle(distance: float) -> void:
	_phase_step = _step_distance / distance
	_phase = fposmod(_phase + _phase_step, 1.0)


func human(movement: Vector3, delta: float, free_arms: bool, swing := 0.0, slide := 0.0) -> void:
	if skeleton == null:
		return
	var speed := _sample(movement, delta)
	var idle := _step_distance == 0.0 and _blend < 0.0001 and swing == 0.0 and slide == 0.0
	human_body_changed = not (idle and _idle_human_pose and free_arms == _idle_free_arms)
	_idle_human_pose = idle
	_idle_free_arms = free_arms
	if not human_body_changed:
		# The settled body stays in place while the head keeps its idle motion.
		turn(&"Head", Vector3(0.014 * sin(_breath), 0.0, 0.0))
		return
	var pace := smoothstep(1.9, 4.7, speed)
	var cycle := human_cycle(speed)
	var stance := lerpf(0.64, 0.45, pace)
	_advance_cycle(cycle)

	var angle := _phase * TAU
	var sway := sin(angle)
	var stride := cos(angle) * _blend
	var weight := sway * _blend
	var rise := sway * sway
	var hip := Vector3(0.027 * weight, (-0.046 - 0.075 * pace + 0.044 * rise) * _blend, 0.0)
	shift(&"Hips", hip)
	turn(&"Hips", Vector3(0.0, stride * 0.13, weight * 0.044))
	turn(&"Chest", Vector3((-0.024 - 0.105 * pace) * _blend - 0.13 * swing, -stride * 0.12, -weight * 0.046))
	turn(&"Head", Vector3(0.035 * pace * _blend + 0.014 * sin(_breath), stride * 0.017, weight * 0.014))

	var lower_hips := 0.0
	var lift := lerpf(0.10, 0.17, pace)
	for i: int in range(HUMAN_LEGS.size()):
		var leg: Array = HUMAN_LEGS[i]
		var phase := fposmod(_phase + i * 0.5, 1.0)
		var step := _foot(leg[2], phase, cycle, stance, lift)
		var roll := _boot_roll(phase, stance) * _blend * -_direction.z
		var sole := Basis(Vector3.RIGHT, roll)
		# Roll about the boot's contact edge so tilting the foot does not bury it.
		var pivot := Vector3(0, -0.143, 0.078 if roll > 0.0 else -0.139)
		step += pivot - sole * pivot
		_targets[i] = step
		_foot_bases[i] = sole
		lower_hips = maxf(lower_hips, _height_deficit(leg, step))
	if slide > 0:
		for i in range(2):
			var boot := Vector3(-0.16, 0.15, -0.64) if i == 0 else Vector3(0.18, 0.15, 0.23)
			_targets[i] = _targets[i].lerp(boot, slide)
		lower_hips = lerpf(lower_hips, 0.44, slide)
	shift(&"Hips", hip - Vector3.UP * lower_hips)
	_sample_limbs(HUMAN_LEGS)
	for i: int in range(HUMAN_LEGS.size()):
		var leg: Array = HUMAN_LEGS[i]
		var sign_x := -1.0 if i == 0 else 1.0
		var origin := _limb_roots[i]
		var pole := origin + Vector3(sign_x * 0.065, -0.37, -0.82)
		_solve(
			bones[leg[0]], bones[leg[1]], bones[leg[2]], origin,
			_limb_parent_bases[i], _targets[i], pole, _foot_bases[i]
		)
		if free_arms:
			var arm: Array = HUMAN_ARMS[i]
			var phase := fposmod(_phase + i * 0.5, 1.0)
			var pendulum := -cos((phase - 0.05) * TAU) * _blend
			var striking := swing if i == 1 else swing * 0.32
			var shoulder := lerpf(pendulum * (0.32 + 0.17 * pace), 0.82, striking)
			var elbow := (0.12 + 0.33 * pace + 0.11 * maxf(0.0, pendulum)) * _blend
			turn(arm[0], Vector3(shoulder, 0.03 * sign_x * pendulum, sign_x * (0.023 + 0.23 * striking)))
			turn(arm[1], Vector3(0.075 + elbow + 0.69 * striking, 0, 0))
			turn(arm[2], Vector3(-0.06 * pendulum, 0.0, 0.03 * sign_x * _blend))


func feline(movement: Vector3, delta: float, feeding: float, size: float) -> void:
	if skeleton == null:
		return
	var speed := _sample(movement, delta)
	var trot := smoothstep(1.55, 3.25, speed / size)
	var cycle := feline_cycle(speed, size)
	var stance := lerpf(0.69, 0.53, trot)
	_advance_cycle(cycle)

	var rear_weight := sin(_phase * TAU) * _blend
	var front_weight := sin((_phase + lerpf(0.23, 0.5, trot)) * TAU) * _blend
	var rise := cos(_phase * TAU * 2.0) * lerpf(0.011, 0.037, trot) * _blend
	var hip := Vector3(0.018 * rear_weight, (-0.037 * _blend + rise - 0.088 * feeding), 0.0) * size
	shift(&"Hips", hip)
	turn(&"Hips", Vector3(-0.024 * rear_weight, 0.068 * rear_weight, 0.067 * rear_weight))
	turn(&"Chest", Vector3(-0.14 * feeding + 0.021 * front_weight, 0.063 * front_weight, -0.081 * front_weight))
	turn(&"Neck", Vector3(-0.73 * feeding - rise * 0.85, 0.025 * sin(_breath) - 0.024 * front_weight, 0))
	turn(&"Head", Vector3(-0.48 * feeding + 0.028 * sin(_breath * 1.74), -0.015 * front_weight, -0.022 * front_weight))
	turn(&"Tail", Vector3(0.056 * sin(_breath + _phase * TAU), 0.25 * sin(_breath - 0.48) + 0.12 * rear_weight, 0))
	turn(&"TailTip", Vector3(0.10 * sin(_breath - 0.8), 0.31 * sin(_breath - 1.1) + 0.17 * rear_weight, 0))

	var lower_hips := 0.0
	var lift := size * lerpf(0.080, 0.14, trot)
	var contact_range := size * 0.15
	for i: int in range(CAT_LEGS.size()):
		var leg: Array = CAT_LEGS[i]
		# Cats walk in four beats, then pair opposite fore and hind paws at a trot.
		var phase := fposmod(_phase + lerpf(CAT_WALK_OFFSETS[i], CAT_TROT_OFFSETS[i], trot), 1.0)
		var step := _foot(leg[2], phase, cycle, stance, lift, contact_range)
		_targets[i] = step
		lower_hips = maxf(lower_hips, _height_deficit(leg, step))

	shift(&"Hips", hip - Vector3.UP * lower_hips)
	_sample_limbs(CAT_LEGS)
	for i: int in range(CAT_LEGS.size()):
		var leg: Array = CAT_LEGS[i]
		var front := i < 2
		var side := -1.0 if i % 2 == 0 else 1.0
		var origin := _limb_roots[i]
		var pole := origin + Vector3(side * 0.07, -0.30, 0.53 if front else -0.53) * size
		_solve(
			bones[leg[0]], bones[leg[1]], bones[leg[2]], origin,
			_limb_parent_bases[i], _targets[i], pole, Basis.IDENTITY
		)


func _sample_limbs(limbs: Array) -> void:
	# Read the independent roots together so solving one does not dirty the next read.
	for i: int in range(limbs.size()):
		var upper: int = bones[limbs[i][0]]
		_limb_roots[i] = skeleton.get_bone_global_pose(upper).origin
		_limb_parent_bases[i] = _parent_basis(upper)


func _boot_roll(phase: float, stance: float) -> float:
	if phase <= stance:
		var ground := phase / stance
		return 0.16 * (1.0 - smoothstep(0.0, 0.26, ground)) - 0.28 * smoothstep(0.64, 1.0, ground)
	var air := (phase - stance) / (1.0 - stance)
	return lerpf(-0.28, 0.16, smoothstep(0.0, 0.77, air))


func _foot(
	name: StringName, phase: float, cycle: float, stance: float, lift: float, contact_range := 0.075
) -> Vector3:
	var rest: Transform3D = _rest[name]
	var travel := (stance * 0.5 - phase) * cycle
	var height := 0.0
	if phase > stance:
		var air := (phase - stance) / (1.0 - stance)
		# Match the backwards stance speed at both ends of the swing.
		travel += cycle * smoothstep(0.0, 1.0, air)
		height = pow(sin(air * PI), 1.6) * lift
	var target := rest.origin + (_direction * travel + Vector3.UP * height) * _blend
	if _pace_speed < 0.08:
		return target

	# Keep the supporting paw in world space as the model turns beneath it.
	var world := _basis * target
	if phase <= stance and _contacts.has(name):
		var previous: float = _contact_phases[name]
		var following: Vector3 = _contacts[name]
		if absf(phase - previous - _phase_step) < 0.002:
			var correction := following - _world_step - world
			correction.y = 0.0
			world += correction.limit_length(contact_range * _blend)
	target = _inverse_basis * world
	_contacts[name] = world
	_contact_phases[name] = phase
	return target


func _height_deficit(leg: Array, target: Vector3) -> float:
	var root := pose(leg[0]).origin
	var length := _lengths[bones[leg[1]]] + _lengths[bones[leg[2]]] - 0.005
	var travel := target - root
	var horizontal_squared := travel.x * travel.x + travel.z * travel.z
	var allowed_height := sqrt(maxf(0.0, length * length - horizontal_squared))
	return maxf(0.0, root.y - target.y - allowed_height)


func solve(upper: StringName, lower: StringName, end: StringName, target: Vector3, pole: Vector3, end_basis := Basis.IDENTITY) -> void:
	var a: int = bones[upper]
	var root := skeleton.get_bone_global_pose(a).origin
	_solve(a, bones[lower], bones[end], root, _parent_basis(a), target, pole, end_basis)


func grip(
	left: Vector3, left_pole: Vector3, left_basis: Basis,
	right: Vector3, right_pole: Vector3, right_basis: Basis
) -> void:
	_sample_limbs(HUMAN_ARMS)
	_solve(
		bones[&"UpperArmL"], bones[&"ForearmL"], bones[&"HandL"],
		_limb_roots[0], _limb_parent_bases[0], left, left_pole, left_basis
	)
	_solve(
		bones[&"UpperArmR"], bones[&"ForearmR"], bones[&"HandR"],
		_limb_roots[1], _limb_parent_bases[1], right, right_pole, right_basis
	)


func _parent_basis(bone: int) -> Basis:
	var parent := _parents[bone]
	return Basis.IDENTITY if parent < 0 else skeleton.get_bone_global_pose(parent).basis.orthonormalized()


# The bend plane keeps elbows and knees pointed consistently as the target moves.
func _solve(
	a: int, b: int, c: int, root: Vector3, parent: Basis, target: Vector3, pole: Vector3, end_basis: Basis
) -> void:
	var axis := (target - root).normalized()
	if axis.is_zero_approx():
		return
	var length_a := _lengths[b]
	var length_b := _lengths[c]
	var reach := clampf(root.distance_to(target), absf(length_a - length_b) + 0.002, length_a + length_b - 0.002)
	var bend := (pole - root).slide(axis).normalized()
	if bend.is_zero_approx():
		bend = Vector3.FORWARD.slide(axis).normalized()
	if bend.is_zero_approx():
		bend = Vector3.RIGHT
	var along := (reach * reach + length_a * length_a - length_b * length_b) / (2.0 * reach)
	var height := sqrt(maxf(0.0, length_a * length_a - along * along))
	var hinge := root + axis * along + bend * height
	var tip := root + axis * reach
	var upper_basis := Basis(Quaternion(_segment_axes[b], (hinge - root).normalized()))
	var lower_basis := Basis(Quaternion(_segment_axes[c], (tip - hinge).normalized()))
	skeleton.set_bone_pose_rotation(a, (parent.inverse() * upper_basis).get_rotation_quaternion())
	skeleton.set_bone_pose_rotation(b, (upper_basis.inverse() * lower_basis).get_rotation_quaternion())
	skeleton.set_bone_pose_rotation(c, (lower_basis.inverse() * end_basis).get_rotation_quaternion())
