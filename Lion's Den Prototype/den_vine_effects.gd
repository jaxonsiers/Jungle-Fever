extends Node3D

const Shot = preload("res://den_vine_shot.gd")
const Poacher = preload("res://den_poacher.gd")
const Upgrades = preload("res://den_vine_upgrades.gd")
const PartArt = preload("res://den_vine_part_art.gd")
const FLIGHT_RESERVE := 12
const FINISHER_RESERVE := 8
const SPLASH_RESERVE := 8

var _flights: Array[Shot] = []
var _finishers: Array[Shot] = []
var _splashes: Array[Shot.Splash] = []
var _cue: Callable


func prepare(cue: Callable) -> void:
	if not _flights.is_empty():
		return
	_cue = cue
	Shot.warm_cache()
	for i: int in range(FLIGHT_RESERVE):
		_flights.append(_make_shot(false))
	for i: int in range(FINISHER_RESERVE):
		_finishers.append(_make_shot(true))
	for i: int in range(SPLASH_RESERVE):
		_splashes.append(_make_splash())
	if DisplayServer.get_name() != "headless":
		_warm_draw_paths()


func fire(at: Vector3, impact: Vector3, caught: Poacher, ground: Vector3, visual: Dictionary) -> Shot:
	var shots := _finishers if caught != null else _flights
	for shot: Shot in shots:
		if not shot.active:
			shot.throw_vine(at, impact, caught, ground, visual)
			return shot
	var extra := _make_shot(caught != null)
	shots.append(extra)
	extra.throw_vine(at, impact, caught, ground, visual)
	return extra


func splash(impact: Vector3, radius: float, visual: Dictionary) -> void:
	var tint: Color = visual.get("highlight", Upgrades.DEFAULT_VISUAL["highlight"])
	for ring: Shot.Splash in _splashes:
		if not ring.active:
			ring.begin(impact, radius, tint)
			return
	var extra := _make_splash()
	_splashes.append(extra)
	extra.begin(impact, radius, tint)


func clear() -> void:
	for shot: Shot in _flights:
		shot.clear()
	for shot: Shot in _finishers:
		shot.clear()
	for ring: Shot.Splash in _splashes:
		ring.clear()


func _make_shot(finisher: bool) -> Shot:
	var shot := Shot.new()
	add_child(shot)
	shot.prepare(true, finisher)
	if _cue.is_valid():
		shot.cue_requested.connect(_cue)
	return shot


func _make_splash() -> Shot.Splash:
	var ring := Shot.Splash.new()
	add_child(ring)
	ring.prepare(true)
	return ring


func _warm_draw_paths() -> void:
	var preflight := SubViewport.new()
	preflight.name = "VineShaderWarmup"
	preflight.own_world_3d = true
	preflight.size = Vector2i(96, 96)
	preflight.msaa_3d = get_viewport().msaa_3d
	preflight.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(preflight)
	var stage_environment := get_viewport().find_world_3d().environment
	if stage_environment != null:
		var warm_environment := stage_environment.duplicate() as Environment
		warm_environment.background_mode = Environment.BG_COLOR
		preflight.find_world_3d().environment = warm_environment
	var camera := Camera3D.new()
	preflight.add_child(camera)
	camera.position = Vector3(0.0, 1.2, 3.4)
	camera.look_at(Vector3.ZERO)
	camera.make_current()
	var flight := Shot.new()
	preflight.add_child(flight)
	flight.prepare(true, false)
	flight.preview(false)
	var finisher := Shot.new()
	preflight.add_child(finisher)
	finisher.prepare(true, true)
	finisher.preview(true)
	var ring := Shot.Splash.new()
	preflight.add_child(ring)
	ring.prepare(true)
	ring.begin(Vector3.ZERO, 0.6, Color.YELLOW_GREEN)
	ring.set_process(false)
	var pickup := PartArt.create(Upgrades.REWARD_ORDER[0])
	pickup.position = Vector3(-0.78, 0.57, 0.16)
	preflight.add_child(pickup)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	preflight.queue_free()
