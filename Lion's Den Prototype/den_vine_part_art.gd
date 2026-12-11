extends RefCounted

const Upgrades = preload("res://den_vine_upgrades.gd")
const STEEL := Color("#92a7ac")
const IRON := Color("#3c5055")
const BRASS := Color("#c5924c")
const COPPER := Color("#c87548")
const EBONY := Color("#463429")
const CORD := Color("#c6a47a")
const VERDIGRIS := Color("#628476")

static var _models: Dictionary = {}
static var _material: StandardMaterial3D


static func warm_cache() -> void:
	for id: StringName in Upgrades.REWARD_ORDER:
		mesh_for(id)


static func create(id: StringName) -> MeshInstance3D:
	var mesh := mesh_for(id)
	if mesh == null:
		return null
	var item := MeshInstance3D.new()
	item.mesh = mesh
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return item


static func mesh_for(id: StringName) -> ArrayMesh:
	if _models.has(id):
		return _models[id]
	if not Upgrades.PARTS.has(id):
		return null
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.vertex_color_use_as_albedo = true
		_material.vertex_color_is_srgb = true
		_material.roughness = 0.82
	var art := Builder.new()
	_model(art, id)
	var result := art.finish(_material)
	_models[id] = result
	return result


# Each item is assembled into one surface. Drops, thumbnails and mounted modules reuse it.
class Builder:
	var _points := PackedVector3Array()
	var _normals := PackedVector3Array()
	var _colors := PackedColorArray()
	var _triangles := PackedInt32Array()
	var _box_arrays: Array
	var _sphere_arrays: Array
	var _prism_arrays: Array
	var _thorn_arrays: Array

	func _init() -> void:
		_box_arrays = BoxMesh.new().get_mesh_arrays()
		var sphere := SphereMesh.new()
		sphere.radius = 0.5
		sphere.height = 1.0
		sphere.radial_segments = 10
		sphere.rings = 5
		_sphere_arrays = sphere.get_mesh_arrays()
		var cylinder := CylinderMesh.new()
		cylinder.bottom_radius = 0.5
		cylinder.top_radius = 0.5
		cylinder.height = 1.0
		cylinder.radial_segments = 8
		cylinder.rings = 0
		_prism_arrays = cylinder.get_mesh_arrays()
		cylinder.top_radius = 0.0
		cylinder.cap_top = false
		_thorn_arrays = cylinder.get_mesh_arrays()

	func bar(at: Vector3, size: Vector3, ink: Color, angle := 0.0) -> void:
		_stamp(_box_arrays, at, Basis(Vector3.FORWARD, angle).scaled_local(size), ink)

	func oval(at: Vector3, size: Vector3, ink: Color, angle := 0.0) -> void:
		_stamp(_sphere_arrays, at, Basis(Vector3.FORWARD, angle).scaled_local(size), ink)

	func rod(from: Vector3, to: Vector3, width: float, ink: Color, taper := false) -> void:
		var axis := to - from
		var place := Basis(Quaternion(Vector3.UP, axis.normalized()))
		place = place.scaled_local(Vector3(width, axis.length(), width))
		_stamp(_thorn_arrays if taper else _prism_arrays, (from + to) * 0.5, place, ink)

	func line(points: Array[Vector3], width: float, ink: Color) -> void:
		for i: int in range(1, points.size()):
			rod(points[i - 1], points[i], width, ink)

	func ring(at: Vector3, radii: Vector2, width: float, ink: Color, sides := 12) -> void:
		var points: Array[Vector3] = []
		for i: int in range(sides + 1):
			var angle := i * TAU / sides
			points.append(at + Vector3(radii.x * cos(angle), radii.y * sin(angle), 0))
		line(points, width, ink)

	func shard(at: Vector3, size: Vector3, ink: Color, angle := 0.0, sides := 5) -> void:
		var rim: Array[Vector3] = []
		var tilt := Basis(Vector3.BACK, angle)
		for side: int in range(sides):
			var a := side * TAU / sides
			rim.append(at + tilt * Vector3(cos(a) * size.x * 0.5, 0, sin(a) * size.z * 0.5))
		var tip := at + tilt * Vector3(0, size.y * 0.58, 0)
		var base := at - tilt * Vector3(0, size.y * 0.42, 0)
		for side: int in range(sides):
			var one := rim[side]
			var two := rim[(side + 1) % sides]
			_facet(tip, one, two, ink.lightened(0.13 * (side % 3)))
			_facet(base, two, one, ink.darkened(0.08 * (side % 3)))

	func _facet(a: Vector3, b: Vector3, c: Vector3, ink: Color) -> void:
		var normal := (c - a).cross(b - a).normalized()
		for corner: Vector3 in [a, b, c]:
			_triangles.append(_points.size())
			_points.append(corner)
			_normals.append(normal)
			_colors.append(ink)

	func _stamp(arrays: Array, at: Vector3, frame: Basis, ink: Color) -> void:
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var orient := frame.inverse().transposed()
		var first := _points.size()
		for i: int in range(vertices.size()):
			_points.append(at + frame * vertices[i])
			_normals.append((orient * normals[i]).normalized())
			_colors.append(ink)
		for index: int in indices:
			_triangles.append(first + index)

	func finish(material: Material) -> ArrayMesh:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = _points
		arrays[Mesh.ARRAY_NORMAL] = _normals
		arrays[Mesh.ARRAY_COLOR] = _colors
		arrays[Mesh.ARRAY_INDEX] = _triangles
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(0, material)
		return mesh


static func _model(art: Builder, id: StringName) -> void:
	match id:
		&"fastroot_grip": _fastroot(art)
		&"stonebark_grip": _stonebark(art)
		&"longstem_grip": _longstem(art)
		&"reed_grip": _reed(art)
		&"runebud_grip": _runebud(art)
		&"twin_weave": _twin(art)
		&"bramble_fan": _bramble(art)
		&"needle_weave": _needle(art)
		&"trellis_loop": _trellis(art)
		&"longwire_weave": _longwire(art)
		&"barbed_shoot": _barbed(art)
		&"pollen_pod": _pollen(art)
		&"rime_creeper": _rime(art)
		&"glassvine_seed": _glass(art)
		&"sunleaf_seed": _sunleaf(art)
		&"sap_knot": _sap(art)
		&"creekstone_knot": _creekstone(art)
		&"burstbloom_knot": _burstbloom(art)
		&"deepgrain_knot": _deepgrain(art)
		&"wildseed_knot": _wildseed(art)


static func _fastroot(art: Builder) -> void:
	art.line([Vector3(-0.23, -0.32, 0), Vector3(-0.12, -0.24, 0), Vector3(0.02, 0.15, 0), Vector3(0.13, 0.32, 0)], 0.202, Color("#9f5738"))
	art.oval(Vector3(-0.23, -0.30, 0), Vector3(0.19, 0.17, 0.17), Color("#ae6544"))
	art.rod(Vector3(0.084, 0.24, 0), Vector3(0.15, 0.37, 0), 0.235, BRASS)
	for i: int in range(3):
		var y := i * 0.086 - 0.15
		art.rod(Vector3(-0.17 + i * 0.028, y, 0.071), Vector3(0.02 + i * 0.028, y + 0.061, 0.091), 0.032, EBONY)
	art.ring(Vector3(-0.26, -0.34, 0.019), Vector2(0.105, 0.077), 0.035, COPPER, 8)


static func _stonebark(art: Builder) -> void:
	art.bar(Vector3.ZERO, Vector3(0.39, 0.59, 0.22), EBONY, -0.17)
	art.bar(Vector3(0.035, 0.30, 0), Vector3(0.41, 0.122, 0.25), IRON, -0.17)
	art.shard(Vector3(-0.064, 0.063, 0.112), Vector3(0.29, 0.42, 0.15), Color("#85888a"), -0.14, 6)
	art.shard(Vector3(0.10, -0.13, 0.09), Vector3(0.22, 0.32, 0.115), Color("#697c7c"), -0.29, 5)
	art.bar(Vector3(-0.041, -0.30, 0.023), Vector3(0.38, 0.066, 0.27), BRASS, -0.17)


static func _longstem(art: Builder) -> void:
	var start := Vector3(-0.18, -0.39, 0)
	var end := Vector3(0.20, 0.39, 0)
	art.rod(start, end, 0.145, Color("#b38e49"))
	for i: int in range(4):
		var center := start.lerp(end, 0.21 + i * 0.18)
		var edge := (end - start).normalized() * 0.028
		art.rod(center - edge, center + edge, 0.182, Color("#6e532f"))
	art.rod(start, start.lerp(end, 0.125), 0.186, BRASS)
	art.rod(end.lerp(start, 0.12), end, 0.171, BRASS)
	art.rod(end, end + Vector3(0.063, 0.095, 0), 0.139, STEEL, true)


static func _reed(art: Builder) -> void:
	for i: int in range(4):
		var x := (i - 1.5) * 0.087
		var tint := Color("#8d9856").lightened(i * 0.058)
		art.rod(Vector3(x - 0.056, -0.37, i % 2 * 0.08), Vector3(x + 0.07, 0.25 + (i % 3) * 0.063, i % 2 * 0.08), 0.13, tint)
	for y: float in [-0.26, 0.13, 0.23]:
		art.bar(Vector3(y * 0.20, y, 0.039), Vector3(0.37, 0.061, 0.23), CORD, -0.10)
	art.line([Vector3(-0.17, -0.26, 0.17), Vector3(0.18, -0.11, 0.19), Vector3(-0.09, 0.13, 0.15)], 0.036, Color("#7f5739"))


static func _runebud(art: Builder) -> void:
	var pigment := Color("#674363")
	art.rod(Vector3(-0.08, -0.40, 0), Vector3(0.0, 0.16, 0), 0.21, pigment)
	art.rod(Vector3.ZERO, Vector3(-0.25, 0.33, 0), 0.123, pigment, true)
	art.rod(Vector3(0.01, 0.06, 0.008), Vector3(0.25, 0.36, 0), 0.153, pigment, true)
	art.shard(Vector3(0.012, 0.23, 0.071), Vector3(0.30, 0.35, 0.21), Color("#aa84bb"), 0.16)
	art.rod(Vector3(-0.102, -0.33, 0), Vector3(-0.063, -0.24, 0), 0.254, BRASS)
	art.ring(Vector3(-0.033, -0.09, 0.107), Vector2(0.067, 0.081), 0.026, Color("#e1a56e"), 6)


static func _twin(art: Builder) -> void:
	for side: float in [-1.0, 1.0]:
		art.ring(Vector3(0.22 * side, 0.063, 0), Vector2(0.15, 0.26), 0.086, COPPER, 12)
		art.ring(Vector3(0.22 * side, 0.063, 0.069), Vector2(0.149, 0.25), 0.029, Color("#e3b18a"), 12)
		art.rod(Vector3(0.22 * side, -0.35, 0), Vector3(0.22 * side, -0.18, 0), 0.12, IRON)
	art.bar(Vector3(0, -0.23, 0), Vector3(0.53, 0.09, 0.16), IRON)
	art.oval(Vector3(0, -0.23, 0.084), Vector3(0.123, 0.075, 0.04), BRASS)


static func _bramble(art: Builder) -> void:
	var root := Vector3(0, -0.28, 0)
	var bark := Color("#4c3d2f")
	for side: float in [-1.0, 0.0, 1.0]:
		var elbow := Vector3(side * 0.21, 0.05, 0.03)
		var prong := Vector3(side * 0.39, 0.34 - absf(side) * 0.06, -0.014)
		art.rod(root, elbow, 0.093, bark)
		art.rod(elbow, prong, 0.086, bark, true)
		art.rod(elbow, elbow + Vector3(0.12 if side <= 0.0 else -0.12, 0.14, 0.075), 0.082, COPPER, true)
	art.bar(Vector3(0, -0.29, 0.009), Vector3(0.21, 0.15, 0.16), IRON)
	art.rod(Vector3(0, -0.40, 0), root, 0.141, BRASS)


static func _needle(art: Builder) -> void:
	art.shard(Vector3.ZERO, Vector3(0.22, 0.94, 0.13), STEEL, -0.25, 6)
	art.ring(Vector3(-0.035, 0.17, 0.053), Vector2(0.077, 0.115), 0.046, IRON, 8)
	for i: int in range(4):
		var y := -0.22 + i * 0.052
		art.bar(Vector3(-y * 0.28, y, 0.009), Vector3(0.19, 0.026, 0.164), COPPER, -0.22)


static func _trellis(art: Builder) -> void:
	art.ring(Vector3.ZERO, Vector2(0.37, 0.41), 0.098, VERDIGRIS, 8)
	art.ring(Vector3(0, 0, 0.058), Vector2(0.365, 0.405), 0.037, BRASS, 8)
	for x: float in [-0.25, -0.11, 0.04]:
		art.rod(Vector3(x, -0.24, 0.007), Vector3(x + 0.23, 0.26, 0.007), 0.048, Color("#ad8657"))
		art.rod(Vector3(x + 0.23, -0.22, 0.05), Vector3(x, 0.24, 0.05), 0.04, Color("#d0ae6f"))
	art.oval(Vector3(0.33, 0, 0.036), Vector3(0.088, 0.111, 0.1), IRON)


static func _longwire(art: Builder) -> void:
	var spool_start := Vector3(-0.29, -0.13, 0.10)
	var spool_end := Vector3(0.24, 0.14, -0.08)
	art.rod(spool_start, spool_end, 0.39, IRON)
	for i: int in range(8):
		var middle := spool_start.lerp(spool_end, 0.12 + i * 0.104)
		var lip := (spool_end - spool_start).normalized() * 0.014
		art.rod(middle - lip, middle + lip, 0.44, STEEL if i % 3 == 0 else Color("#547981"))
	var axle := (spool_end - spool_start).normalized()
	art.rod(spool_start - axle * 0.06, spool_start + axle * 0.04, 0.62, IRON)
	art.rod(spool_end - axle * 0.038, spool_end + axle * 0.056, 0.62, IRON)
	art.rod(spool_end, spool_end + axle * 0.09, 0.224, BRASS)
	art.line([Vector3(0, 0.22, 0.20), Vector3(0.15, 0.34, 0.24), Vector3(0.37, 0.34, 0.20)], 0.051, STEEL)


static func _barbed(art: Builder) -> void:
	art.shard(Vector3(0, -0.02, 0), Vector3(0.35, 0.75, 0.23), Color("#763f2a"), -0.19)
	art.rod(Vector3(-0.13, -0.29, 0.111), Vector3(0.12, 0.34, 0.1), 0.052, COPPER, true)
	for i: int in range(4):
		var x := -0.13 + i * 0.073
		var y := -0.25 + i * 0.15
		var side := -1.0 if i % 2 == 0 else 1.0
		art.rod(Vector3(x, y, 0.105), Vector3(x + 0.25 * side, y + 0.15, 0.11), 0.103, Color("#f1a656"), true)


static func _pollen(art: Builder) -> void:
	art.oval(Vector3(0, 0.025, -0.024), Vector3(0.49, 0.51, 0.29), Color("#714269"))
	for i: int in range(5):
		var angle := i * TAU / 5.0
		var offset := Vector3(sin(angle), cos(angle), 0) * 0.20
		art.oval(offset + Vector3(0, 0, 0.065), Vector3(0.246, 0.34, 0.17), Color("#ad689b").lightened((i % 3) * 0.135), angle)
	for i: int in range(7):
		var angle := i * TAU / 7.0
		art.oval(Vector3(0.102 * cos(angle), 0.10 * sin(angle), 0.174), Vector3(0.095, 0.093, 0.051), Color("#e9ad7c"))
	art.oval(Vector3(0, 0, 0.211), Vector3(0.127, 0.128, 0.073), Color("#efb9cb"))


static func _rime(art: Builder) -> void:
	art.line([Vector3(-0.29, -0.32, 0), Vector3(-0.09, -0.23, 0), Vector3(0, -0.06, 0.025), Vector3(0.04, 0.13, 0), Vector3(0.28, 0.31, 0)], 0.101, Color("#237678"))
	art.shard(Vector3(-0.16, 0.06, 0.053), Vector3(0.205, 0.45, 0.152), Color("#a4eddc"), 0.55)
	art.shard(Vector3(0.16, -0.03, 0.099), Vector3(0.17, 0.355, 0.17), Color("#69b7ae"), -0.98)
	art.shard(Vector3(0.10, 0.23, 0.08), Vector3(0.165, 0.355, 0.14), Color("#b6ecd9"), 0.64)


static func _glass(art: Builder) -> void:
	art.shard(Vector3(0, 0.033, 0), Vector3(0.53, 0.83, 0.35), Color("#8489bc"), -0.23, 6)
	art.shard(Vector3(0.047, 0.073, 0.15), Vector3(0.185, 0.59, 0.102), Color("#b9b8f4"), -0.23, 4)
	art.line([Vector3(-0.24, -0.027, 0.019), Vector3(-0.11, -0.28, 0.07), Vector3(0.09, -0.33, 0.06), Vector3(0.22, -0.18, 0.096)], 0.099, Color("#424367"))


static func _sunleaf(art: Builder) -> void:
	art.shard(Vector3(0.02, 0.024, 0), Vector3(0.29, 0.77, 0.205), Color("#f0cf70"), 0.09)
	for side: float in [-1.0, 1.0]:
		art.shard(Vector3(side * 0.176, 0.01, -0.017), Vector3(0.269, 0.61, 0.115), Color("#cc8839"), -0.60 * side, 5)
		art.rod(Vector3(side * 0.086, -0.18, 0.062), Vector3(side * 0.30, 0.25, 0.069), 0.037, Color("#fae3a0"), true)
	art.oval(Vector3(0.002, -0.161, 0.075), Vector3(0.193, 0.35, 0.15), Color("#aa6429"))


static func _sap(art: Builder) -> void:
	art.ring(Vector3(0, 0.24, 0), Vector2(0.167, 0.15), 0.069, CORD, 10)
	art.shard(Vector3(0.01, -0.12, 0.01), Vector3(0.50, 0.565, 0.31), Color("#c77929"), -0.40, 6)
	art.bar(Vector3(-0.005, 0.08, 0.022), Vector3(0.41, 0.112, 0.335), IRON, -0.17)
	art.rod(Vector3(-0.21, -0.07, 0.15), Vector3(0.23, -0.167, 0.14), 0.055, CORD)
	art.shard(Vector3(0.07, -0.123, 0.161), Vector3(0.169, 0.238, 0.07), Color("#f3b765"), -0.39)


static func _creekstone(art: Builder) -> void:
	art.oval(Vector3(0, -0.035, 0), Vector3(0.69, 0.52, 0.272), Color("#6c8b9b"), -0.29)
	art.oval(Vector3(0.01, 0, 0.092), Vector3(0.576, 0.361, 0.103), Color("#819ba0"), -0.29)
	art.ring(Vector3(-0.05, 0.245, 0.013), Vector2(0.126, 0.129), 0.055, Color("#c3b9a1"), 10)
	art.line([Vector3(-0.288, -0.20, 0.052), Vector3(-0.034, 0.046, 0.17), Vector3(0.226, 0.205, 0.068)], 0.057, CORD)
	art.line([Vector3(-0.242, 0.162, 0.06), Vector3(-0.034, 0.046, 0.19), Vector3(0.26, -0.199, 0.059)], 0.067, CORD)


static func _burstbloom(art: Builder) -> void:
	art.oval(Vector3(0, -0.16, 0), Vector3(0.52, 0.4, 0.33), Color("#825733"))
	for i: int in range(7):
		var step := (i - 3) * 0.074
		art.rod(Vector3(step * 0.74, -0.31, 0.103), Vector3(step, 0.007, 0.121), 0.045, CORD)
	art.rod(Vector3(-0.24, -0.02, 0.1), Vector3(0.24, -0.02, 0.1), 0.08, Color("#a88255"))
	for i: int in range(5):
		var step := (i - 2) * 0.126
		art.shard(Vector3(step * 0.82, 0.153 + 0.051 * (2 - absf(i - 2)), 0.035), Vector3(0.143, 0.42, 0.16), Color("#d67755").lightened(0.069 * i), -step * 3.8)
	art.oval(Vector3(0, 0.102, 0.13), Vector3(0.206, 0.22, 0.11), Color("#f7be70"))


static func _deepgrain(art: Builder) -> void:
	art.bar(Vector3.ZERO, Vector3(0.77, 0.224, 0.24), Color("#533532"), -0.27)
	art.rod(Vector3(-0.40, -0.11, 0.006), Vector3(-0.31, -0.08, 0.006), 0.263, STEEL)
	art.rod(Vector3(0.32, 0.079, 0.007), Vector3(0.41, 0.11, 0.007), 0.263, IRON)
	art.rod(Vector3(-0.25, -0.085, 0.125), Vector3(0.28, 0.063, 0.137), 0.027, Color("#b27250"))
	for i: int in range(4):
		var x := -0.095 + i * 0.057
		art.bar(Vector3(x, x * 0.32, 0), Vector3(0.035, 0.283, 0.279), CORD, 0.12)
	art.ring(Vector3(0.04, 0.15, 0.035), Vector2(0.13, 0.19), 0.047, EBONY, 10)


static func _wildseed(art: Builder) -> void:
	art.ring(Vector3(0, 0.269, 0.016), Vector2(0.155, 0.149), 0.053, CORD, 10)
	for i: int in range(3):
		var offset := (i - 1) * 0.22
		var y := -0.14 if i == 1 else -0.065
		art.rod(Vector3(0, 0.16, 0.039), Vector3(offset, y + 0.091, 0.087), 0.044, CORD)
		var position := Vector3(offset, y, 0.02 + (i % 2) * 0.077)
		art.oval(position, Vector3(0.218, 0.388, 0.21), Color("#6f7543").lightened((2 - i) * 0.07), offset * -1.96)
		art.rod(position + Vector3(0.04, -0.12, 0.096), position + Vector3(-0.006, 0.08, 0.115), 0.028, Color("#b3a46a"), true)
	art.oval(Vector3(0, 0.155, 0.068), Vector3(0.154, 0.147, 0.126), BRASS)
