extends MeshInstance3D

static var _shadow: QuadMesh
static var _shader: ShaderMaterial


func _init(extent: Vector2) -> void:
	_prepare_resources()
	mesh = _shadow
	material_override = _shader
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	position.y = 0.024
	rotation.x = -PI * 0.5
	scale = Vector3(extent.x, extent.y, 1.0)


static func _prepare_resources() -> void:
	if _shadow != null:
		return
	_shadow = QuadMesh.new()
	_shadow.size = Vector2.ONE
	var source := Shader.new()
	source.code = """
shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled, cull_disabled;
varying float elevated;

void vertex() {
	elevated = MODEL_MATRIX[3].y;
}

void fragment() {
	float edge = length((UV - vec2(0.5)) * 2.0);
	ALBEDO = vec3(0.072, 0.081, 0.060);
	ALPHA = (1.0 - smoothstep(0.21, 1.0, edge)) * 0.31;
	ALPHA *= (1.0 - smoothstep(0.11, 0.27, abs(elevated)));
}
"""
	_shader = ShaderMaterial.new()
	_shader.shader = source
