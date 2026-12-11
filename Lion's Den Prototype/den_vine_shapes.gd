extends RefCounted

const STYLES: Array[StringName] = [&"leaf", &"thorn", &"bloom", &"rime", &"glass", &"sun"]

static var _shapes: Dictionary = {}
static var _material: StandardMaterial3D


static func warm_cache() -> void:
	if _material != null:
		return
	_material = StandardMaterial3D.new()
	_material.vertex_color_use_as_albedo = true
	_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_material.roughness = 0.83
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for style: StringName in STYLES:
		_shapes[style] = _build(style)


static func shape(style: StringName) -> Mesh:
	warm_cache()
	return _shapes.get(style, _shapes[&"leaf"])


static func path_motion(path: StringName) -> Vector3:
	match path:
		&"twine":
			return Vector3(0.115, 1.1, 0.63)
		&"fan":
			return Vector3(0.098, 2.7, 0.22)
		&"needle":
			return Vector3(0.022, 3.2, 0.24)
		&"loop":
			return Vector3(0.17, 1.28, 0.92)
		&"longwire":
			return Vector3(0.044, 1.02, 0.50)
	return Vector3(0.076, 1.62, 0.31)


static func tip_size(style: StringName) -> float:
	match style:
		&"thorn":
			return 1.72
		&"bloom":
			return 1.95
		&"rime":
			return 1.64
		&"glass":
			return 1.9
		&"sun":
			return 2.0
	return 1.62


static func _build(style: StringName) -> ImmediateMesh:
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _material)
	match style:
		&"thorn":
			_blade(mesh, Vector3.ZERO, Vector3(0.0, 0.28, 0.0), 0.037, 0.30, 0.07)
			for side: float in [-1.0, 1.0]:
				_blade(mesh, Vector3(0, 0.067, 0), Vector3(side * 0.118, 0.166, 0.022), 0.023, 0.36, -0.01)
				_blade(mesh, Vector3(0, 0.12, 0.005), Vector3(side * 0.084, 0.206, 0.03), 0.019, 0.29, 0.0)
		&"bloom":
			var blossom := Vector3(0, 0.11, 0)
			for index: int in range(5):
				var angle := TAU * index / 5.0
				var end := blossom + Vector3(cos(angle), 0.0, sin(angle)) * 0.124 + Vector3.UP * 0.10
				_blade(mesh, blossom, end, 0.056, 0.58, 0.035)
			_crystal(mesh, blossom, 0.047, 0.087, 0.25)
		&"rime":
			var snow := Vector3(0, 0.126, 0)
			for index: int in range(5):
				var axis := snow + Vector3(cos(TAU * index / 5.0), 0, sin(TAU * index / 5.0)) * 0.11
				_blade(mesh, snow, axis + Vector3.UP * 0.058, 0.026, 0.62, 0.012)
			_crystal(mesh, Vector3.ZERO, 0.037, 0.28, 0.51)
		&"glass":
			_crystal(mesh, Vector3.ZERO, 0.045, 0.31, 0.30)
			_crystal(mesh, Vector3(-0.068, 0.044, 0.015), 0.028, 0.19, 0.85)
			_crystal(mesh, Vector3(0.065, 0.068, -0.018), 0.031, 0.204, 0.04)
		&"sun":
			_blade(mesh, Vector3.ZERO, Vector3(0, 0.27, -0.025), 0.093, 0.66, 0.026)
			for side: float in [-1.0, 1.0]:
				_blade(mesh, Vector3(0, 0.066, 0), Vector3(side * 0.109, 0.185, 0.023), 0.044, 0.62, 0.01)
		_:
			_blade(mesh, Vector3.ZERO, Vector3(0.019, 0.249, -0.035), 0.059, 0.61, 0.025)
			_blade(mesh, Vector3(0, 0.044, 0.005), Vector3(-0.078, 0.166, 0.03), 0.033, 0.58, 0.017)
	mesh.surface_end()
	return mesh


static func _blade(mesh: ImmediateMesh, start: Vector3, end: Vector3, width: float, shoulder: float, fold: float) -> void:
	var direction := (end - start).normalized()
	var side := direction.cross(Vector3.FORWARD).normalized()
	if side.is_zero_approx():
		side = direction.cross(Vector3.LEFT).normalized()
	var center := start.lerp(end, shoulder)
	var vein := center + side.cross(direction) * fold
	var west := center - side * width
	var east := center + side * width
	_face(mesh, start, west, vein, 0.65, 0.72, 0.92)
	_face(mesh, west, end, vein, 0.72, 0.99, 0.92)
	_face(mesh, start, vein, east, 0.63, 0.93, 0.82)
	_face(mesh, east, vein, end, 0.82, 0.93, 0.99)


static func _crystal(mesh: ImmediateMesh, base: Vector3, width: float, length: float, yaw: float) -> void:
	var stem := base + Vector3.UP * length * 0.47
	var point := base + Vector3.UP * length
	for side: int in range(4):
		var a := TAU * side / 4.0 + yaw
		var b := a + TAU / 4.0
		var first := stem + Vector3(cos(a), 0.0, sin(a)) * width
		var second := stem + Vector3(cos(b), 0.0, sin(b)) * width
		var shade := 0.59 + side * 0.09
		_face(mesh, base, first, second, 0.68, shade, shade)
		_face(mesh, point, second, first, 1.0, shade, shade)


static func _face(mesh: ImmediateMesh, a: Vector3, b: Vector3, c: Vector3, first: float, second: float, third: float) -> void:
	mesh.surface_set_normal(Vector3.BACK)
	mesh.surface_set_color(Color(first, first, first))
	mesh.surface_add_vertex(a)
	mesh.surface_set_color(Color(second, second, second))
	mesh.surface_add_vertex(b)
	mesh.surface_set_color(Color(third, third, third))
	mesh.surface_add_vertex(c)
