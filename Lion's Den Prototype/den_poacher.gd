extends CharacterBody3D

const Art = preload("res://den_art.gd")
const Cast = preload("res://den_cast.gd")
const RigMotion = preload("res://den_rig_motion.gd")
const Profiles = preload("res://den_poacher_profiles.gd")
const HURT_LAYER := 8
const RUSH_SPEED := 7.6
const RUSH_TIME := 0.63
const BURST_INTERVAL := 0.18
const SNARE_RADIUS := 1.20
const AVOIDANCE_RADIUS := 0.82
const WARDEN_SWEEP_ANGLE := 0.96
const QUAKE_INNER_RADIUS := 3.10
const QUAKE_OUTER_RADIUS := 4.65
const QUAKE_ECHO_DELAY := 0.76
const OVERSEER_VOLLEY_COUNT := 3
const OVERSEER_VOLLEY_INTERVAL := 0.58
const OVERSEER_VOLLEY_RADIUS := 1.12
const OVERSEER_REPAIR_TIME := 1.22
const OVERSEER_REPAIR_REACH := 6.0
const REPAIR_COLOR := Color("#86e8c9")

enum Attack { APPROACH, WINDUP, RUSH, BURST, QUAKE_ECHO, REPAIR }


var hp := 0
var max_hp := 0
var finishing := false
var targets_shelter := false
var profile_id := Profiles.STANDARD
var shield_hp := 0
var attack_damage: int:
	get:
		var rally_boost := 1.20 if _rally > 0.0 else 1.0
		return roundi(float(_profile["damage"]) * _damage_scale * _strike_scale * rally_boost)

var _profile := Profiles.get_profile(Profiles.STANDARD)
var _gear: Array[Node3D] = []
var _gear_profile := Profiles.STANDARD
var _awaiting_arrival := false
var _base_build := Vector3.ONE
var _damage_scale := 1.0
var _phase := Attack.APPROACH
var _locked_target := Vector3.ZERO
var _rush_direction := Vector3.ZERO
var _burst_remaining := 0
var _strike_scale := 1.0
var _volleys_since_repair := 0
var _repair_target: CharacterBody3D
var _rally := 0.0
var _support_wait := 0.0
var _slow_times: Dictionary[float, float] = {}
var _slow_factor := 1.0
var _cue: Node3D
var _motion_settle := 0.0
var _capsule: CapsuleShape3D
var _body_shape: CollisionShape3D
var _target_shape: CollisionShape3D
var _hitbox: Area3D
var _label: Label3D
var _model: Node3D
var _rig: Skeleton3D
var _bones: Dictionary = {}
var _hip_rest := Vector3.ZERO
var _impact_model_position := Vector3.ZERO
var _impact_model_rotation := Vector3.ZERO
var _delay := 0.0
var _windup := 0.0
var _cooldown := 0.0
var _motion: RigMotion
var _last_position := Vector3.ZERO
var _carried_lion: Node3D


func _ready() -> void:
	process_physics_priority = 10
	collision_layer = 0
	collision_mask = 1
	_model = Cast.place(self, Cast.POACHER, Vector3.ZERO)
	_motion = RigMotion.new(_model)
	_rig = _motion.skeleton
	if _rig != null:
		_bones = _motion.bones
		_hip_rest = _rig.get_bone_pose_position(_bones[&"Hips"])
	_last_position = global_position
	_capsule = CapsuleShape3D.new()
	_capsule.radius = 0.37
	_capsule.height = 1.76
	_body_shape = CollisionShape3D.new()
	_body_shape.shape = _capsule
	_body_shape.position.y = 0.89
	add_child(_body_shape)
	_hitbox = Area3D.new()
	_hitbox.collision_layer = 0
	_hitbox.collision_mask = 0
	_hitbox.monitoring = false
	add_child(_hitbox)
	_target_shape = CollisionShape3D.new()
	_target_shape.shape = _capsule
	_target_shape.position.y = _body_shape.position.y
	_hitbox.add_child(_target_shape)
	_label = Art.marker(self, Vector3(0, 2.03, 0), "", Color("#ffe1a2"))
	_label.hide()


func set_build(build: Vector3) -> void:
	_base_build = build
	_update_build()


func _update_build() -> void:
	var role_build: Vector3 = _profile["build"]
	_model.scale = _base_build * role_build
	_capsule.radius = 0.37 * role_build.x
	_capsule.height = 1.76 * role_build.y
	_body_shape.position.y = 0.01 + _capsule.height * 0.5
	_target_shape.position.y = _body_shape.position.y
	var nameplate_height := 2.12
	if is_boss():
		nameplate_height = 2.36
	elif profile_id == Profiles.STANDARD:
		nameplate_height = 2.03
	var standard := profile_id == Profiles.STANDARD
	_label.position.y = nameplate_height * _model.scale.y
	_label.pixel_size = 0.0063 if standard else 0.003
	_label.outline_size = 11 if standard else 8
	_label.line_spacing = 0.0 if standard else -7.0


func enlist(
	at: Vector3, health: int, shelter_role: bool, delay: float,
	role: StringName = Profiles.STANDARD, round_number := 1, stagger_arrival := false
) -> void:
	if not Profiles.ROLES.has(role):
		role = Profiles.STANDARD
	if profile_id != role:
		profile_id = role
		_profile = Profiles.get_profile(role)
		_update_build()
	_damage_scale = minf(1.65, 1.0 + maxf(0, round_number - 1) * 0.06)
	shield_hp = roundi(float(_profile.get("shield", 0)) * _damage_scale)
	position = at
	rotation = Vector3.ZERO
	velocity = Vector3.ZERO
	_model.position = Vector3.ZERO
	_model.rotation = Vector3.ZERO
	_motion.reset()
	_motion_settle = 0.0
	_last_position = global_position
	max_hp = maxi(1, roundi(health * float(_profile["health"])))
	hp = max_hp
	finishing = false
	targets_shelter = shelter_role
	_delay = delay
	_rally = 0.0
	_support_wait = 2.0
	_volleys_since_repair = 0
	_strike_scale = 1.0
	_slow_times.clear()
	_slow_factor = 1.0
	_end_attack(0.35)
	_awaiting_arrival = stagger_arrival and delay > 0.0
	if _awaiting_arrival:
		_hide_for_backup()
	else:
		_arrive_for_combat()


func park_for_backup() -> void:
	hp = 0
	finishing = false
	_awaiting_arrival = false
	_end_attack(0.0)
	_hide_for_backup()


func _hide_for_backup() -> void:
	_hitbox.set_deferred("collision_layer", 0)
	set_physics_process(false)
	hide()


func _arrive_for_combat() -> void:
	if _gear_profile != profile_id:
		for mount in _gear:
			mount.hide()
			mount.queue_free()
		_gear = Profiles.outfit(profile_id, _model, _rig)
		_gear_profile = profile_id
		_update_label()
	_awaiting_arrival = false
	_hitbox.set_deferred("collision_layer", HURT_LAYER)
	set_physics_process(true)
	show()


func is_boss() -> bool:
	return _profile.get("boss", false)


func display_name() -> String:
	return _profile["label"]


func attack_cue() -> String:
	if hp == 0 or _phase == Attack.APPROACH:
		return ""
	match profile_id:
		&"boss_warden":
			return "Bramble sweep"
		&"boss_breaker":
			return "Aftershock" if _phase == Attack.QUAKE_ECHO else "Faultline stomp"
		&"boss_overseer":
			if _phase == Attack.REPAIR:
				return "Repair · interrupt with a vine"
			var next := 1 if _phase == Attack.WINDUP else OVERSEER_VOLLEY_COUNT - _burst_remaining + 1
			return "Volley %d/%d" % [next, OVERSEER_VOLLEY_COUNT]
	return ""


func shelter_attack_damage(closed: bool) -> int:
	var base := 10 if closed else 16
	var boost := 1.20 if _rally > 0.0 else 1.0
	return roundi(base * float(_profile["shelter"]) * _damage_scale * boost)


func swing_at(destination: Vector3, can_attack: bool, delta: float, allies: Array = []) -> bool:
	_strike_scale = 1.0
	if hp <= 0:
		return false
	_delay = maxf(0.0, _delay - delta)
	_cooldown = maxf(0.0, _cooldown - delta)
	_advance_vine_slow(delta)
	var rallied := _rally > 0.0
	_rally = maxf(0.0, _rally - delta)
	if rallied and _rally == 0.0:
		_update_label()

	var offset := _ground_offset(position, destination)
	velocity = Vector3.ZERO
	if _delay > 0.0:
		_face(offset, delta)
		return false
	if _awaiting_arrival:
		_arrive_for_combat()
	if not can_attack:
		if _phase != Attack.APPROACH:
			_end_attack(0.25)
		_face(offset, delta)
		if offset.length_squared() > 0.42 * 0.42:
			_step_toward(offset, allies)
		return false

	_update_support(allies, delta)
	var behavior := int(_profile["behavior"])
	if targets_shelter:
		behavior = Profiles.Behavior.MELEE
	match _phase:
		Attack.RUSH:
			return _advance_rush(destination, delta)
		Attack.BURST:
			if behavior == Profiles.Behavior.OVERSEER:
				return _advance_overseer_volley(destination, delta)
			return _advance_burst(destination, delta)
		Attack.QUAKE_ECHO:
			return _advance_quake_echo(destination, delta)
		Attack.REPAIR:
			_advance_repair(delta)
			return false

	var reach := float(_profile["reach"]) if not targets_shelter else 1.22
	var in_reach := offset.length_squared() <= reach * reach

	if _phase == Attack.WINDUP:
		var committed := behavior in [
			Profiles.Behavior.RUSH, Profiles.Behavior.BURST, Profiles.Behavior.ZONE,
			Profiles.Behavior.WARDEN, Profiles.Behavior.QUAKE, Profiles.Behavior.OVERSEER,
		]
		_face(_ground_offset(position, _locked_target) if committed else offset, delta)
		_windup = maxf(0.0, _windup - delta)
		_model.rotation.x = -_attack_motion() * 0.26
		if _windup > 0.0:
			return false
		match behavior:
			Profiles.Behavior.RUSH:
				_phase = Attack.RUSH
				_windup = RUSH_TIME
				return _advance_rush(destination, delta)
			Profiles.Behavior.BURST:
				_phase = Attack.BURST
				_windup = 0.0
				_burst_remaining = 3
				return _advance_burst(destination, delta)
			Profiles.Behavior.WARDEN:
				return _complete_warden_sweep(destination)
			Profiles.Behavior.QUAKE:
				return _start_quake_echo(destination)
			Profiles.Behavior.OVERSEER:
				_phase = Attack.BURST
				_burst_remaining = OVERSEER_VOLLEY_COUNT
				return _advance_overseer_volley(destination, delta)
			Profiles.Behavior.ZONE:
				var caught := _ground_offset(destination, _locked_target).length_squared() <= SNARE_RADIUS * SNARE_RADIUS
				var target := _locked_target
				_end_attack(float(_profile["cooldown"]))
				_pulse_ring(target, SNARE_RADIUS, _profile["color"])
				return caught and _has_clear_path(target)
			_:
				_end_attack(float(_profile["cooldown"]))
				return in_reach and (targets_shelter or _has_clear_path(destination))

	_face(offset, delta)
	if not in_reach or (not targets_shelter and not _has_clear_path(destination)):
		_step_toward(offset, allies)
	elif _cooldown == 0.0:
		_start_attack(behavior, destination, offset, allies)
	return false


func _start_attack(behavior: int, destination: Vector3, offset: Vector3, allies: Array) -> void:
	if behavior == Profiles.Behavior.OVERSEER:
		if _volleys_since_repair >= 2:
			var ally := _most_wounded_ally(allies, OVERSEER_REPAIR_REACH)
			if ally != null:
				_start_repair(ally)
				return
		_volleys_since_repair = mini(_volleys_since_repair + 1, 2)
	_phase = Attack.WINDUP
	_windup = _profile["windup"]
	_locked_target = position if behavior == Profiles.Behavior.QUAKE else destination
	_warn_for(behavior, offset)
	_update_label()


func _complete_warden_sweep(destination: Vector3) -> bool:
	var direction := _ground_offset(position, _locked_target)
	if direction.length_squared() < 0.01:
		direction = -basis.z
	var offset := _ground_offset(position, destination)
	var reach := float(_profile["reach"])
	var in_arc := offset.length_squared() <= reach * reach
	if offset.length_squared() > 0.01:
		in_arc = in_arc and direction.normalized().dot(offset.normalized()) >= cos(WARDEN_SWEEP_ANGLE)
	_end_attack(float(_profile["cooldown"]))
	_pulse_ring(position, 0.83, _profile["color"])
	return in_arc and _has_clear_path(destination)


func _start_quake_echo(destination: Vector3) -> bool:
	var distance := _ground_offset(_locked_target, destination).length_squared()
	var hit := distance <= QUAKE_INNER_RADIUS * QUAKE_INNER_RADIUS and _has_clear_path(destination)
	_pulse_ring(_locked_target, QUAKE_INNER_RADIUS, _profile["color"])
	_phase = Attack.QUAKE_ECHO
	_windup = QUAKE_ECHO_DELAY
	_warn_quake(true)
	_update_label()
	return hit


func _advance_quake_echo(destination: Vector3, delta: float) -> bool:
	_windup = maxf(0.0, _windup - delta)
	if _windup > 0.0:
		return false
	var range_squared := _ground_offset(_locked_target, destination).length_squared()
	var in_ring := range_squared > QUAKE_INNER_RADIUS * QUAKE_INNER_RADIUS
	in_ring = in_ring and range_squared <= QUAKE_OUTER_RADIUS * QUAKE_OUTER_RADIUS
	var hit := in_ring and _has_clear_path(destination)
	_end_attack(float(_profile["cooldown"]))
	_pulse_ring(_locked_target, QUAKE_OUTER_RADIUS, _profile["color"])
	if hit:
		_strike_scale = 0.72
	return hit


func _advance_overseer_volley(destination: Vector3, delta: float) -> bool:
	_windup = maxf(0.0, _windup - delta)
	_face(_ground_offset(position, _locked_target), delta)
	if _windup > 0.0:
		return false
	var clear := _has_clear_path(_locked_target)
	var offset := _ground_offset(destination, _locked_target)
	var hit := clear and offset.length_squared() <= OVERSEER_VOLLEY_RADIUS * OVERSEER_VOLLEY_RADIUS
	if hit and not _locked_target.is_equal_approx(destination):
		hit = _has_clear_path(destination)
	if clear:
		_show_pulse(_locked_target, _profile["color"])
		_pulse_ring(_locked_target, OVERSEER_VOLLEY_RADIUS, _profile["color"])
	_burst_remaining -= 1
	if _burst_remaining == 0:
		_end_attack(float(_profile["cooldown"]))
	else:
		var reach := float(_profile["reach"])
		_locked_target = position + _ground_offset(position, destination).limit_length(reach)
		_windup = OVERSEER_VOLLEY_INTERVAL
		_mark_target(_locked_target, OVERSEER_VOLLEY_RADIUS)
		_update_label()
	return hit


func _start_repair(ally: CharacterBody3D) -> void:
	_repair_target = ally
	_volleys_since_repair = 0
	_phase = Attack.REPAIR
	_windup = OVERSEER_REPAIR_TIME
	_cue = _effect_root(global_position + Vector3.UP * 0.045)
	_ground_ring(_cue, Vector3.ZERO, 1.03, REPAIR_COLOR)
	_ground_ring(_cue, Vector3.ZERO, 0.48, REPAIR_COLOR)
	_show_pulse(get_parent_node_3d().to_local(ally.global_position), REPAIR_COLOR)
	_update_label()


func _advance_repair(delta: float) -> void:
	if not _nearby_ally(_repair_target, OVERSEER_REPAIR_REACH):
		_end_attack(float(_profile["cooldown"]))
		return
	_windup = maxf(0.0, _windup - delta)
	if _windup > 0.0:
		return
	var ally := _repair_target
	ally.receive_mend(clampi(roundi(ally.max_hp * 0.20), 9, 22))
	var at := get_parent_node_3d().to_local(ally.global_position)
	_show_pulse(at, REPAIR_COLOR)
	_pulse_ring(at, 0.81, REPAIR_COLOR)
	_end_attack(float(_profile["cooldown"]))


func _advance_rush(destination: Vector3, delta: float) -> bool:
	_windup = maxf(0.0, _windup - delta)
	_model.rotation.x = -0.22
	var before := position
	velocity = _rush_direction * RUSH_SPEED * _slow_factor
	var blocked := move_and_slide()
	var lane := _ground_offset(before, position)
	var offset := _ground_offset(before, destination)
	var along := clampf(offset.dot(lane) / maxf(lane.length_squared(), 0.0001), 0.0, 1.0)
	var hit := (offset - lane * along).length_squared() <= 0.92 * 0.92
	if hit:
		hit = _has_clear_path(destination)
	if hit or blocked or _windup == 0.0:
		_end_attack(float(_profile["cooldown"]))
	return hit


func _advance_burst(destination: Vector3, delta: float) -> bool:
	_windup = maxf(0.0, _windup - delta)
	if _windup > 0.0:
		return false
	var clear := _has_clear_path(_locked_target)
	var hit := clear and _ground_offset(destination, _locked_target).length_squared() <= 0.83 * 0.83
	if clear:
		_show_pulse(_locked_target, _profile["color"])
	_burst_remaining -= 1
	if _burst_remaining <= 0:
		_end_attack(float(_profile["cooldown"]))
	else:
		_windup = BURST_INTERVAL
	return hit


func _end_attack(cooldown: float) -> void:
	_phase = Attack.APPROACH
	_windup = 0.0
	_cooldown = cooldown
	_repair_target = null
	_model.rotation.x = 0.0
	velocity = Vector3.ZERO
	_clear_warning()
	_update_label()


func _update_support(allies: Array, delta: float) -> void:
	var behavior: int = _profile["behavior"]
	var rally := behavior == Profiles.Behavior.RALLY or behavior == Profiles.Behavior.WARDEN
	if not rally and behavior != Profiles.Behavior.MEND:
		return
	_support_wait = maxf(0.0, _support_wait - delta)
	if _support_wait > 0.0:
		return
	_support_wait = 0.35
	var supported := false
	if rally:
		var warden := behavior == Profiles.Behavior.WARDEN
		var radius := 6.2 if warden else 4.5
		for ally: CharacterBody3D in allies:
			if _nearby_ally(ally, radius):
				ally.receive_rally(3.4 if warden else 2.8)
				supported = true
	else:
		var target := _most_wounded_ally(allies, 4.5)
		if target != null:
			target.receive_mend(clampi(roundi(target.max_hp * 0.12), 4, 14))
			_pulse_ring(target.position, 0.71, _profile["color"])
			supported = true
	if supported:
		_support_wait = 5.5 if rally else 3.8
		_pulse_ring(position, 1.05, _profile["color"])


func _most_wounded_ally(allies: Array, radius: float) -> CharacterBody3D:
	var target: CharacterBody3D
	var highest_missing := 0.0
	for ally: CharacterBody3D in allies:
		if not _nearby_ally(ally, radius):
			continue
		var missing := 1.0 - float(ally.hp) / float(ally.max_hp)
		if missing > highest_missing:
			target = ally
			highest_missing = missing
	return target


func _nearby_ally(ally: CharacterBody3D, radius: float) -> bool:
	if not is_instance_valid(ally) or ally == self or ally.hp <= 0 or not ally.is_visible_in_tree():
		return false
	return global_position.distance_squared_to(ally.global_position) <= radius * radius


func receive_rally(duration: float) -> void:
	if hp > 0:
		_rally = maxf(_rally, duration)
		_update_label()


func receive_mend(amount: int) -> void:
	if hp > 0:
		hp = mini(max_hp, hp + amount)
		_update_label()


func apply_vine_slow(duration: float, movement_factor: float) -> void:
	if hp <= 0 or _awaiting_arrival or duration <= 0.0:
		return
	var factor := clampf(movement_factor, 0.0, 1.0)
	if factor >= 1.0:
		return
	_slow_times[factor] = maxf(_slow_times.get(factor, 0.0), duration)
	_slow_factor = minf(_slow_factor, factor)


func _advance_vine_slow(delta: float) -> void:
	if _slow_times.is_empty():
		return
	_slow_factor = 1.0
	for factor: float in _slow_times.keys():
		var remaining := _slow_times[factor] - delta
		if remaining <= 0.0:
			_slow_times.erase(factor)
		else:
			_slow_times[factor] = remaining
			_slow_factor = minf(_slow_factor, factor)


func _step_toward(offset: Vector3, allies: Array) -> void:
	var forward := offset.normalized()
	var lateral := forward.cross(Vector3.UP)
	var at := global_position
	var push := 0.0
	for ally: CharacterBody3D in allies:
		if not is_instance_valid(ally) or ally == self or ally.hp <= 0 or ally.finishing:
			continue
		if not ally.is_visible_in_tree():
			continue
		var away := _ground_offset(ally.global_position, at)
		var distance_squared := away.length_squared()
		if distance_squared >= AVOIDANCE_RADIUS * AVOIDANCE_RADIUS:
			continue
		var gap := sqrt(distance_squared)
		var side := away.dot(lateral) / maxf(gap, 0.0001)
		# Resolve straight-on and coincident neighbors consistently.
		if absf(side) < 0.08:
			side = 1.0 if get_instance_id() < ally.get_instance_id() else -1.0
		push += side * (1.0 - gap / AVOIDANCE_RADIUS)
	var direction := (forward + lateral * clampf(push, -0.72, 0.72)).normalized()
	var speed := float(_profile["speed"]) * _slow_factor * (1.10 if _rally > 0.0 else 1.0)
	velocity = direction * speed
	move_and_slide()


func _face(offset: Vector3, delta: float) -> void:
	if offset.length_squared() > 0.01:
		rotation.y = lerp_angle(rotation.y, atan2(-offset.x, -offset.z), minf(delta * 12.0, 1.0))


func _has_clear_path(destination: Vector3) -> bool:
	var end := get_parent_node_3d().to_global(destination) + Vector3.UP * 0.85
	var ray := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP, end, 1)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


static func _ground_offset(from: Vector3, to: Vector3) -> Vector3:
	return Vector3(to.x - from.x, 0.0, to.z - from.z)


func _warn_for(behavior: int, offset: Vector3) -> void:
	var accent: Color = _profile["color"]
	match behavior:
		Profiles.Behavior.RUSH:
			_rush_direction = offset.normalized() if offset.length_squared() > 0.01 else -basis.z
			_cue = _effect_root(global_position + Vector3.UP * 0.045)
			_cue.global_rotation.y = atan2(-_rush_direction.x, -_rush_direction.z)
			var length := RUSH_SPEED * RUSH_TIME
			for side: float in [-0.52, 0.52]:
				_glow_box(_cue, Vector3(side, 0.0, -length * 0.5), Vector3(0.06, 0.02, length), accent)
			for i in range(3):
				_ground_ring(_cue, Vector3(0.0, 0.0, -1.1 - i * 1.35), 0.14, accent)
		Profiles.Behavior.BURST, Profiles.Behavior.ZONE:
			_mark_target(_locked_target, SNARE_RADIUS if behavior == Profiles.Behavior.ZONE else 0.83)
		Profiles.Behavior.WARDEN:
			_warn_warden(offset, accent)
		Profiles.Behavior.QUAKE:
			_warn_quake(false)
		Profiles.Behavior.OVERSEER:
			_mark_target(_locked_target, OVERSEER_VOLLEY_RADIUS)


func _mark_target(at: Vector3, radius: float) -> void:
	_clear_warning()
	_cue = _effect_root(get_parent_node_3d().to_global(at) + Vector3.UP * 0.045)
	_ground_ring(_cue, Vector3.ZERO, radius, _profile["color"])
	_ground_ring(_cue, Vector3.ZERO, 0.20, _profile["color"])


func _warn_warden(offset: Vector3, accent: Color) -> void:
	var heading := offset.normalized() if offset.length_squared() > 0.01 else -basis.z
	_cue = _effect_root(global_position + Vector3.UP * 0.057)
	_cue.global_rotation.y = atan2(-heading.x, -heading.z)
	var reach := float(_profile["reach"])
	for spread: float in [-WARDEN_SWEEP_ANGLE, WARDEN_SWEEP_ANGLE]:
		var spoke := Vector3(sin(spread), 0.0, -cos(spread)) * reach * 0.5
		var ray := _glow_box(_cue, spoke, Vector3(0.065, 0.02, reach), accent)
		ray.rotation.y = -spread
	var strip := ImmediateMesh.new()
	var material := StandardMaterial3D.new()
	material.albedo_color = accent
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	strip.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, material)
	for point: int in range(17):
		var spread := lerpf(-WARDEN_SWEEP_ANGLE, WARDEN_SWEEP_ANGLE, float(point) / 16.0)
		var at := Vector3(sin(spread), 0, -cos(spread))
		strip.surface_add_vertex(at * (reach - 0.042))
		strip.surface_add_vertex(at * (reach + 0.042))
	strip.surface_end()
	var arc := MeshInstance3D.new()
	arc.mesh = strip
	arc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cue.add_child(arc)


func _warn_quake(echo: bool) -> void:
	_clear_warning()
	_cue = _effect_root(get_parent_node_3d().to_global(_locked_target) + Vector3.UP * 0.06)
	var accent: Color = _profile["color"]
	_ground_ring(_cue, Vector3.ZERO, QUAKE_INNER_RADIUS, accent)
	if echo:
		_ground_ring(_cue, Vector3.ZERO, QUAKE_OUTER_RADIUS, accent)
		for point: int in range(8):
			var angle := TAU * point / 8.0
			var at := Vector3(cos(angle), 0, sin(angle)) * ((QUAKE_OUTER_RADIUS + QUAKE_INNER_RADIUS) * 0.5)
			_ground_ring(_cue, at, 0.13, accent)
	else:
		_ground_ring(_cue, Vector3.ZERO, 0.38, accent)


func _clear_warning() -> void:
	if is_instance_valid(_cue):
		_cue.hide()
		_cue.queue_free()
	_cue = null


func _pulse_ring(at: Vector3, radius: float, color: Color) -> void:
	var pulse := _effect_root(get_parent_node_3d().to_global(at) + Vector3.UP * 0.054)
	_ground_ring(pulse, Vector3.ZERO, radius, color)
	pulse.scale = Vector3(0.73, 1.0, 0.73)
	var bloom := pulse.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	bloom.tween_property(pulse, "scale", Vector3(1.28, 1.0, 1.28), 0.25)
	bloom.tween_callback(pulse.queue_free)


func _show_pulse(target: Vector3, color: Color) -> void:
	var origin := global_position + Vector3.UP * 1.11
	var endpoint := get_parent_node_3d().to_global(target) + Vector3.UP * 0.65
	var ray := endpoint - origin
	if ray.length_squared() <= 0.01:
		return
	var flash := _effect_root(origin)
	var beam := _glow_box(flash, ray * 0.5, Vector3(0.045, 0.045, ray.length()), color)
	beam.quaternion = Quaternion(Vector3.BACK, ray.normalized())
	var fade := flash.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	fade.tween_property(beam, "scale", Vector3(0.14, 0.14, 1.0), 0.12)
	fade.tween_callback(flash.queue_free)


func _effect_root(at: Vector3) -> Node3D:
	var effect := Node3D.new()
	effect.top_level = true
	add_child(effect)
	effect.global_position = at
	return effect


static func _glow_box(parent: Node3D, at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _glow_mesh(parent, at, mesh, color)


static func _ground_ring(parent: Node3D, at: Vector3, radius: float, color: Color) -> void:
	var mesh := TorusMesh.new()
	mesh.ring_segments = 6
	mesh.rings = 24
	mesh.inner_radius = radius - 0.035
	mesh.outer_radius = radius + 0.035
	_glow_mesh(parent, at, mesh, color)


static func _glow_mesh(parent: Node3D, at: Vector3, mesh: PrimitiveMesh, color: Color) -> MeshInstance3D:
	var visual := Art.piece(parent, at, mesh, color)
	var material := mesh.material as StandardMaterial3D
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return visual


func _attack_motion() -> float:
	match _phase:
		Attack.WINDUP:
			return sin(_windup * PI / float(_profile["windup"]))
		Attack.RUSH:
			return 0.42
		Attack.BURST:
			var interval := OVERSEER_VOLLEY_INTERVAL if profile_id == &"boss_overseer" else BURST_INTERVAL
			return 0.62 + 0.25 * _windup / interval
		Attack.QUAKE_ECHO:
			return sin(_windup * PI / QUAKE_ECHO_DELAY) * 0.52
		Attack.REPAIR:
			return 0.45 + sin(_windup * PI / OVERSEER_REPAIR_TIME) * 0.25
	return 0.0


func _physics_process(delta: float) -> void:
	var movement := global_position - _last_position
	_last_position = global_position
	if not is_visible_in_tree() or finishing:
		return
	if movement.length_squared() > 0.000001 or _phase != Attack.APPROACH or _carried_lion != null:
		_motion_settle = 0.46
	elif _motion_settle <= 0.0:
		return
	else:
		_motion_settle = maxf(0.0, _motion_settle - delta)
	var effort := _attack_motion()
	_motion.human(movement, delta, _carried_lion == null, effort)
	if _rig != null and is_boss() and effort > 0.0:
		_pose_boss_arms(effort)
	if _carried_lion != null and _rig != null:
		var load_position := _rig.to_local(_carried_lion.global_position)
		for s: String in ["L", "R"]:
			var side := -1.0 if s == "L" else 1.0
			_motion.solve(
				&"UpperArm" + s, &"Forearm" + s, &"Hand" + s,
				load_position + Vector3(0.21 * side, -0.07, 0.035),
				Vector3(0.49 * side, 0.82, 0.0)
			)


func _pose_boss_arms(effort: float) -> void:
	match profile_id:
		&"boss_warden":
			_turn(&"UpperArmL", Vector3(0.22 + 0.83 * effort, -0.37 * effort, -0.44 * effort))
			_turn(&"ForearmL", Vector3(0.32 + 0.65 * effort, 0.0, -0.26 * effort))
		&"boss_breaker":
			for side: String in ["L", "R"]:
				var arm := -1.0 if side == "L" else 1.0
				_turn(&"UpperArm" + side, Vector3(0.26 + 1.92 * effort, 0.0, 0.34 * arm * effort))
				_turn(&"Forearm" + side, Vector3(0.42 + 0.5 * effort, 0.0, 0.13 * arm * effort))
		&"boss_overseer":
			_turn(&"UpperArmR", Vector3(0.36 + 0.93 * effort, 0.10, 0.20))
			_turn(&"ForearmR", Vector3(0.28 + 0.56 * effort, 0.0, -0.15))
			if _phase == Attack.REPAIR:
				_turn(&"UpperArmL", Vector3(0.96, -0.21, -0.25))


func lift_lion(lion: Node3D) -> Tween:
	_carried_lion = lion
	lion.reparent(self, true)
	var lift := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	lift.set_trans(Tween.TRANS_SINE).set_parallel()
	lift.tween_property(lion, "position", Vector3(0, 0.91, -0.32), 0.34)
	lift.tween_property(lion, "rotation", Vector3(0, PI * 0.5, PI * 0.41), 0.34)
	return lift


func take_vine_hit(damage: int, shot_origin := Vector3.INF) -> bool:
	if hp <= 0 or _awaiting_arrival or damage <= 0:
		return false
	if shield_hp > 0 and _phase == Attack.APPROACH:
		var offset := _ground_offset(global_position, shot_origin)
		var blocking := shot_origin == Vector3.INF or -global_basis.z.normalized().dot(offset.normalized()) > 0.53
		if blocking:
			var absorbed := mini(damage, shield_hp)
			shield_hp -= absorbed
			damage -= absorbed
			_pulse_ring(position, 0.54, _profile["color"])
	hp = maxi(hp - damage, 0)
	if damage > 0 and _profile["behavior"] == Profiles.Behavior.MEND:
		_support_wait = maxf(_support_wait, 1.5)
	if hp == 0:
		finishing = true
		_repair_target = null
		_clear_warning()
		_hitbox.set_deferred("collision_layer", 0)
	elif damage > 0 and _phase == Attack.REPAIR:
		_pulse_ring(position, 1.02, REPAIR_COLOR)
		_end_attack(1.65)
	_update_label()
	return finishing


func finish_pull() -> void:
	finishing = false
	set_physics_process(false)
	hide()


func begin_pull_pose() -> void:
	_impact_model_position = _model.position
	_impact_model_rotation = _model.rotation


func pose_pull(recoil: float, cinch: float, kneel: float, dragged: float, strain: float) -> void:
	var settle := maxf(maxf(recoil, cinch), kneel)
	_model.position = _impact_model_position.lerp(Vector3.ZERO, settle)
	_model.rotation = _impact_model_rotation.lerp(Vector3.ZERO, settle)
	if _rig == null:
		return
	_rig.set_bone_pose_position(
		_bones[&"Hips"], _hip_rest + Vector3(0.055 * kneel, -0.35 * kneel, -0.15 * kneel)
	)
	_turn(&"Hips", Vector3(-0.12 * recoil + 0.12 * kneel, -0.22 * kneel, 0.12 * kneel))
	_turn(&"Chest", Vector3(0.30 * recoil - 0.32 * cinch - 0.38 * dragged, 0.24 * cinch, -0.19 * kneel + strain))
	_turn(&"Head", Vector3(0.27 * recoil - 0.32 * kneel, -0.24 * cinch, -0.052 * strain))
	for side: String in ["L", "R"]:
		var right_side := side == "R"
		var sign_x := 1.0 if right_side else -1.0
		var reach := 0.76 if right_side else 1.0
		_turn(
			&"UpperArm" + side,
			Vector3(
				0.36 * recoil + 0.86 * cinch * reach + 0.27 * dragged,
				-sign_x * 0.28 * cinch,
				sign_x * (0.63 * recoil + 0.16 * cinch + 0.10 * strain)
			)
		)
		_turn(&"Forearm" + side, Vector3(0.42 * recoil + 1.20 * cinch * reach - 0.59 * dragged, 0.0, sign_x * 0.21 * cinch))
		_turn(&"Hand" + side, Vector3(-0.30 * cinch + 0.26 * dragged, 0.0, sign_x * 0.15 * strain))
		var thigh := 0.45 if right_side else 1.24
		var shin := -1.66 if right_side else -1.33
		_turn(&"Thigh" + side, Vector3(thigh * kneel + 0.42 * dragged, 0.0, sign_x * 0.14 * kneel))
		_turn(&"Shin" + side, Vector3(shin * kneel + 0.17 * dragged, 0.0, 0.0))
		_turn(&"Foot" + side, Vector3(-(thigh + shin + 0.12) * kneel * (1.0 - dragged), 0.0, 0.0))
	_rig.force_update_all_bone_transforms()


func pull_frame(t: float) -> Transform3D:
	if _rig == null:
		return Transform3D(global_basis, global_position + Vector3.UP * lerpf(1.31, 0.62, t))
	var chest := _rig.get_bone_global_pose(_bones[&"Chest"])
	chest.origin += chest.basis.y * 0.19
	var hips := _rig.get_bone_global_pose(_bones[&"Hips"])
	hips.origin -= hips.basis.y * 0.22
	return _rig.global_transform * chest.interpolate_with(hips, t)


func _turn(bone: StringName, euler: Vector3) -> void:
	_rig.set_bone_pose_rotation(_bones[bone], Quaternion.from_euler(euler))


func _update_label() -> void:
	var warning := _phase != Attack.APPROACH
	var boss := is_boss()
	_label.visible = hp > 0 and (not boss or warning)
	if boss:
		_label.text = "⚠ %s" % attack_cue() if warning else ""
	else:
		var status := "%d HP" % hp
		if _rally > 0.0:
			status += " ↑"
		if profile_id == Profiles.STANDARD:
			_label.text = "⚠ %s" % status if warning else status
		else:
			var nameplate := display_name()
			if warning:
				nameplate = "⚠ %s" % nameplate
			if shield_hp > 0:
				status += "  ·  %d guard" % shield_hp
			_label.text = "%s\n%s" % [nameplate, status]
	_label.modulate = Color("#ff896e") if warning else _profile["color"]
	if _gear_profile in [&"shieldbearer", &"boss_warden"] and _gear.size() > 1:
		_gear[1].visible = shield_hp > 0
