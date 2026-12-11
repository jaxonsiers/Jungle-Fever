extends Node3D

const CINCH := 0.60
const YANK := 0.88
const DIRT_TIME := 0.68
const DUST_TIME := 0.61
const CLOD_SHADER := """
shader_type spatial;
render_mode unshaded, shadows_disabled;

uniform float age = 0.0;
varying vec3 soil_color;

void vertex() {
	float elapsed = age - mix(0.60, 0.88, COLOR.a);
	float duration = mix(0.47, 0.66, fract(abs(UV.x * 3.41 + UV.y * 8.17)));
	float t = clamp(elapsed / duration, 0.0, 1.0);
	float visible_scale = step(0.0, elapsed) * (1.0 - smoothstep(0.72, 1.0, t));
	float spin = t * (UV.x * 7.0 + UV.y * 2.0);
	mat2 turn = mat2(vec2(cos(spin), sin(spin)), vec2(-sin(spin), cos(spin)));
	VERTEX.xy = turn * VERTEX.xy * visible_scale;
	VERTEX.z *= visible_scale;
	NORMAL.xy = turn * NORMAL.xy;
	VERTEX.xz += UV * (0.085 + t * UV2.x);
	VERTEX.y += 4.0 * UV2.y * t * (1.0 - t) - 0.04 * t;
	soil_color = COLOR.rgb;
}

void fragment() {
	float shade = 0.59 + 0.43 * max(0.0, dot(normalize(NORMAL), normalize(vec3(0.36, 0.62, 0.69))));
	ALBEDO = soil_color * shade;
}
"""
const DUST_SHADER := """
shader_type spatial;
render_mode skip_vertex_transform, unshaded, cull_disabled, shadows_disabled;

uniform float age = 0.0;
varying vec2 drift_uv;
varying float opacity;

void vertex() {
	float elapsed = age - mix(0.60, 0.88, COLOR.a);
	float t = clamp(elapsed / 0.61, 0.0, 1.0);
	float drift = t * (2.0 - t);
	float strength = mix(0.50, 1.0, COLOR.a);
	float distance = mix(0.13, 0.68 * strength, drift);
	vec3 at = vec3(UV2.x * distance, mix(0.09, 0.24, drift), UV2.y * distance);
	float size = mix(0.40, 0.82 + 0.56 * strength, drift);
	VERTEX = (MODELVIEW_MATRIX * vec4(at, 1.0)).xyz + vec3(VERTEX.xy * size, 0.0);
	drift_uv = UV;
	opacity = step(0.0, elapsed) * 0.42 * strength * (1.0 - drift);
}

void fragment() {
	vec2 ellipse = (drift_uv - vec2(0.5)) * 2.0;
	float wisps = 0.13 * sin(19.0 * drift_uv.x + 4.0 * drift_uv.y);
	float feather = 1.0 - smoothstep(0.02, 0.94, length(ellipse) + wisps);
	ALBEDO = vec3(0.49, 0.32, 0.16);
	ALPHA = feather * feather * opacity;
}
"""

static var _crack_mesh: ImmediateMesh
static var _clod_mesh: ArrayMesh
static var _dust_mesh: ArrayMesh
static var _clod_shader: Shader
static var _dust_shader: Shader

var _cracks: MeshInstance3D
var _clods: MeshInstance3D
var _dust: MeshInstance3D
var _soil_material: ShaderMaterial
var _dust_material: ShaderMaterial


static func warm_cache() -> void:
	if _crack_mesh != null:
		return
	_crack_mesh = _make_cracks()
	_clod_mesh = _make_clods()
	_dust_mesh = _make_dust()
	_clod_shader = Shader.new()
	_clod_shader.code = CLOD_SHADER
	_dust_shader = Shader.new()
	_dust_shader.code = DUST_SHADER


func _ready() -> void:
	warm_cache()
	_cracks = _make_instance(_crack_mesh)
	_cracks.position.y = -0.006
	_clods = _make_instance(_clod_mesh)
	_clods.custom_aabb = AABB(Vector3(-1.3, -0.25, -1.3), Vector3(2.6, 1.05, 2.6))
	_soil_material = ShaderMaterial.new()
	_soil_material.shader = _clod_shader
	_clods.material_override = _soil_material
	_dust = _make_instance(_dust_mesh)
	_dust.custom_aabb = AABB(Vector3(-1.3, -0.35, -1.3), Vector3(2.6, 1.0, 2.6))
	_dust_material = ShaderMaterial.new()
	_dust_material.shader = _dust_shader
	_dust.material_override = _dust_material
	hide()


func update_burst(age: float, settle: float) -> void:
	if age < CINCH:
		hide()
		return
	show()
	var spread := lerpf(0.35, 1.0, smoothstep(CINCH, YANK + 0.14, age)) * (1.0 - 0.91 * settle)
	_cracks.scale = Vector3(spread, 1.0, spread)
	_clods.visible = age < YANK + DIRT_TIME
	_dust.visible = age < YANK + DUST_TIME
	if _clods.visible:
		_soil_material.set_shader_parameter("age", age)
	if _dust.visible:
		_dust_material.set_shader_parameter("age", age)


func _make_instance(mesh: Mesh) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)
	return instance


static func _make_clods() -> ArrayMesh:
	var seed := SphereMesh.new()
	seed.radial_segments = 6
	seed.rings = 3
	var sphere := seed.get_mesh_arrays()
	var template: PackedVector3Array = sphere[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = sphere[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = sphere[Mesh.ARRAY_INDEX]
	var vertices := PackedVector3Array()
	var normal_array := PackedVector3Array()
	var directions := PackedVector2Array()
	var trajectories := PackedVector2Array()
	var colors := PackedColorArray()
	var faces := PackedInt32Array()
	var rng := RandomNumberGenerator.new()
	for wave: int in range(2):
		var count := 6 if wave == 0 else 12
		var strength := 0.5 if wave == 0 else 1.0
		rng.seed = 742 + count
		for i: int in range(count):
			var angle := TAU * i / count + rng.randf_range(-0.21, 0.21)
			var direction := Vector2(cos(angle), sin(angle))
			var size := rng.randf_range(0.044, 0.108)
			var tint := Color("#7d5b3b").lerp(Color("#ba965c"), rng.randf())
			tint.a = float(wave)
			var path := Vector2(rng.randf_range(0.40, 0.97), rng.randf_range(0.18, 0.46)) * strength
			var base := vertices.size()
			for j: int in range(template.size()):
				var jag := 0.81 + 0.19 * sin(template[j].x * 22.0 + template[j].y * 15.0 + i)
				vertices.append(template[j] * Vector3(size, size * 0.72, size * 0.83) * jag)
				normal_array.append(normals[j])
				directions.append(direction)
				trajectories.append(path)
				colors.append(tint)
			for index: int in indices:
				faces.append(base + index)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normal_array
	arrays[Mesh.ARRAY_TEX_UV] = directions
	arrays[Mesh.ARRAY_TEX_UV2] = trajectories
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = faces
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func _make_dust() -> ArrayMesh:
	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	var directions := PackedVector2Array()
	var colors := PackedColorArray()
	for wave: int in range(2):
		for i: int in range(3):
			var angle := TAU * i / 3.0 + 0.41 + wave * 0.28
			var drift := Vector2(cos(angle), sin(angle))
			for uv: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
				var corner := (uv - Vector2(0.5, 0.5)) * Vector2(0.65, 0.31)
				vertices.append(Vector3(corner.x, corner.y, 0.0))
				uvs.append(uv)
				directions.append(drift)
				colors.append(Color(1.0, 1.0, 1.0, float(wave)))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = directions
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func _make_cracks() -> ImmediateMesh:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, material)
	for i: int in range(7):
		var angle := TAU * i / 7.0
		var direction := Vector3(cos(angle), 0, sin(angle))
		var sideways := direction.cross(Vector3.UP)
		var a := direction * 0.035
		var b := direction * (0.18 + 0.019 * (i % 3)) + sideways * (0.031 if i % 2 == 0 else -0.037)
		var tip := direction * (0.39 + 0.04 * (i % 4)) - sideways * 0.025
		_crack_strip(mesh, a, b, 0.027, 0.015)
		_crack_strip(mesh, b, tip, 0.015, 0.001)
		_crack_strip(mesh, b, tip.lerp(b, 0.38) + sideways * 0.094, 0.008, 0.001)
	mesh.surface_end()
	return mesh


static func _crack_strip(mesh: ImmediateMesh, a: Vector3, b: Vector3, start_width: float, end_width: float) -> void:
	var side := (b - a).cross(Vector3.UP).normalized()
	for point: Vector3 in [a - side * start_width, a + side * start_width, b - side * end_width,
		a + side * start_width, b + side * end_width, b - side * end_width]:
		mesh.surface_set_color(Color("#5b432e") if point.distance_to(a) < 0.05 else Color("#886645"))
		mesh.surface_add_vertex(point)
