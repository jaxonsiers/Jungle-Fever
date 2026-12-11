extends Node3D

signal part_collected(id: StringName)

const Art = preload("res://den_art.gd")
const Parts = preload("res://den_vine_upgrades.gd")
const PartArt = preload("res://den_vine_part_art.gd")
const PICKUP_RANGE := 1.02
const LABEL_RANGE := 4.4
const ITEM_SCALE := 0.75

var _drops: Dictionary = {}


class Drop extends Node3D:
	var label: Label3D


func _ready() -> void:
	PartArt.warm_cache()


func pending_parts() -> Array:
	return _drops.keys()


func scatter(id: StringName, at: Vector3) -> void:
	if _drops.has(id) or not Parts.PARTS.has(id):
		return
	var item := PartArt.create(id)
	var drop := Drop.new()
	drop.position = at
	add_child(drop)
	_drops[id] = drop

	var bounds := item.mesh.get_aabb()
	var ground := 0.045 - bounds.position.y * ITEM_SCALE
	item.position.y = ground
	item.scale = Vector3.ONE * ITEM_SCALE
	item.rotation.y = -0.28
	drop.add_child(item)

	var part: Dictionary = Parts.PARTS[id]
	var title := String(part["name"])
	var type := String(part["type"])
	var marker_height := ground + bounds.end.y * ITEM_SCALE + 0.20
	drop.label = Art.marker(drop, Vector3.UP * marker_height, title + "\n" + type, Color("#ffe5ad"))
	drop.label.font_size = 40
	drop.label.outline_size = 10
	drop.label.pixel_size = 0.0032
	drop.label.hide()


func collect_near(point: Vector3) -> void:
	for id: StringName in _drops.keys():
		var drop: Drop = _drops[id]
		var distance_squared := drop.global_position.distance_squared_to(point)
		if distance_squared <= PICKUP_RANGE * PICKUP_RANGE:
			_drops.erase(id)
			drop.queue_free()
			part_collected.emit(id)
		else:
			drop.label.visible = distance_squared <= LABEL_RANGE * LABEL_RANGE
