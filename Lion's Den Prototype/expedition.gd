extends Node3D

const Landscape = preload("res://den_landscape.gd")

const Cast = preload("res://den_cast.gd")
const Den = preload("res://den_set.gd")
var clearing := Node3D.new()
var menu := preload("res://lodge.gd").new()
var playing := false


func _ready() -> void:
	add_child(clearing)
	var landscape := preload("res://den_landscape.gd").new()
	clearing.add_child(landscape)
	landscape.build()
	Den.light_scene(clearing)
	var lion := Cast.place(clearing, Cast.LIONS[0], Vector3(1.55, 0, -0.82))
	lion.rotation.y = 2.58
	var cub := Cast.place(clearing, Cast.LIONS[2], Vector3(0.87, 0, 0.52))
	cub.rotation.y = 2.88
	var camera := Camera3D.new()
	clearing.add_child(camera)
	camera.position = Vector3(-0.7, 1.18, 4.45)
	camera.fov = 40.0
	camera.look_at(Vector3(-0.6, 0.74, 0))
	add_child(menu)
	menu.selected.connect(_play)


func _play(mode: String, cpu: bool) -> void:
	playing = true
	menu.queue_free()
	if mode in ["duel", "hunt"]:
		for child in clearing.get_children():
			if not (child is WorldEnvironment or child is DirectionalLight3D or child is Landscape):
				child.queue_free()
		var game := preload("res://rivalry.gd").new()
		game.hunt = mode == "hunt"
		game.cpu = cpu
		add_child(game)
	else:
		remove_child(clearing)
		clearing.queue_free()
		var game := preload("res://lion_den.gd").new()
		game.mode = mode
		add_child(game)


func _input(event: InputEvent) -> void:
	if playing and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_M:
		get_tree().paused = false
		get_tree().call_deferred("reload_current_scene")
