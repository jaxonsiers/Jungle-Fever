extends CharacterBody3D

signal interact_requested
signal vine_requested

const Cast = preload("res://den_cast.gd")
const RigMotion = preload("res://den_rig_motion.gd")
const Armor = preload("res://den_armor.gd")
const WALK_SPEED := 4.7
const ACCELERATION := 96.0
const BRAKE := 112.0
const LOOK_SENSITIVITY := 0.0028
const CAMERA_REACH := 3.55
const CAMERA_BOOM := Vector3(0.57, 0.0, CAMERA_REACH)
const WEAPON_GRIP := Vector3(-0.245, -0.105, 0.015)
const WEAPON_FOREGRIP := Vector3(0.0, -0.060, -0.075)
const WEAPON_MUZZLE := Vector3(0.48, 0.051, 0)

var slide_pose := 0.0
var slide_left := 0.0
var dash_wait := 0.0
var slide_dir := Vector2.ZERO
var camera: Camera3D
var input_enabled := true
var armor := Armor.new()
var _yaw := Node3D.new()
var _pitch := Node3D.new()
var _model: Node3D
var _motion: RigMotion
var _gun: Node3D
var _weapon_hand: BoneAttachment3D
var _support_reach := 0.0
var _shot_kick := 0.0
var _grip_pitch := INF
var _grip_kick := INF
var _accept_mouse_after := 0
var _camera_bounds := PhysicsShapeQueryParameters3D.new()
var _allowed_camera_distance := CAMERA_REACH
var _camera_distance := CAMERA_REACH
var _camera_hold := 0.0
var _body_before_step := Vector3.ZERO
var _has_body_step := false


func _ready() -> void:
	collision_layer = 2
	collision_mask = 17
	floor_snap_length = 0.27
	floor_constant_speed = true
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.34
	capsule.height = 1.68
	var collision := CollisionShape3D.new()
	collision.shape = capsule
	collision.position.y = 0.84
	add_child(collision)

	_model = Cast.place(self, Cast.GUARDIAN, Vector3.ZERO)
	_motion = RigMotion.new(_model)
	if _motion.skeleton != null:
		_weapon_hand = BoneAttachment3D.new()
		_weapon_hand.bone_name = &"HandR"
		_motion.skeleton.add_child(_weapon_hand)
		for joint: StringName in [&"ForearmL", &"HandL"]:
			_support_reach += _motion.skeleton.get_bone_rest(_motion.bones[joint]).origin.length()
	add_child(armor)
	armor.set_rig(_motion.skeleton)
	_yaw.position.y = 1.52
	_pitch.rotation.x = -0.17
	add_child(_yaw)
	_yaw.add_child(_pitch)
	var camera_shape := SphereShape3D.new()
	camera_shape.radius = 0.17
	_camera_bounds.shape = camera_shape
	_camera_bounds.collision_mask = 1
	camera = Camera3D.new()
	camera.fov = 68.0
	camera.near = 0.06
	camera.position = CAMERA_BOOM
	_pitch.add_child(camera)
	camera.make_current()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _physics_process(delta: float) -> void:
	var before := global_position
	_body_before_step = before
	var movement := Vector2.ZERO
	var can_move := input_enabled and not armor.is_open()
	if can_move:
		movement = Input.get_vector("move_left", "move_right", "move_front", "move_back")
	var heading := _yaw.basis * Vector3(movement.x, 0.0, movement.y)
	var target := Vector2(heading.x, heading.z) * WALK_SPEED * armor.movement_multiplier()
	dash_wait = maxf(0, dash_wait - delta)
	slide_left = maxf(0, slide_left - delta)
	if can_move and Input.is_key_pressed(KEY_SHIFT):
		target *= 1.55
	if can_move and is_on_floor():
		if Input.is_action_just_pressed("ui_accept"):
			velocity.y = 6.3
		elif Input.is_physical_key_pressed(KEY_C) and dash_wait == 0 and target.length() > 0:
			slide_dir = target.normalized()
			dash_wait = 1.1
			slide_left = 0.38
	if slide_left > 0:
		target = slide_dir * (7.0 + 13.0 * slide_left)
	slide_pose = move_toward(slide_pose, 1.0 if slide_left > 0 else 0.0, delta * 9)
	var acceleration := ACCELERATION if target.length_squared() > 0.01 else BRAKE
	var planar := Vector2(velocity.x, velocity.z).move_toward(target, acceleration * delta)
	if not can_move:
		planar = Vector2.ZERO
	velocity.x = planar.x
	velocity.z = planar.y
	if not is_on_floor() or velocity.y > 0:
		velocity.y -= 19.0 * delta
	else:
		velocity.y = -0.1
	move_and_slide()
	if not is_on_floor() and velocity.y <= 0.0:
		apply_floor_snap()
	_has_body_step = true
	# Sweep from the player so the shoulder offset cannot start inside a wall.
	_camera_bounds.transform = Transform3D(Basis.IDENTITY, _pitch.global_position)
	_camera_bounds.motion = _pitch.global_basis * CAMERA_BOOM
	var clearance := get_world_3d().direct_space_state.cast_motion(_camera_bounds)
	_allowed_camera_distance = CAMERA_REACH
	if clearance.size() >= 2 and clearance[0] < 1.0:
		_allowed_camera_distance = maxf(0.0, CAMERA_REACH * clearance[0] - 0.09)
	if _gun != null:
		_model.rotation.y = lerp_angle(_model.rotation.y, _yaw.rotation.y, minf(delta * 18.0, 1.0))
	elif heading.length_squared() > 0.01:
		var direction := atan2(-heading.x, -heading.z)
		_model.rotation.y = lerp_angle(_model.rotation.y, direction, minf(delta * 13.0, 1.0))
	_motion.human(global_position - before, delta, _gun == null, 0.0, slide_pose)
	_shot_kick = move_toward(_shot_kick, 0.0, delta * 6.7)
	if _gun != null and (_motion.human_body_changed or _grip_pitch != _pitch.rotation.x or _grip_kick != _shot_kick):
		_hold_weapon()


func _process(delta: float) -> void:
	if not _has_body_step:
		return
	var allowed := _allowed_camera_distance
	if allowed < CAMERA_REACH - 0.015 and allowed <= _camera_distance + 0.015:
		# Retract immediately at walls, but wait before extending past a corner.
		_camera_distance = minf(allowed, _camera_distance)
		_camera_hold = 0.075
	else:
		_camera_hold = maxf(0.0, _camera_hold - delta)
		if _camera_hold == 0.0:
			_camera_distance = lerpf(_camera_distance, allowed, 1.0 - exp(-12.0 * delta))
	var fraction := Engine.get_physics_interpolation_fraction()
	var offset := _body_before_step.lerp(global_position, fraction) - global_position
	# A checkpoint teleport should move the view with the player.
	if offset.length_squared() > 0.09:
		offset = Vector3.ZERO
	var boom := CAMERA_BOOM * (minf(allowed, _camera_distance) / CAMERA_REACH)
	_model.visible = boom.length() > 0.86
	camera.position = boom + _pitch.global_basis.inverse() * offset


func _unhandled_input(event: InputEvent) -> void:
	if armor.is_open():
		return
	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT \
			and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		_accept_mouse_after = Time.get_ticks_msec() + 100
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		return
	if not input_enabled:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED \
			and Time.get_ticks_msec() >= _accept_mouse_after:
		_yaw.rotation.y -= event.relative.x * LOOK_SENSITIVITY
		_pitch.rotation.x = clampf(
			_pitch.rotation.x - event.relative.y * LOOK_SENSITIVITY, -1.03, 1.02
		)
	if event.is_action_pressed("interact"):
		interact_requested.emit()
	if event.is_action_pressed("fire_vine"):
		vine_requested.emit()


func open_armor_menu() -> void:
	armor.open_picker()


func damage_after_armor(raw_damage: int) -> int:
	return armor.protected_damage(raw_damage)


func face_point(point: Vector3) -> void:
	var offset := point - global_position
	_yaw.rotation.y = atan2(-offset.x, -offset.z)
	_pitch.rotation.x = -0.08


func equip_prop(prop: Node3D) -> void:
	_gun = prop
	prop.reparent(_weapon_hand, false)
	_model.rotation.y = _yaw.rotation.y
	_hold_weapon()
	prop.show()


func vine_origin() -> Vector3:
	if _gun != null:
		return _gun.to_global(WEAPON_MUZZLE)
	return _pitch.to_global(Vector3(0.52, -0.37, -0.73))


func recoil_vine() -> void:
	_shot_kick = 1.0


func _hold_weapon() -> void:
	_grip_pitch = _pitch.rotation.x
	_grip_kick = _shot_kick
	var chest := _motion.pose(&"Chest").origin
	var pitch := clampf(_grip_pitch + 0.11 * _shot_kick, -0.93, 0.96)
	var aim := Basis(Vector3.RIGHT, pitch)
	var orientation := aim * Basis(Vector3.UP, PI * 0.5)
	var grip := chest + aim * Vector3(0.104, 0.064, -0.160 + 0.055 * _shot_kick)
	var gun_frame := Transform3D(orientation, grip - orientation * WEAPON_GRIP)
	var support := gun_frame * WEAPON_FOREGRIP
	var reach := support - _motion.pose(&"UpperArmL").origin
	var shift := reach.normalized() * maxf(0.0, reach.length() - (_support_reach - 0.014))
	# Bring the whole weapon closer when aiming down so both hands stay in contact.
	gun_frame.origin -= shift
	grip -= shift
	support -= shift
	_motion.grip(
		support, chest + Vector3(-0.46, -0.31, -0.15), aim * Basis(Vector3.UP, -0.34),
		grip, chest + Vector3(0.58, -0.33, 0.10), aim
	)
	_gun.transform = _motion.pose(&"HandR").affine_inverse() * gun_frame
