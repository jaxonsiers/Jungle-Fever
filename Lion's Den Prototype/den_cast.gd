extends RefCounted

const ContactShadow = preload("res://den_contact_shadow.gd")

const GUARDIAN = preload("res://characters/Guardian.glb")
const POACHER = preload("res://characters/Poacher.glb")
const LIONS: Array[PackedScene] = [
	preload("res://characters/MaleLion.glb"),
	preload("res://characters/Lioness.glb"),
	preload("res://characters/LionCub.glb"),
]


static func place(parent: Node3D, model: PackedScene, at: Vector3) -> Node3D:
	var actor := Node3D.new()
	actor.position = at
	parent.add_child(actor)
	var visual := model.instantiate()
	actor.add_child(visual)
	for part: MeshInstance3D in visual.find_children("*", "MeshInstance3D", true, false):
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for surface: int in range(part.mesh.get_surface_count()):
			var fur := part.mesh.surface_get_material(surface) as BaseMaterial3D
			if fur != null and fur.resource_name.begins_with("Painted tawny fur"):
				# Keep the gold coat and cub spots from the glTF's vertex colors.
				fur.vertex_color_use_as_albedo = true
	var footprint := Vector2(1.14, 0.96)
	if model in LIONS:
		footprint = Vector2(0.94, 2.75)
		if model == LIONS[2]:
			footprint = Vector2(0.73, 1.69)
	var shadow := ContactShadow.new(footprint)
	actor.add_child(shadow)
	return actor
