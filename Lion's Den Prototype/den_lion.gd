extends Node3D

const Cast = preload("res://den_cast.gd")
const RigMotion = preload("res://den_rig_motion.gd")

var model: PackedScene
var size := 1.0
var feeding := 0.0
var _motion: RigMotion
var _previous := Vector3.ZERO
var _frozen := false
var _meal: Tween
var _settle := 0.0


func _ready() -> void:
	_motion = RigMotion.new(Cast.place(self, model, Vector3.ZERO))
	_previous = global_position


func _physics_process(delta: float) -> void:
	var movement := global_position - _previous
	_previous = global_position
	if _frozen or not is_visible_in_tree():
		return
	movement.y = 0.0
	var distance := movement.length()
	if distance > 0.0008 or feeding > 0.001:
		_settle = 0.32
	elif _settle > 0.0:
		_settle = maxf(0.0, _settle - delta)
	else:
		return
	if distance > 0.004 and distance < 0.65:
		var heading := atan2(-movement.x, -movement.z)
		rotation.y = lerp_angle(rotation.y, heading, minf(delta * 9.5, 1.0))
	_motion.feline(movement, delta, feeding, size)


func eat_at(bowl: Vector3) -> void:
	stop_meal()
	_meal = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	var spot := Vector3(bowl.x, position.y, bowl.z - size * 0.96)
	_meal.tween_property(self, "position", spot, maxf(0.3, position.distance_to(spot) / 1.38))
	_meal.tween_property(self, "feeding", 1.0, 0.41).set_trans(Tween.TRANS_SINE)
	_meal.tween_interval(0.77)
	_meal.tween_property(self, "feeding", 0.0, 0.48).set_trans(Tween.TRANS_SINE)


func stop_meal() -> void:
	if _meal != null and _meal.is_valid():
		_meal.kill()
	feeding = 0.0


func freeze_motion() -> void:
	stop_meal()
	_frozen = true
	_motion.reset()


func reset_motion() -> void:
	stop_meal()
	_previous = global_position
	_settle = 0.0
	_motion.reset()
