extends Node3D

signal cue_requested(cue: String)

const Poacher = preload("res://den_poacher.gd")
const Upgrades = preload("res://den_vine_upgrades.gd")
const Shapes = preload("res://den_vine_shapes.gd")
const GroundFx = preload("res://den_vine_ground_fx.gd")
const SHAFT_SHADER = preload("res://den_vine_shaft.gdshader")
const FLIGHT := 0.14
const CINCH := GroundFx.CINCH
const YANK := GroundFx.YANK
const BURIED := 1.48
const LIFE := 1.92
const FLIGHT_LIFE := 0.40
const SIDES := 8
const LEAF_COUNT := 6
const FLIGHT_POINTS := 19
const COIL_SEGMENTS := 36

static var _flight_mesh: ArrayMesh
static var _finishing_mesh: ArrayMesh

class Splash extends MeshInstance3D:
	static var _ring: TorusMesh
	static var _base: StandardMaterial3D
	var active := false
	var _pooled := false
	var _age := 0.0
	var _radius := 0.0
	var _tint: Color
	var _material: StandardMaterial3D

	static func warm_cache() -> void:
		if _ring != null:
			return
		_ring = TorusMesh.new()
		_ring.inner_radius = 0.91
		_ring.outer_radius = 1.0
		_ring.rings = 24
		_ring.ring_segments = 6
		_base = StandardMaterial3D.new()
		_base.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_base.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_base.cull_mode = BaseMaterial3D.CULL_DISABLED

	func prepare(reusable: bool) -> void:
		warm_cache()
		_pooled = reusable
		mesh = _ring
		_material = _base.duplicate() as StandardMaterial3D
		material_override = _material
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		hide()
		set_process(false)

	func begin(at: Vector3, radius: float, tint: Color) -> void:
		_age = 0.0
		_radius = radius
		_tint = tint
		active = true
		global_position = at
		_material.albedo_color = Color(tint, 0.65)
		scale = Vector3.ONE * radius * 0.14
		show()
		set_process(true)

	func clear() -> void:
		active = false
		hide()
		set_process(false)
		if not _pooled:
			queue_free()

	func _process(delta: float) -> void:
		_age += delta
		var t := _age / 0.29
		if t >= 1.0:
			clear()
			return
		var outward := t * (2.0 - t)
		var extent := _radius * lerpf(0.14, 1.0, outward)
		scale = Vector3(extent, 0.42, extent)
		_material.albedo_color = Color(_tint, 0.65 * (1.0 - t * t))

var active := false
var _pooled := false
var _origin: Vector3
var _contact: Vector3
var _ground: Vector3
var _start_feet: Vector3
var _start_yaw := 0.0
var _coil_angle := 0.0
var _caught: Poacher
var _age := 0.0
var _tied := false
var _pulled := false
var _buried := false
var _impact := false
var _shaft: MeshInstance3D
var _shaft_material: ShaderMaterial
var _leaves: MultiMeshInstance3D
var _leaf_batch: MultiMesh
var _ground_fx: GroundFx
# These packs mirror the arc, coil and phase parameters read by the shaft shader.
var _motion := PackedVector4Array()
var _path := Vector3.ZERO
var _color: Color
var _tip_size := 1.0
var _shape_scale := 1.0
var _arc_side := Vector3.RIGHT
var _arc_start: Vector3
var _arc_end: Vector3
var _arc_lift := 0.0
var _arc_ripple := 0.0
var _coil_high := Transform3D.IDENTITY
var _coil_low := Transform3D.IDENTITY
var _root_delta := Vector3.ZERO
var _anchor_yaw := 0.0


static func warm_cache() -> void:
	if _flight_mesh != null:
		return
	_flight_mesh = _make_shaft(false)
	_finishing_mesh = _make_shaft(true)
	Shapes.warm_cache()
	GroundFx.warm_cache()
	Splash.warm_cache()


static func anchor_point(origin: Vector3, feet: Vector3) -> Vector3:
	var direction := origin - feet
	direction.y = 0.0
	return feet + direction.normalized() * 0.58


static func play_splash(effects: Node3D, impact: Vector3, radius: float, visual: Dictionary) -> void:
	var ring := Splash.new()
	effects.add_child(ring)
	ring.prepare(false)
	ring.begin(impact, radius, visual.get("highlight", Upgrades.DEFAULT_VISUAL["highlight"]))


func _ready() -> void:
	set_process(false)


func prepare(reusable: bool, with_ground_burst: bool) -> void:
	warm_cache()
	_pooled = reusable
	_motion.resize(11)
	_shaft = MeshInstance3D.new()
	_shaft.mesh = _finishing_mesh if with_ground_burst else _flight_mesh
	_shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shaft_material = ShaderMaterial.new()
	_shaft_material.shader = SHAFT_SHADER
	_shaft.material_override = _shaft_material
	add_child(_shaft)

	_leaf_batch = MultiMesh.new()
	_leaf_batch.transform_format = MultiMesh.TRANSFORM_3D
	_leaf_batch.use_colors = true
	_leaf_batch.mesh = Shapes.shape(&"leaf")
	_leaf_batch.instance_count = LEAF_COUNT + 2
	_leaves = MultiMeshInstance3D.new()
	_leaves.multimesh = _leaf_batch
	_leaves.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_leaves)
	if with_ground_burst:
		_ground_fx = GroundFx.new()
		add_child(_ground_fx)
	hide()


func throw_vine(origin: Vector3, contact: Vector3, caught: Poacher, ground: Vector3, visual: Dictionary = {}) -> void:
	if _shaft == null:
		prepare(false, caught != null)
	_origin = origin
	_contact = contact
	_caught = caught
	_ground = ground + Vector3.UP * 0.028
	_age = 0.0
	_tied = false
	_pulled = false
	_buried = false
	_impact = bool(visual.get("impact", caught != null))
	if caught != null:
		_start_feet = caught.global_position
		_start_yaw = caught.rotation.y
		_root_delta = _ground - _start_feet
		_root_delta.y = 0.0
		_anchor_yaw = atan2(-_root_delta.x, -_root_delta.z) if not _root_delta.is_zero_approx() else _start_yaw
		var hit_side := caught.to_local(contact)
		_coil_angle = atan2(hit_side.z, hit_side.x)
		caught.begin_pull_pose()
		_ground_fx.position = _ground

	var core: Color = visual.get("color", Upgrades.DEFAULT_VISUAL["color"])
	_color = visual.get("highlight", Upgrades.DEFAULT_VISUAL["highlight"])
	var style: StringName = visual.get("style", Upgrades.DEFAULT_VISUAL["style"])
	_shape_scale = float(visual.get("width", 1.0))
	_path = Shapes.path_motion(visual.get("path", &"stock"))
	_tip_size = Shapes.tip_size(style)
	_shaft_material.set_shader_parameter("core_tint", core)
	_shaft_material.set_shader_parameter("tip_tint", _color)
	_leaf_batch.mesh = Shapes.shape(style)
	var bounds := AABB(_origin, Vector3.ZERO).expand(_contact).grow(0.82)
	if caught != null:
		bounds = bounds.expand(_start_feet + Vector3.UP * 2.12).expand(_ground - Vector3.UP * 1.7).grow(0.65)
	_shaft.custom_aabb = bounds
	_leaf_batch.custom_aabb = bounds
	for i: int in range(LEAF_COUNT):
		_leaf_batch.set_instance_color(i, core.lerp(_color, 0.46 + float(i) * 0.09))
	_leaf_batch.set_instance_color(LEAF_COUNT, _color.lightened(0.20))
	_leaf_batch.set_instance_color(LEAF_COUNT + 1, _color.lightened(0.30))
	_leaf_batch.visible_instance_count = LEAF_COUNT + 1
	_shaft.hide()
	_leaves.hide()
	active = true
	show()
	set_process(true)


func clear() -> void:
	active = false
	_caught = null
	if _ground_fx != null:
		_ground_fx.hide()
	hide()
	set_process(false)
	if not _pooled:
		queue_free()


func _process(delta: float) -> void:
	if not active:
		return
	_age += delta
	if _caught == null:
		if _age >= FLIGHT_LIFE:
			clear()
			return
		_fly()
		return
	if not is_instance_valid(_caught) or not _caught.finishing:
		clear()
		return
	if _age >= LIFE:
		_caught.finish_pull()
		clear()
		return
	if _age < FLIGHT:
		_fly()
		return
	_finish_animation()


func _fly() -> void:
	var tip := minf(1.0, _age / FLIGHT)
	var tail := smoothstep(0.18, FLIGHT_LIFE, _age) * tip if _caught == null else 0.0
	var lift := 0.27 if _caught == null else 0.45
	var recoil := 1.0 - 0.60 * smoothstep(0.22, FLIGHT_LIFE, _age)
	_layout_arc(_origin, _contact, lift)
	_update_shaft(tail, tip, 0.0, 0.0, 0.0, 0.052 * recoil, 0.0, false)
	_update_leaves(tail, tip, 0.0, 0.0, 0.0, false)


func _finish_animation() -> void:
	var impact_age := _age - FLIGHT
	var recoil := smoothstep(0.0, 0.083, impact_age) * (1.0 - smoothstep(0.10, 0.32, impact_age))
	var cinch := smoothstep(0.21, CINCH, _age)
	var knee := smoothstep(0.43, YANK, _age)
	var tug := smoothstep(YANK, YANK + 0.13, _age)
	var drag := smoothstep(YANK + 0.06, BURIED, _age)
	if not _buried:
		var strain := sin(impact_age * 21.0) * 0.10 * sin(cinch * PI / 2.0) * (1.0 - drag)
		var shift := _start_feet + _root_delta * (0.24 * knee + 0.76 * drag)
		shift.y -= 0.052 * tug + 1.86 * drag
		_caught.global_position = shift
		_caught.rotation.y = lerp_angle(_start_yaw, _anchor_yaw, 0.54 * knee + 0.46 * drag)
		_caught.pose_pull(recoil, cinch, knee, drag, strain)
		_coil_high = _caught.pull_frame(0.0)
		_coil_low = _caught.pull_frame(1.0)
		if _age >= BURIED:
			_buried = true
			_caught.hide()

	if _age >= CINCH and not _tied:
		_tied = true
		cue_requested.emit("vine_cinch")
	if _age >= YANK and not _pulled:
		_pulled = true
		cue_requested.emit("pull")

	var settle := smoothstep(BURIED, LIFE, _age)
	_ground_fx.update_burst(_age, settle)
	var attach := smoothstep(FLIGHT, FLIGHT + 0.12, _age)
	var wrap := smoothstep(FLIGHT, CINCH, _age)
	var rooted := smoothstep(FLIGHT + 0.05, CINCH, _age)
	var lift := (1.0 - rooted) * 0.44 + 0.20 * sin(rooted * PI)
	var base := _origin.lerp(_ground, rooted)
	var seam := _contact.lerp(_coil_position(0.0, cinch), attach)
	var width := lerpf(0.052, 0.065, attach) * (1.0 - 0.94 * settle)
	_layout_arc(base, seam, lift)
	_update_shaft(0.0, 1.0, attach, wrap, cinch, width, settle, true)
	_update_leaves(0.0, 1.0, attach, wrap, cinch, true, settle)


func _layout_arc(start: Vector3, stop: Vector3, lift: float) -> void:
	_arc_start = start
	_arc_end = stop
	var axis := stop - start
	var extent := axis.length()
	_arc_side = axis.cross(Vector3.UP).normalized()
	if _arc_side.is_zero_approx():
		_arc_side = Vector3.RIGHT
	_arc_lift = minf(lift, extent * 0.095)
	_arc_ripple = _path.x * smoothstep(0.0, 1.5, extent)


func _arc_position(t: float) -> Vector3:
	var envelope := sin(t * PI)
	var beat := t * TAU * _path.y - _age * 22.0
	var ripple := _arc_ripple * envelope
	var point := _arc_start.lerp(_arc_end, t)
	point.y += envelope * _arc_lift + cos(beat) * ripple * _path.z
	return point + _arc_side * (sin(beat) * ripple)


func _coil_position(t: float, tension: float) -> Vector3:
	var angle := _coil_angle + t * TAU * 2.05
	var radius := lerpf(0.47, 0.34, t) * lerpf(1.05, 0.86, tension)
	var center := _coil_high.origin.lerp(_coil_low.origin, t)
	var side := _coil_high.basis.x.lerp(_coil_low.basis.x, t)
	var back := _coil_high.basis.z.lerp(_coil_low.basis.z, t)
	return center + side * (cos(angle) * radius) + back * (sin(angle) * radius * 0.78)


func _update_shaft(begin: float, end: float, attach: float, wrap: float, cinch: float, width: float, settle: float, coiling: bool) -> void:
	_motion[0] = _packed(_arc_start, _arc_lift)
	_motion[1] = _packed(_arc_end, attach)
	_motion[4] = _packed(_coil_high.basis.x, _age)
	_motion[7] = _packed(_coil_low.basis.z, width * _shape_scale)
	_motion[8] = _packed(_ground - Vector3.UP * 0.06, _path.z)
	_motion[9] = _packed(_contact, float(coiling))
	_motion[10] = Vector4(begin, end, _path.x, _path.y)
	if coiling:
		_motion[2] = _packed(_coil_high.origin, wrap)
		_motion[3] = _packed(_coil_low.origin, settle)
		_motion[5] = _packed(_coil_high.basis.z, cinch)
		_motion[6] = _packed(_coil_low.basis.x, _coil_angle)
	else:
		_motion[3] = Vector4.ZERO
	_shaft_material.set_shader_parameter("motion", _motion)
	_shaft.show()


func _update_leaves(begin: float, end: float, attach: float, wrap: float, cinch: float, coiling: bool, settle := 0.0) -> void:
	_leaves.visible = settle < 0.85
	if not _leaves.visible:
		return
	var drift := (1.0 - settle) * (1.0 - 0.52 * smoothstep(0.24, FLIGHT_LIFE, _age) if not coiling else 1.0)
	var fade := smoothstep(0.0, 0.5, _arc_start.distance_to(_arc_end)) if not coiling else 1.0
	for leaf: int in range(LEAF_COUNT + 1):
		var index := float(leaf) / LEAF_COUNT
		var t := lerpf(0.21, 1.0, index)
		var point: Vector3
		var ahead: Vector3
		if coiling and index >= 0.34:
			var coil_t := inverse_lerp(0.34, 1.0, index) * wrap
			point = _contact.lerp(_coil_position(coil_t, cinch), attach)
			ahead = _contact.lerp(_coil_position(coil_t + 0.012, cinch), attach)
		else:
			var arc_t := lerpf(begin, end, minf(1.0, t / 0.45) if coiling else t)
			point = _arc_position(arc_t)
			ahead = _arc_position(arc_t + 0.012)
		point = point.lerp(_ground - Vector3.UP * 0.06, settle)
		var heading := (ahead - point).normalized()
		if heading.is_zero_approx():
			heading = Vector3.BACK
		var side := _arc_side * (1.0 if leaf % 2 == 0 else -1.0)
		var tip := leaf == LEAF_COUNT
		var axis := (heading * 0.45 + side * 0.76 + Vector3.UP * 0.38).normalized()
		var size := (0.53 + 0.18 * sin(leaf * 1.62 + _age * 18.0)) * fade
		if tip:
			axis = (heading + Vector3.UP * 0.32).normalized()
			size = _tip_size
			point -= axis * (0.10 * size)
		_leaf_batch.set_instance_transform(leaf, _ornament_transform(point, axis, size * drift * _shape_scale))
	var spark := _impact and _age >= FLIGHT and _age < FLIGHT + 0.17
	_leaf_batch.visible_instance_count = LEAF_COUNT + (2 if spark else 1)
	if spark:
		var fade_out := 1.0 - smoothstep(FLIGHT, FLIGHT + 0.17, _age)
		var axis := (Vector3.UP + _arc_side * sin(_age * 32.0) * 0.48).normalized()
		_leaf_batch.set_instance_transform(LEAF_COUNT + 1, _ornament_transform(_contact, axis, (1.0 + fade_out) * fade_out))


func preview(finisher: bool) -> void:
	throw_vine(Vector3(-0.75, 0.10, 0.0), Vector3(0.8, 0.44, 0.0), null, Vector3.ZERO, {"impact": true})
	set_process(false)
	if not finisher:
		_process(0.18)
		return
	_age = 0.99
	_ground = Vector3(0.27, 0.04, 0.18)
	_coil_high = Transform3D(Basis.IDENTITY, Vector3(0.41, 0.93, 0.0))
	_coil_low = Transform3D(Basis.IDENTITY, Vector3(0.37, 0.39, 0.02))
	_layout_arc(_ground, _coil_position(0.0, 0.9), 0.0)
	_update_shaft(0.0, 1.0, 1.0, 1.0, 0.9, 0.063, 0.0, true)
	_update_leaves(0.0, 1.0, 1.0, 1.0, 0.9, true)
	_ground_fx.position = _ground
	_ground_fx.update_burst(_age, 0.0)


static func _ornament_transform(at: Vector3, axis: Vector3, size: float) -> Transform3D:
	var width_axis := axis.cross(Vector3.UP).normalized()
	if width_axis.is_zero_approx():
		width_axis = Vector3.RIGHT
	var basis := Basis(width_axis, axis, width_axis.cross(axis))
	return Transform3D(basis.scaled(Vector3.ONE * size), at)


static func _packed(vector: Vector3, scalar: float) -> Vector4:
	return Vector4(vector.x, vector.y, vector.z, scalar)


static func _make_shaft(finisher: bool) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var points := FLIGHT_POINTS + (COIL_SEGMENTS if finisher else 0)
	for ring: int in range(points):
		var coil := ring >= FLIGHT_POINTS
		var t := float(ring - FLIGHT_POINTS + 1) / COIL_SEGMENTS if coil else float(ring) / (FLIGHT_POINTS - 1)
		for side: int in range(SIDES):
			var angle := TAU * side / SIDES
			vertices.append(Vector3(cos(angle), sin(angle), 0.0))
			uvs.append(Vector2(t, float(coil)))
			colors.append(Color(0.81 if side % 3 == 0 else 1.0, 1.0, 1.0))
			if ring < points - 1:
				var a := ring * SIDES + side
				var b := a + SIDES
				var c := ring * SIDES + ((side + 1) % SIDES)
				var d := c + SIDES
				indices.append_array(PackedInt32Array([a, c, b, c, d, b]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
