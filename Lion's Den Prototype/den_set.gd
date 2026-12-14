extends Node3D

const Art = preload("res://den_art.gd")
const Landscape = preload("res://den_landscape.gd")
const Cast = preload("res://den_cast.gd")
const Lion = preload("res://den_lion.gd")
const Poacher = preload("res://den_poacher.gd")
const RoundBook = preload("res://den_rounds.gd")
const STONE := Color("#6d6c54")
const WOOD := Color("#795739")
const GOLD := Color("#ffe0a2")
const LEAF := Color("#9fe8a1")
const SHELTER_LATCH := Vector3(-8.82, 0, -3.92)
const LEVER_SPOT := Vector3(-6.95, 0, -4.10)
const PEEPHOLE_SPOT := Vector3(1.60, 1.52, -10.13)
const WORKBENCH_SPOT := Vector3(4.42, 0, -12.10)
const MAX_BACKUPS := RoundBook.MAX_ACTIVE
const BACKUP_SPOTS: Array[Vector3] = [
	Vector3(12.83, 0, 5.08), Vector3(12.77, 0, 8.13), Vector3(13.65, 0, 5.35),
	Vector3(13.78, 0, 7.88), Vector3(12.98, 0, 6.68),
	Vector3(14.82, 0, 5.56), Vector3(14.97, 0, 7.70), Vector3(14.80, 0, 6.65),
]

static var _headlight_shader: Shader

var lions: Array[Lion] = []
var bowls: Array[MeshInstance3D] = []
var bowl_markers: Array[Label3D] = []
var dirt: Node3D
var bags: Node3D
var bag_marker: Label3D
var peephole: Label3D
var cupboard: Label3D
var target: Area3D
var target_marker: Label3D
var rusty_gun: Node3D
var lookout: Camera3D
var truck: Node3D
var poachers: Array[Poacher] = []
var backups: Array[Poacher] = []
var _backup_pool: Array[Poacher] = []
var scrap: MeshInstance3D
var lever_marker: Label3D
var shelter_closed := false
var shelter_ready := false
var _gate := Node3D.new()
var _landscape: Landscape
var bench_marker: Label3D
var _shelter_motion: Tween


func _ready() -> void:
	light_scene(self)
	_terrain()
	_feeding_area()
	_keeper_room()
	_arrival_props()
	_warm_backup_pool()


static func light_scene(root: Node3D) -> void:
	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color("#408eac")
	sky_material.sky_horizon_color = Color("#d9caa0")
	sky_material.ground_bottom_color = Color("#42483a")
	sky_material.ground_horizon_color = Color("#d9caa0")
	var sky := Sky.new()
	sky.sky_material = sky_material
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#c7d8d2")
	environment.ambient_light_energy = 0.69
	environment.fog_enabled = true
	environment.fog_light_color = Color("#75a895")
	environment.fog_density = 0.004
	var world_environment := WorldEnvironment.new()
	world_environment.environment = environment
	root.add_child(world_environment)

	var sunlight := DirectionalLight3D.new()
	sunlight.rotation_degrees = Vector3(-39, 17, 0)
	sunlight.light_color = Color("#ffe3bc")
	sunlight.light_energy = 0.96
	sunlight.shadow_enabled = true
	sunlight.shadow_bias = 0.14
	sunlight.shadow_normal_bias = 1.8
	sunlight.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sunlight.directional_shadow_max_distance = 23.0
	root.add_child(sunlight)


func _terrain() -> void:
	_landscape = Landscape.new()
	_landscape.name = "Jungle Hollow"
	add_child(_landscape)
	_landscape.build()


func extend_trail(round_number: int) -> bool:
	return _landscape.extend_trail(round_number)


func _feeding_area() -> void:
	for index: int in range(Cast.LIONS.size()):
		var x := float(index - 1) * 4.4
		var lion := Lion.new()
		lion.model = Cast.LIONS[index]
		lion.size = [1.13, 0.98, 0.62][index]
		lion.position = Vector3(x, 0.0, -5.15)
		lion.rotation.y = PI
		add_child(lion)
		lions.append(lion)
		var bowl := Art.cylinder(self, Vector3(x, 0.068, -3.38), 0.39, 0.13, Color("#655b49"), 0.46)
		bowl.rotation.y = index * 0.86
		Art.cylinder(self, bowl.position + Vector3.UP * 0.069, 0.34, 0.017, Color("#857761"))
		bowls.append(bowl)
		bowl_markers.append(Art.marker(self, bowl.position + Vector3.UP * 0.78, "•", GOLD))
	_build_shelter()
	dirt = Node3D.new()
	dirt.position = Vector3(0.75, 0.14, -4.40)
	add_child(dirt)
	Art.ball(dirt, Vector3.ZERO, Vector3(0.35, 0.19, 0.29), Color("#5d4026"))
	Art.ball(dirt, Vector3(0.08, 0.075, 0), Vector3(0.18, 0.15, 0.18), Color("#5d4026"))
	dirt.hide()


func _build_shelter() -> void:
	var bark := Color("#514533")
	var cut_wood := Color("#84674a")
	_gate.position = Vector3(-8.82, 1.97, -4.67)
	add_child(_gate)
	var barrier := Art.box(_gate, Vector3(0, 0.67, 0), Vector3(2.26, 1.34, 0.26), bark, true)
	barrier.hide()
	for i: int in range(4):
		var end := Vector3(1.19, 0.24 + i * 0.32, sin(i * 2.4) * 0.08)
		Art.segment(_gate, Vector3(-1.19, end.y + cos(i * 2.3) * 0.12, 0), end, 0.12, bark.lightened(i * 0.045))
		Art.segment(_gate, end + Vector3(-0.09, 0.0, 0.01), end, 0.104, cut_wood)
	Art.segment(_gate, Vector3(-0.73, 0.04, 0.11), Vector3(-0.53, 1.15, 0.090), 0.029, cut_wood)
	Art.segment(_gate, Vector3(0.68, 0.04, 0.11), Vector3(0.54, 1.23, 0.081), 0.029, cut_wood)
	var post := Art.cylinder(self, LEVER_SPOT + Vector3.UP * 0.35, 0.15, 0.70, bark, 0.105)
	post.rotation.z = 0.11
	Art.segment(self, LEVER_SPOT + Vector3.UP * 0.55, LEVER_SPOT + Vector3(-0.19, 0.93, 0.04), 0.042, cut_wood)
	lever_marker = Art.marker(self, LEVER_SPOT + Vector3.UP * 1.21, "Den latch", GOLD)
	lever_marker.hide()


func secure_shelter() -> void:
	shelter_closed = true
	lever_marker.hide()
	_shelter_motion = create_tween().set_parallel().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	var latest := 0.0
	for i: int in range(2):
		var lion := lions[i]
		lion.stop_meal()
		var route := _shelter_route(lion.position, i)
		var distance := route.get_baked_length()
		var delay := i * 0.18
		var duration := distance / 2.69
		var follow := func(progress: float) -> void:
			lion.position = route.sample_baked(progress, true)
		_shelter_motion.tween_method(follow, 0.0, distance, duration).set_delay(delay) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		latest = maxf(latest, delay + duration)
	_shelter_motion.tween_property(_gate, "position:y", 0.0, 0.34).set_delay(latest)
	_shelter_motion.chain().tween_callback(func() -> void: shelter_ready = true)


func _shelter_route(start: Vector3, lion_index: int) -> Curve3D:
	var lane := -2.76 + lion_index * 0.37
	var entry := -8.82 + (lion_index - 0.5) * 0.64
	var final_x := -9.85 + lion_index * 1.94
	var route := Curve3D.new()
	route.bake_interval = 0.07
	route.add_point(start, Vector3.ZERO, Vector3(-0.36, 0, 0.46))
	route.add_point(
		Vector3(start.x - 0.86, 0, lane), Vector3(0.41, 0, -0.24), Vector3(-0.54, 0, 0.0)
	)
	route.add_point(
		Vector3(entry + 0.74, 0, lane), Vector3(0.95, 0, 0), Vector3(-0.37, 0, 0)
	)
	route.add_point(
		Vector3(entry, 0, lane - 0.75), Vector3(0, 0, 0.44), Vector3(0, 0, -0.74)
	)
	route.add_point(
		Vector3(entry, 0, -5.67), Vector3(0, 0, 0.52), Vector3((final_x - entry) * 0.28, 0, -0.32)
	)
	route.add_point(Vector3(final_x, 0, -6.73), Vector3((entry - final_x) * 0.47, 0, 0.24))
	return route


func reset_shelter() -> void:
	if _shelter_motion != null and _shelter_motion.is_valid():
		_shelter_motion.kill()
	shelter_closed = false
	shelter_ready = false
	_gate.position.y = 1.97
	for i: int in range(2):
		lions[i].position = Vector3((i - 1) * 4.4, 0, -5.15)
		lions[i].rotation.y = PI
		lions[i].reset_motion()
	lever_marker.show()


func _keeper_room() -> void:
	_build_workbench()
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(-3.12, 2.18, -13.62)
	lamp.light_energy = 2.6
	lamp.light_color = Color("#ffd49c")
	lamp.omni_range = 7.4
	lamp.omni_attenuation = 1.45
	add_child(lamp)
	Art.cylinder(self, lamp.position - Vector3.UP * 0.12, 0.11, 0.19, Color("#8e744e"))
	Art.ball(self, lamp.position, Vector3(0.18, 0.21, 0.18), Color("#ffc77b"))
	bags = Node3D.new()
	bags.position = Vector3(-4.6, 0.74, -11.5)
	add_child(bags)
	Art.cylinder(self, Vector3(-4.82, 0.34, -11.51), 0.59, 0.66, WOOD, 0.49)
	Art.box(bags, Vector3.ZERO, Vector3(0.32, 0.15, 0.43), Color("#a8be94"))
	Art.box(bags, Vector3(0.04, 0.12, -0.03), Vector3(0.29, 0.14, 0.40), Color("#cbd9a5"))
	bag_marker = Art.marker(self, bags.position + Vector3.UP * 0.63, "Cleanup bags", GOLD)
	bag_marker.hide()

	_build_peephole()

	var chest := Art.box(self, Vector3(4.74, 0.53, -15.54), Vector3(1.70, 1.06, 1.13), WOOD, true)
	for x: float in [4.21, 5.27]:
		Art.box(self, Vector3(x, 0.46, -14.96), Vector3(0.11, 0.89, 0.062), Color("#4b483e"))
	Art.box(self, chest.position + Vector3(0, 0.56, 0), Vector3(1.80, 0.10, 1.19), Color("#966a45"))
	rusty_gun = Node3D.new()
	rusty_gun.position = chest.position + Vector3(-0.18, 0.76, 0.04)
	add_child(rusty_gun)
	var grip := Art.box(rusty_gun, Vector3(-0.24, -0.055, 0.01), Vector3(0.15, 0.24, 0.14), Color("#613d2a"))
	grip.rotation.z = -0.27
	Art.box(rusty_gun, Vector3(0, 0.05, 0), Vector3(0.61, 0.16, 0.15), Color("#994e33"))
	var bud := Art.ball(rusty_gun, Vector3(0.32, 0.05, 0), Vector3(0.31, 0.19, 0.20), Color("#5c9358"))
	bud.rotation.z = 0.25
	cupboard = Art.marker(self, chest.position + Vector3.UP * 1.1, "Supply cupboard", GOLD)
	cupboard.hide()
	rusty_gun.hide()

	Art.cylinder(self, Vector3(0.2, 0.50, -16.66), 0.17, 1.0, WOOD)
	var plate := Art.cylinder(self, Vector3(0.2, 1.24, -16.65), 0.54, 0.16, WOOD)
	plate.rotation.x = PI * 0.5
	var face := Art.cylinder(self, Vector3(0.2, 1.24, -16.55), 0.37, 0.07, Color("#c6ab68"))
	face.rotation.x = PI * 0.5
	var center := Art.cylinder(self, Vector3(0.2, 1.24, -16.50), 0.16, 0.04, Color("#457454"))
	center.rotation.x = PI * 0.5
	target = Area3D.new()
	target.position = Vector3(0.2, 1.24, -16.56)
	target.collision_layer = 4
	target.collision_mask = 0
	add_child(target)
	var hitbox := CollisionShape3D.new()
	var hit_sphere := SphereShape3D.new()
	hit_sphere.radius = 0.53
	hitbox.shape = hit_sphere
	target.add_child(hitbox)
	target_marker = Art.marker(self, target.position + Vector3.UP * 0.88, "Vine test target", LEAF)
	target_marker.hide()


func _build_peephole() -> void:
	var backplate := Art.cylinder(self, PEEPHOLE_SPOT + Vector3.BACK * 0.13, 0.24, 0.28, WOOD)
	backplate.rotation.x = PI * 0.5
	var inset := Art.cylinder(self, PEEPHOLE_SPOT - Vector3.BACK * 0.015, 0.15, 0.023, Color("#20251f"))
	inset.rotation.x = PI * 0.5
	var ring := TorusMesh.new()
	ring.inner_radius = 0.14
	ring.outer_radius = 0.205
	ring.rings = 20
	ring.ring_segments = 8
	var rim := Art.piece(self, PEEPHOLE_SPOT, ring, Color("#ae8152"))
	rim.rotation.x = PI * 0.5
	peephole = Art.marker(self, PEEPHOLE_SPOT + Vector3(0, 0.46, -0.07), "Peephole", GOLD)
	peephole.hide()

	# Place the first-person eye past the sandstone face so the lens frames the clearing.
	lookout = Camera3D.new()
	lookout.position = Vector3(PEEPHOLE_SPOT.x, PEEPHOLE_SPOT.y, -7.93)
	lookout.fov = 73.0
	lookout.near = 0.03
	add_child(lookout)
	lookout.look_at(Vector3(4.50, 0.88, 2.45))


func _build_workbench() -> void:
	var top := WORKBENCH_SPOT + Vector3(0.97, 0.86, 0)
	Art.box(self, top, Vector3(1.31, 0.18, 2.38), Color("#6e5137"), true)
	for z: float in [-0.83, 0.84]:
		var foot := top + Vector3(0, -0.49, z)
		Art.box(self, foot, Vector3(0.98, 0.78, 0.24), Color("#514536"), true)
	for i: int in range(3):
		Art.segment(self, top + Vector3(-0.62, 0.11, -0.72 + i * 0.25),
			top + Vector3(0.39, 0.12, -0.66 + i * 0.27), 0.031, Color("#809962"))
	Art.ball(self, top + Vector3(0.0, 0.15, 0.68), Vector3(0.24, 0.14, 0.22), Color("#aac875"))
	bench_marker = Art.marker(self, top + Vector3.UP * 0.61, "Workbench", GOLD)
	bench_marker.hide()


func _arrival_props() -> void:
	truck = Node3D.new()
	truck.position = Vector3(19, 0, 6.65)
	add_child(truck)
	Art.box(truck, Vector3(0, 0.66, 0), Vector3(3.1, 0.48, 1.56), Color("#62583d"))
	Art.box(truck, Vector3(0.7, 1.13, 0), Vector3(1.23, 0.66, 1.36), Color("#76674a"))
	Art.box(truck, Vector3(1.33, 1.25, 0), Vector3(0.04, 0.36, 1.06), Color("#a1a797"))
	for wheel_x: float in [-1.07, 1.03]:
		for wheel_z: float in [-0.74, 0.74]:
			var wheel := Art.cylinder(truck, Vector3(wheel_x, 0.38, wheel_z), 0.36, 0.24, Color("#30332c"))
			wheel.rotation.x = PI * 0.5
	truck.hide()
	_build_headlights()
	var builds: Array[Vector3] = [Vector3(1.09, 1.04, 1.06), Vector3(0.95, 0.99, 0.96), Vector3(1.01, 0.96, 1.03)]
	for index: int in range(3):
		var poacher := _make_poacher(Vector3(8.8 + index * 0.55, 0, 5.25 + index * 0.42))
		poacher.set_build(builds[index])
		poacher.hide()
		poachers.append(poacher)
	scrap = Art.box(self, Vector3(10.45, 0.045, 5.5), Vector3(0.36, 0.025, 0.26), Color("#f1dca4"))
	scrap.rotation.y = 0.4
	scrap.hide()


func _build_headlights() -> void:
	var first_use := _headlight_shader == null
	if first_use:
		_headlight_shader = Shader.new()
		_headlight_shader.code = """
shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled, depth_draw_never, cull_disabled;

uniform bool is_lens = false;

void fragment() {
	if (is_lens) {
		float radius = length((UV - vec2(0.5)) * 2.0);
		float core = 1.0 - smoothstep(0.28, 0.81, radius);
		ALBEDO = mix(vec3(1.0, 0.61, 0.27), vec3(1.0, 0.95, 0.77), core);
		ALPHA = 0.97 * (1.0 - smoothstep(0.50, 1.0, radius));
	} else {
		float spread = mix(0.16, 0.96, UV.x);
		float lateral = abs(2.0 * UV.y - 1.0);
		float feather = 1.0 - smoothstep(spread * 0.33, spread, lateral);
		float taper = smoothstep(0.02, 0.20, UV.x) * (1.0 - smoothstep(0.23, 1.0, UV.x));
		ALBEDO = vec3(1.0, 0.85, 0.61);
		ALPHA = 0.28 * feather * taper;
	}
}
"""
	var glow := ShaderMaterial.new()
	glow.shader = _headlight_shader
	var lens := ShaderMaterial.new()
	lens.shader = _headlight_shader
	lens.set_shader_parameter("is_lens", true)
	var lens_quad := QuadMesh.new()
	lens_quad.size = Vector2(0.47, 0.47)
	var beam_quad := QuadMesh.new()
	beam_quad.size = Vector2(8.8, 2.95)
	for side: float in [-1.0, 1.0]:
		var housing := Art.cylinder(truck, Vector3(1.56, 0.72, side * 0.59), 0.195, 0.105, Color("#333a38"))
		housing.rotation.z = -PI * 0.5
		housing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var bulb := _headlight_surface(truck, lens_quad, lens)
		bulb.position = Vector3(1.62, 0.72, side * 0.59)
		bulb.rotation.y = PI * 0.5
		var beam := _headlight_surface(truck, beam_quad, glow)
		beam.position = Vector3(6.05, 0.032, side * 0.64)
		beam.rotation.x = -PI * 0.5
	if first_use and DisplayServer.get_name() != "headless":
		_warm_headlight_shader(lens_quad, lens)


func _headlight_surface(parent: Node, quad: QuadMesh, material: ShaderMaterial) -> MeshInstance3D:
	var surface := MeshInstance3D.new()
	surface.mesh = quad
	surface.material_override = material
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(surface)
	return surface


func _warm_headlight_shader(quad: QuadMesh, material: ShaderMaterial) -> void:
	# Draw once during opening so the unshaded alpha program is ready on arrival.
	var warmup := SubViewport.new()
	warmup.own_world_3d = true
	warmup.size = Vector2i(16, 16)
	add_child(warmup)
	var camera := Camera3D.new()
	camera.position.z = 1.1
	warmup.add_child(camera)
	camera.make_current()
	_headlight_surface(warmup, quad, material)
	warmup.render_target_update_mode = SubViewport.UPDATE_ONCE
	for frame in 3:
		await get_tree().process_frame
		if not is_inside_tree() or is_queued_for_deletion():
			return
	warmup.queue_free()


func _make_poacher(at: Vector3) -> Poacher:
	var poacher := Poacher.new()
	poacher.position = at
	add_child(poacher)
	return poacher


func bring_backup_truck() -> void:
	truck.position.x = 21.0
	truck.rotation.y = PI
	truck.show()
	var approach := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	approach.tween_property(truck, "position:x", 13.52, 1.36)
	await approach.finished


func _warm_backup_pool() -> void:
	# Prepare one actor per idle frame during the opening before backup.
	while _backup_pool.size() < MAX_BACKUPS:
		await get_tree().process_frame
		if not is_inside_tree() or is_queued_for_deletion():
			return
		if _backup_pool.size() < MAX_BACKUPS:
			_add_backup_to_pool()


func _add_backup_to_pool() -> void:
	var poacher := Poacher.new()
	poacher.hide()
	add_child(poacher)
	poacher.park_for_backup()
	_backup_pool.append(poacher)


func enlist_backup(round_number := 1) -> void:
	var units: Array[Dictionary] = RoundBook.info(round_number)["units"]
	var count := units.size()
	while _backup_pool.size() < count:
		_add_backup_to_pool()
	for i: int in range(count, backups.size()):
		backups[i].park_for_backup()
	backups.resize(count)
	for i: int in range(count):
		var unit := units[i]
		backups[i] = _backup_pool[i]
		backups[i].enlist(
			BACKUP_SPOTS[unit["pad"]], unit["health"], unit["siege"], unit["delay"], unit["role"],
			round_number, true
		)


static func round_enemy_count(round_number: int) -> int:
	return RoundBook.unit_count(round_number)


func depart_backup_truck() -> void:
	truck.hide()
