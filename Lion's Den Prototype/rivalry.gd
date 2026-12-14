extends Node3D

const Cast = preload("res://den_cast.gd")
const Motion = preload("res://den_rig_motion.gd")
const Art = preload("res://den_art.gd")
const COLORS := [Color("#69ffd3"), Color("#ffc064")]
const KEYS := [[KEY_A, KEY_D, KEY_W, KEY_S, KEY_F, KEY_G],
	[KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN, KEY_K, KEY_L]]
const BOUNDS := Vector3(8.4, 0, 3.95)
const FORMS := ["Lion", "Cheetah", "Gorilla"]
const REACH := [2.6, 2.1, 3.1]
const RECOVERY := [0.68, 0.49, 0.92]
const SPEED := [5.2, 6.4, 4.7]

class Rival:
	var body: Node3D
	var rig: Motion
	var pad: MeshInstance3D
	var life := 5
	var rest := 0.0
	var dodge := 0.0
	var aim := Vector3.RIGHT
	var dash := Vector3.ZERO
	var score := 0

var players: Array[Rival] = []
var hunt := false
var cpu := false
var carrier := -1
var cub: Node3D
var feline: Motion
var sound := preload("res://den_sound.gd").new()
var status := Label.new()
var message := Label.new()
var bars: Array[Label] = []
var turn := 0
var form := 0
var elapsed := 0.0
var countdown := 2.0
var winner := -1
var finished := false
var record := ConfigFile.new()
var arena := CanvasLayer.new()


func _ready() -> void:
	add_child(sound)
	add_child(arena)
	var camera := Camera3D.new()
	add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 14.2
	camera.position = Vector3(0, 22, 14)
	camera.look_at(Vector3(0, 0.6, 0))
	camera.make_current()
	for i in range(2):
		var p := Rival.new()
		p.body = Cast.place(self, Cast.GUARDIAN, Vector3.ZERO)
		p.rig = Motion.new(p.body)
		_ring(p.body, 0.66, COLORS[i])
		p.pad = _ring(self, 1.15, COLORS[i])
		p.pad.position.x = -7.65 if i == 0 else 7.65
		players.append(p)
		var bar := Label.new()
		_label(bar, 26 + 886 * i, 22, 342, 18, COLORS[i])
		bars.append(bar)
	for side in [-1, 1]:
		Art.box(self, Vector3(0, 0.015, side * 4.35), Vector3(18, 0.035, 0.08), Color("#ffedb6"))
		Art.box(self, Vector3(side * 9, 0.015, 0), Vector3(0.08, 0.035, 8.7), Color("#ffedb6"))
	if hunt:
		cub = Cast.place(self, Cast.LIONS[2], Vector3.ZERO)
		cub.rotation.y = PI
		feline = Motion.new(cub)
		_ring(cub, 0.87, Color.WHITE)
	_label(status, 376, 22, 528, 19, Color.WHITE)
	_label(message, 290, 287, 700, 32, Color("#ffe3a0"))
	var controls := Label.new()
	_label(controls, 80, 642, 1120, 17, Color.WHITE)
	controls.text = "WASD   /   F roar   /   G dash         •         M  Menu         •         Arrows   /   K roar   /   L dash"
	record.load("user://jungle.cfg")
	_reset_round()


func _label(label: Label, x: int, y: int, width: int, size: int, ink: Color) -> void:
	arena.add_child(label)
	label.position = Vector2(x, y)
	label.size = Vector2(width, 64)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", ink)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("#04231fe8")
	bg.set_corner_radius_all(10)
	label.add_theme_stylebox_override("normal", bg)


func _ring(parent: Node3D, radius: float, ink: Color) -> MeshInstance3D:
	var mesh := TorusMesh.new()
	mesh.inner_radius = radius - 0.08
	mesh.outer_radius = radius
	var ring := Art.piece(parent, Vector3.UP * 0.065, mesh, ink)
	(mesh.material as StandardMaterial3D).shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return ring


func _reset_round() -> void:
	countdown = 2.0
	carrier = -1
	if hunt:
		cub.position = Vector3.ZERO
	elapsed = 0
	form = turn % 3
	message.show()
	for i in range(2):
		var p := players[i]
		p.body.position = Vector3(p.pad.position.x, 0, 0)
		p.life = 5
		p.dodge = 0
		p.rest = 0
		p.aim = -p.body.position.normalized()
		p.body.rotation.y = -p.aim.x * PI / 2


func _intent(i: int) -> Array:
	var p := players[i]
	var other := players[1-i]
	if i == 1 and cpu:
		var goal := other.body.position
		if hunt and carrier == -1:
			goal = cub.position
		elif carrier == i:
			goal = p.pad.position
		var offset := goal - p.body.position
		var distance := p.body.position.distance_to(other.body.position)
		var direction := offset.normalized() if offset.length() > 0.55 else Vector3.ZERO
		return [direction, distance < REACH[form] - 0.2 and fmod(elapsed, 1.1) < 0.15, offset.length() > 4 and elapsed > 0.8]
	var keys: Array = KEYS[i]
	var move := Vector3(int(Input.is_physical_key_pressed(keys[1])) - int(Input.is_physical_key_pressed(keys[0])),
		0, int(Input.is_physical_key_pressed(keys[3])) - int(Input.is_physical_key_pressed(keys[2])))
	return [move.normalized(), Input.is_physical_key_pressed(keys[4]), Input.is_physical_key_pressed(keys[5])]


func _physics_process(dt: float) -> void:
	if finished:
		if Input.is_key_pressed(KEY_ENTER):
			for p in players:
				p.score = 0
			turn = 0
			finished = false
			_reset_round()
		return
	_update_ui()
	if countdown > 0:
		countdown -= dt
		message.text = "Get ready   ·   %d" % ceili(countdown)
		message.visible = countdown > 0
		return
	elapsed += dt
	var moves := [_intent(0), _intent(1)]
	var pulse := [false, false]
	for i in range(2):
		var p := players[i]
		var move: Vector3 = moves[i][0]
		p.rest = maxf(0, p.rest - dt)
		p.dodge = maxf(0, p.dodge - dt)
		if move != Vector3.ZERO:
			p.aim = move
		if moves[i][2] and p.dodge == 0:
			p.dodge = 2.0
			p.dash = p.aim
		var step := p.dash * 14.0 if p.dodge > 1.8 else move * float(SPEED[form])
		var old := p.body.position
		p.body.position = (old + step * dt).clamp(-BOUNDS, BOUNDS)
		p.body.rotation.y = atan2(-p.aim.x, -p.aim.z)
		if moves[i][1] and p.rest == 0 and p.dodge <= 1.8:
			p.rest = RECOVERY[form]
			pulse[i] = true
			var wave := _ring(self, REACH[form], COLORS[i])
			wave.position += p.body.position
			wave.scale = Vector3.ONE * 0.2
			var tween := wave.create_tween()
			tween.tween_property(wave, "scale", Vector3.ONE, 0.16)
			tween.tween_callback(wave.queue_free)
			sound.play_cue("vine")
		p.rig.human(p.body.position - old, dt, true, p.rest)
	# Resolve both actions from the same positions before applying knockback.
	var gap := players[1].body.position - players[0].body.position
	var axis := gap.normalized() if gap.length() > 0.001 else Vector3.RIGHT
	var hits := [pulse[1] and players[0].dodge <= 1.8, pulse[0] and players[1].dodge <= 1.8]
	for i in range(2):
		var p := players[i]
		var push := maxf(0.0, (1.05 - gap.length()) / 2)
		if hits[i] and gap.length() <= REACH[form]:
			sound.play_cue("hit")
			push += 2.1 if hunt else 1.25
			p.life -= 1
			if carrier == i:
				carrier = -1
				cub.position = p.body.position
		p.body.position = (p.body.position + axis * push * (2*i-1)).clamp(-BOUNDS, BOUNDS)
	if hunt:
		_rescue()
	elif players[0].life <= 0 or players[1].life <= 0 or elapsed >= 45:
		_result(signi(players[1].life - players[0].life))


func _rescue() -> void:
	if carrier < 0:
		var a := cub.position.distance_to(players[0].body.position)
		var b := cub.position.distance_to(players[1].body.position)
		if minf(a,b) < 1.1 and absf(a-b) > 0.02:
			carrier = 0 if a < b else 1
	if carrier >= 0:
		var p := players[carrier]
		var follow := p.body.position - cub.position
		var step := follow.normalized() * maxf(0, follow.length() - 0.82) * 0.2
		cub.position += step
		if step.length() > 0.001:
			cub.rotation.y = atan2(-step.x, -step.z)
		feline.feline(step, get_physics_process_delta_time(), 0, 0.62)
		if p.body.position.distance_to(p.pad.position) < 1.15:
			_result(2 * carrier - 1)
			return
	if elapsed >= 45:
		_result(0)


func _result(direction: int) -> void:
	turn += 1
	if direction == 0:
		_reset_round()
		return
	winner = 1 if direction > 0 else 0
	players[winner].score += 1
	if players[winner].score < 3:
		_reset_round()
		return
	finished = true
	_update_ui()
	var key := ("hunt" if hunt else "duel") + ("_cpu" if cpu else "_local")
	var wins: Array = record.get_value("records", key, [0, 0])
	wins[winner] += 1
	record.set_value("records", key, wins)
	record.save("user://jungle.cfg")
	message.show()
	message.text = "%s wins!    ·    Rivalry  %d – %d\nEnter   Rematch      /      M   Menu" % [_name_for(winner), wins[0], wins[1]]


func _name_for(i: int) -> String:
	return "CPU" if i == 1 and cpu else "P%d" % (i + 1)


func _update_ui() -> void:
	var rule := "Roar in range to score hits. Dash to evade."
	if hunt:
		rule = "Lead the cub to your ring. Roar to free it." if carrier < 0 else "%s leads the cub! Return to your ring." % _name_for(carrier)
	status.text = "%s    /    %s    /    %d s    /    First to 3\n%s" % ["THE HUNT" if hunt else "APEX TRIALS", FORMS[form], ceili(45 - elapsed), rule]
	for i in range(2):
		var p := players[i]
		var info := "" if hunt else "    ·    %d HP" % maxi(0, p.life)
		bars[i].text = "%s    ·    %d wins%s\nDash %s   /   Roar %s" % [_name_for(i), p.score, info, _cooldown(p.dodge), _cooldown(p.rest)]


func _cooldown(t: float) -> String:
	return "ready" if t <= 0 else "%.1f" % t
