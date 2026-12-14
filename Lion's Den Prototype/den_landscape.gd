extends Node3D

const STRATA := """
shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform vec4 base_ink : source_color = vec4(0.40, 0.35, 0.28, 1.0);
uniform vec4 shade_ink : source_color = vec4(0.23, 0.22, 0.18, 1.0);
uniform vec4 moss_ink : source_color = vec4(0.32, 0.38, 0.23, 1.0);
uniform bool floor_surface = false;
varying vec3 world_point;

uniform sampler2D ground_noise : filter_linear_mipmap, repeat_enable;

float texture_noise(vec3 p) {
	vec2 uv = vec2(p.x + p.y * 0.62, p.z - p.y * 0.81);
	return texture(ground_noise, uv * 0.065).r;
}

void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 p = world_point;
	float broad = texture_noise(p * 0.87);
	float middle = texture_noise(p * 3.1);
	float grain = texture_noise(p * 29.0);
	float layer = sin(p.y * 13.0 + broad * 1.4 + p.x * 0.23 + p.z * 0.14);
	float lightness = 0.22 + 0.57 * broad + 0.16 * middle + 0.11 * grain;
	vec3 color = mix(shade_ink.rgb, base_ink.rgb, lightness);
	if (floor_surface) {
		float edge = smoothstep(2.7, 9.2, abs(p.x) + 4.0 * broad);
		float forest_floor = smoothstep(2.3, 10.0, abs(p.z - 1.0) + 2.0 * middle);
		float ditch = smoothstep(0.8, 3.0, abs(p.z - 6.1 - (p.x - 9.0) * 0.15));
		float growth = clamp((edge + forest_floor) * 0.82 + broad * 0.53, 0.0, 1.0);
		growth *= 0.32 + 0.68 * ditch;
		color = mix(color, moss_ink.rgb * (0.57 + 0.49 * broad + 0.11 * grain), growth);
	} else {
		vec3 normal_world = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
		float upward = max(0.0, normal_world.y);
		float moss = smoothstep(0.44, 0.83, broad * 0.56 + upward * 0.48 + middle * 0.1);
		color *= 0.88 + 0.03 * layer + 0.12 * grain;
		color = mix(color, moss_ink.rgb * (0.49 + 0.56 * broad), moss * 0.80);
	}
	float den_depth = smoothstep(4.45, 6.85, -p.z) *
		(1.0 - smoothstep(1.0, 2.0, abs(p.x + 8.82))) *
		(1.0 - smoothstep(1.35, 2.8, p.y));
	float hollow_depth = smoothstep(9.75, 12.7, -p.z) *
		(1.0 - smoothstep(5.2, 6.4, abs(p.x))) *
		(1.0 - smoothstep(1.9, 3.25, p.y));
	color *= 1.0 - 0.57 * max(den_depth, 0.76 * hollow_depth);
	ALBEDO = color;
	ROUGHNESS = 0.94;
}
"""
const RIDGE_LIMIT := 5
const LIP := Color("#718055")
const DIRT := Color("#8a6a46")
const FROND_COLORS: Array[Color] = [Color("#304433"), Color("#48613d"), Color("#627b45"), Color("#405539")]
const CORRIDOR_TURNS: Array[Vector3] = [
	Vector3(1.38, 0, -8.86), Vector3(4.6, 0, -8.86), Vector3(10.1, 0, -8.35),
]

var _rock_material: ShaderMaterial
var _noise: NoiseTexture2D
var _rock_surface: SurfaceTool
var _foliage_surface: SurfaceTool
var _bark_surface: SurfaceTool
var _south_ridge: Node3D
var _rng := RandomNumberGenerator.new()
var _expansion := 0


func build() -> void:
	_rng.seed = 932135
	_noise = NoiseTexture2D.new()
	_noise.width = 128
	_noise.height = 128
	_noise.seamless = true
	var value_noise := FastNoiseLite.new()
	value_noise.seed = 39
	value_noise.frequency = 0.05
	_noise.noise = value_noise
	var strata := Shader.new()
	strata.code = STRATA
	_rock_material = _stone_material(strata, Color("#716650"), Color("#423d32"), LIP)
	var soil := _stone_material(strata, Color("#a88a60"), DIRT, Color("#386338"))
	soil.set_shader_parameter("floor_surface", true)
	var slab := BoxMesh.new()
	slab.size = Vector3(84, 0.5, 72)
	_place_mesh(self, slab, soil, Vector3(0, -0.25, 4))
	_block(self, Vector3(0, -0.25, 4), slab.size)

	_rock_surface = _begin_mesh()
	_build_lions_hollow()
	_build_keeper_hollow()
	_build_ridges()
	_commit_mesh(self, _rock_surface, _rock_material, "Sandstone Outcrops")
	_rock_surface = null
	_build_dynamic_rim()
	_landscape_plants()


func _build_lions_hollow() -> void:
	# The lower rocks form an open mouth, with the roof starting above the walkable floor.
	for side: float in [-1.0, 1.0]:
		var x := -8.82 + side * 1.91
		for z: float in [-5.09, -6.65, -7.94]:
			_rock(_rock_surface, Vector3(x, 0.93, z), Vector3(0.94, 1.65, 1.20), side * z)
		_rock(_rock_surface, Vector3(x - side * 0.35, 1.44, -4.96), Vector3(0.91, 1.74, 0.8), side * 0.6)
		_rock(_rock_surface, Vector3(x - side * 0.15, 2.24, -5.48), Vector3(1.04, 0.91, 1.03), -side)
		_block(self, Vector3(x, 1.01, -6.42), Vector3(0.86, 2.02, 3.51))
		_block(self, Vector3(x + side * 0.26, 0.88, -4.8), Vector3(1.90, 1.75, 0.63))
	for z: float in [-5.58, -6.82, -8.02]:
		_rock(_rock_surface, Vector3(-8.89, 2.90, z), Vector3(2.83, 0.78, 1.56), z)
		_rock(_rock_surface, Vector3(-9.60, 3.72, z - 0.5), Vector3(2.20, 0.90, 1.50), z * 1.7)
	_rock(_rock_surface, Vector3(-8.93, 2.54, -4.79), Vector3(2.19, 0.63, 0.86), -0.18)
	for x: float in [-10.25, -8.62, -7.15]:
		_rock(_rock_surface, Vector3(x, 1.14, -8.36), Vector3(1.16, 1.65, 0.82), x)
	_block(self, Vector3(-8.82, 1.27, -8.33), Vector3(4.60, 2.54, 0.74))
	_block(self, Vector3(-8.82, 2.90, -6.43), Vector3(4.30, 0.85, 3.95))


func _build_keeper_hollow() -> void:
	for segment: Vector3 in CORRIDOR_TURNS:
		_rock(_rock_surface, segment + Vector3(0.0, 1.42, -0.39), Vector3(2.67, 1.95, 0.84), segment.x)
		_rock(_rock_surface, segment + Vector3(0.4, 3.04, -0.56), Vector3(3.1, 0.88, 1.18), segment.z)
	_rock(_rock_surface, Vector3(-6.93, 1.39, -9.27), Vector3(3.13, 1.78, 0.97), 1.15)
	_rock(_rock_surface, Vector3(-4.61, 1.19, -9.27), Vector3(1.05, 1.59, 0.75), 0.53)
	_rock(_rock_surface, Vector3(-2.51, 2.99, -9.32), Vector3(2.06, 0.92, 1.09), 0.15)
	_block(self, Vector3(-7.875, 1.45, -9.14), Vector3(8.25, 2.9, 0.69))
	# Match the room-side rock at the peephole without moving the clearing-side face.
	_block(self, Vector3(5.375, 1.45, -9.37), Vector3(13.25, 2.9, 1.15))
	_block(self, Vector3(-2.5, 2.94, -9.15), Vector3(2.5, 1.20, 0.85))
	for side: float in [-1.0, 1.0]:
		for z: float in [-10.63, -13.24, -15.90, -18.0]:
			_rock(_rock_surface, Vector3(side * 6.45, 1.36, z), Vector3(1.06, 2.23, 2.04), side * z)
		_block(self, Vector3(side * 6.25, 1.54, -13.6), Vector3(0.71, 3.08, 9.25))
	for x: float in [-5.02, -2.53, 0.12, 2.72, 5.34]:
		_rock(_rock_surface, Vector3(x, 1.46, -18.22), Vector3(1.60, 2.10, 1.01), x)
		_rock(_rock_surface, Vector3(x, 3.62, -16.25), Vector3(2.05, 0.91, 2.95), x)
		_rock(_rock_surface, Vector3(x, 3.97, -11.58), Vector3(2.10, 0.89, 3.12), x * 2.0)
	_block(self, Vector3(0, 1.50, -18.18), Vector3(12.24, 3.0, 0.65))
	_block(self, Vector3(0, 3.55, -13.55), Vector3(12.7, 0.66, 9.06))


func _build_ridges() -> void:
	for z: float in [-7.62, -4.40, -0.91, 2.45, 5.77, 8.99, 12.28, 15.44, 18.58, 22.52]:
		_rock(_rock_surface, Vector3(-12.56, 0.77, z), Vector3(1.08, _rng.randf_range(1.31, 2.4), 2.16), z * 0.8)
	_block(self, Vector3(-12.62, 1.09, 7.65), Vector3(0.74, 2.18, 33.5))
	for z: float in [-8.05, -5.09, -1.87, 1.15, 3.5, 10.34, 13.65, 17.02, 20.73, 23.24]:
		_rock(_rock_surface, Vector3(12.56, 0.72, z), Vector3(1.13, _rng.randf_range(1.18, 2.18), 2.19), z * 0.9)
	_block(self, Vector3(12.58, 1.13, -2.49), Vector3(0.77, 2.26, 13.70))
	_block(self, Vector3(12.58, 1.13, 16.58), Vector3(0.77, 2.26, 14.83))
	# This layer stops the player following the truck while leaving a clear camera and enemy lane.
	_block(self, Vector3(12.77, 1.32, 6.78), Vector3(0.25, 2.64, 5.39), 16)
	for i: int in range(12):
		var x := -26.0 + 4.9 * i
		_rock(_rock_surface, Vector3(x, -0.14, 27.8), Vector3(3.7, _rng.randf_range(3.4, 6.8), 2.95), x)
		_rock(_rock_surface, Vector3(x, 0.65, -23.0), Vector3(3.7, _rng.randf_range(3.7, 6.1), 3.08), -x)


func _build_dynamic_rim() -> void:
	_south_ridge = Node3D.new()
	_south_ridge.name = "Expanding Jungle Trail"
	add_child(_south_ridge)
	var surface := _begin_mesh()
	for i: int in range(10):
		var x := -12.57 + float(i) * 2.8
		var depth := 10.6 + 0.64 * sin(i * 1.23) + _rng.randf_range(-0.32, 0.34)
		_rock(surface, Vector3(x, 0.51, depth), Vector3(2.10, _rng.randf_range(0.99, 1.84), 1.22), i * 0.81)
		_rock(surface, Vector3(x + 0.29, 0.28, depth + 1.34), Vector3(1.56, 0.98, 0.86), i * 0.57)
	_block(_south_ridge, Vector3(0, 0.85, 10.69), Vector3(25.0, 1.7, 0.85))
	_commit_mesh(_south_ridge, surface, _rock_material, "Trail Ridge")
	var flora := _begin_mesh()
	for i: int in range(42):
		var x := _rng.randf_range(-12.0, 12.0)
		var z := _rng.randf_range(9.80, 12.10)
		var at := Vector3(x, _rng.randf_range(0.0, 0.36), z)
		_tuft(flora, at, _rng.randf_range(0.28, 0.71), i)
	_commit_mesh(_south_ridge, flora, _plant_material(), "Trail Grass", false)


func extend_trail(round_number: int) -> bool:
	var next := clampi(round_number - 1, 0, RIDGE_LIMIT)
	if next == _expansion:
		return false
	_expansion = next
	_south_ridge.position.z = _expansion * 2.42
	return true


func _landscape_plants() -> void:
	_bark_surface = _begin_mesh()
	_foliage_surface = _begin_mesh()
	var forest: Array[Vector3] = [
		Vector3(-13.4, 0, -7.1), Vector3(-14, 0, 0.7), Vector3(-14.9, 0, 6.4),
		Vector3(-14, 0, 13.8), Vector3(-15.4, 0, 20.9), Vector3(-17.5, 0, -11.7),
		Vector3(-13.1, 0, -17.9), Vector3(-7.2, 0, -21.5), Vector3(0.4, 0, -22.3),
		Vector3(8, 0, -20.9), Vector3(9.2, 0, -15.5), Vector3(14.18, 0, -9.6),
		Vector3(15.9, 0, -2.5), Vector3(16.3, 0, 2.83), Vector3(16.1, 0, 10.6),
		Vector3(13.9, 0, 17.4), Vector3(15.3, 0, 23.6), Vector3(6.1, 0, 25.6),
		Vector3(-1.2, 0, 25.4), Vector3(-8.3, 0, 25.8),
	]
	for i in range(17):
		forest.append(Vector3(i * 1.75 - 14, 0, -19 - i % 4))
	for i: int in range(forest.size()):
		_tree(forest[i], _rng.randf_range(5.5, 8.4), i)
	for i in range(180):
		var side := 1 if i % 2 else -1
		var edge := Vector3(side * _rng.randf_range(8.8, 11.8), 0, _rng.randf_range(-4, 10))
		if side == 1 and edge.z > 4 and edge.z < 9:
			continue
		_tuft(_foliage_surface, edge, _rng.randf_range(0.3, 1.04), i)
	for i: int in range(82):
		var at: Vector3
		if i < 28:
			at = Vector3(_rng.randf_range(-12.06, -10.63), 0.0, _rng.randf_range(-3.55, 23.0))
		elif i < 60:
			at = Vector3(_rng.randf_range(10.79, 12.14), 0.0, _rng.randf_range(-8.2, 22.3))
			if at.z > 4.3 and at.z < 9.1:
				continue
		else:
			at = Vector3(_rng.randf_range(-4.0, 10.7), 0.0, _rng.randf_range(-8.4, -6.8))
			if at.x > -4.0 and at.x < -1.18:
				continue
		_tuft(_foliage_surface, at, _rng.randf_range(0.21, 0.64), i)
	for i: int in range(24):
		var x := _rng.randf_range(-11.47, -6.51)
		var peak := _rng.randf_range(2.77, 3.69)
		_tuft(_foliage_surface, Vector3(x, peak, -5.16 - _rng.randf_range(0.0, 1.0)), 0.38, i)
	for i: int in range(10):
		_vine(Vector3(-8.8 + (float(i) - 4.5) * 0.49, 2.77 + 0.2 * sin(i), -4.24 - 0.18 * cos(i)), _rng.randf_range(0.27, 0.97), i)
	for i: int in range(7):
		_vine(Vector3(-3.9 + float(i) * 0.49, 2.77 + 0.14 * cos(i), -8.66), _rng.randf_range(0.38, 0.89), i)
	_commit_mesh(self, _bark_surface, _plant_material(), "Trees and Roots")
	_commit_mesh(self, _foliage_surface, _plant_material(), "Leaves Ferns and Creepers", false)
	_bark_surface = null
	_foliage_surface = null


func _tree(base: Vector3, height: float, index: int) -> void:
	var ink := Color("#564b36").lerp(Color("#494e39"), _rng.randf())
	var crown := base + Vector3(_rng.randf_range(-1.0, 1.0), height, _rng.randf_range(-0.82, 0.82))
	var fork := base.lerp(crown, 0.62)
	var radius := _rng.randf_range(0.25, 0.46)
	_branch(base - Vector3.UP * 0.12, fork, radius, radius * 0.48, ink)
	_branch(fork, crown, radius * 0.48, radius * 0.11, ink)
	for i: int in range(4):
		var angle := i * TAU * 0.25 + float(index) * 0.87
		var side := Vector3(cos(angle), 0.0, sin(angle))
		_branch(base + Vector3.UP * 0.76, base + side * radius * 3.7, radius * 0.56, 0.031, ink)
		var stem := crown + side * _rng.randf_range(1.59, 2.86) - Vector3.UP * _rng.randf_range(0.40, 1.3)
		_branch(fork + Vector3.UP * (i * 0.30), stem, radius * 0.43, 0.035, ink)
		var leaf := FROND_COLORS[(i + index) % FROND_COLORS.size()]
		_rock(_foliage_surface, stem + Vector3.UP * 0.23, Vector3(1.92, _rng.randf_range(0.71, 1.45), 1.62), angle, leaf)
	_rock(_foliage_surface, crown, Vector3(1.93, 1.31, 1.83), index, FROND_COLORS[index % FROND_COLORS.size()])


func _branch(start: Vector3, finish: Vector3, radius: float, tip: float, ink: Color) -> void:
	var axis := (finish - start).normalized()
	var side := axis.cross(Vector3.RIGHT).normalized()
	var up := axis.cross(side)
	for i: int in range(6):
		var a := i * TAU / 6.0
		var b := (i + 1) * TAU / 6.0
		var left := side * cos(a) + up * sin(a)
		var right := side * cos(b) + up * sin(b)
		var tone := ink.lightened(0.055 * sin(i * 2.4))
		var point := start + left * radius
		var next := start + right * radius
		var end := finish + left * tip
		var end_next := finish + right * tip
		_triangle(_bark_surface, point, next, end, tone)
		_triangle(_bark_surface, next, end_next, end, tone)


func _vine(root: Vector3, length: float, seed: int) -> void:
	var last := root
	for i: int in range(1, 7):
		var t := float(i) / 6.0
		var point := root + Vector3(sin(t * 7.0 + seed) * t * 0.13, -length * t, t * 0.10)
		_branch(last, point, 0.014, 0.011, Color("#4b5b37"))
		var flank := -1.0 if i % 2 == 0 else 1.0
		_blade(_foliage_surface, point, point + Vector3(flank * 0.18, -0.09, 0.05), 0.051, FROND_COLORS[seed % 4])
		last = point


func _tuft(surface: SurfaceTool, origin: Vector3, height: float, seed: int) -> void:
	for i: int in range(7):
		var angle := 2.40 * i + float(seed) * 0.66
		var vertical := _rng.randf_range(0.59, 1.29)
		var scale := _rng.randf_range(0.3, 0.91) * height
		var tip := origin + Vector3(cos(angle) * scale, height * vertical, sin(angle) * scale)
		var leaf := FROND_COLORS[(i + seed) % 4].lightened(_rng.randf_range(0.015, 0.13))
		_blade(surface, origin, tip, height * _rng.randf_range(0.044, 0.107), leaf)


func _blade(surface: SurfaceTool, origin: Vector3, tip: Vector3, width: float, leaf: Color) -> void:
	var spread := (tip - origin).cross(Vector3.UP).normalized() * width
	var middle := origin.lerp(tip, 0.62)
	var fold := middle + Vector3.UP * width * 0.68
	_triangle(surface, origin, middle + spread, fold, leaf)
	_triangle(surface, fold, middle + spread, tip, leaf)
	_triangle(surface, origin, fold, middle - spread, leaf.darkened(0.18))
	_triangle(surface, fold, tip, middle - spread, leaf.darkened(0.18))


func _rock(surface: SurfaceTool, center: Vector3, radius: Vector3, twist: float, ink := Color.WHITE) -> void:
	const SIDES := 8
	var levels: Array[PackedVector3Array] = []
	for ring: int in range(4):
		var y: float = [-0.86, -0.31, 0.44, 0.84][ring]
		var spread: float = [0.64, 1.0, 0.97, 0.68][ring]
		var points := PackedVector3Array()
		for side: int in range(SIDES):
			var angle := twist + (side + 0.30 * (ring % 2)) * TAU / SIDES
			var chip := _rng.randf_range(0.78, 1.14)
			var drift := _rng.randf_range(-0.12, 0.12)
			var shape := Vector3(cos(angle) * spread * chip, y + drift, sin(angle) * spread * chip)
			points.append(center + radius * shape)
		levels.append(points)
	for i: int in range(SIDES):
		var next := (i + 1) % SIDES
		for ring: int in range(3):
			var l := levels[ring][i]
			var r := levels[ring][next]
			var top := levels[ring + 1][i]
			var corner := levels[ring + 1][next]
			_triangle(surface, l, r, top, ink)
			_triangle(surface, r, corner, top, ink)
		_triangle(surface, center + Vector3.UP * radius.y, levels[3][i], levels[3][next], ink)
		_triangle(surface, center - Vector3.UP * radius.y, levels[0][next], levels[0][i], ink)


func _triangle(surface: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ink: Color) -> void:
	surface.set_normal((c - a).cross(b - a).normalized())
	surface.set_color(ink)
	surface.add_vertex(a)
	surface.add_vertex(b)
	surface.add_vertex(c)


func _begin_mesh() -> SurfaceTool:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	return surface


func _commit_mesh(parent: Node3D, surface: SurfaceTool, material: Material, title: String, shadows := true) -> void:
	var instance := _place_mesh(parent, surface.commit(), material, Vector3.ZERO)
	instance.name = title
	if not shadows:
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _place_mesh(parent: Node3D, mesh: Mesh, material: Material, at: Vector3) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	parent.add_child(instance)
	return instance


func _block(parent: Node3D, at: Vector3, size: Vector3, layer := 1) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var body := StaticBody3D.new()
	body.collision_layer = layer
	body.position = at
	var collision := CollisionShape3D.new()
	collision.shape = shape
	parent.add_child(body)
	body.add_child(collision)


func _stone_material(shader: Shader, ink: Color, shade: Color, moss: Color) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("ground_noise", _noise)
	material.set_shader_parameter("base_ink", ink)
	material.set_shader_parameter("shade_ink", shade)
	material.set_shader_parameter("moss_ink", moss)
	return material


func _plant_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 0.93
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material
