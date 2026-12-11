extends RefCounted


static func box(
	parent: Node3D, at: Vector3, size: Vector3, color: Color, solid := false
) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance := piece(parent, at, mesh, color)
	if solid:
		var shape := BoxShape3D.new()
		shape.size = size
		var body := StaticBody3D.new()
		var collision := CollisionShape3D.new()
		collision.shape = shape
		instance.add_child(body)
		body.add_child(collision)
	return instance


static func ball(parent: Node3D, at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radial_segments = 12
	mesh.rings = 6
	var instance := piece(parent, at, mesh, color)
	instance.scale = size
	return instance


static func cylinder(
	parent: Node3D, at: Vector3, radius: float, height: float, color: Color, top := -1.0
) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.radial_segments = 12
	mesh.top_radius = radius if top < 0.0 else top
	mesh.bottom_radius = radius
	mesh.height = height
	return piece(parent, at, mesh, color)


static func piece(
	parent: Node3D, at: Vector3, mesh: PrimitiveMesh, color: Color
) -> MeshInstance3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.91
	mesh.material = material
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = at
	parent.add_child(instance)
	return instance


static func marker(parent: Node3D, at: Vector3, message: String, color: Color) -> Label3D:
	var label := Label3D.new()
	label.text = message
	label.position = at
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 53
	label.outline_size = 11
	label.pixel_size = 0.0063
	label.modulate = color
	parent.add_child(label)
	return label


static func segment(parent: Node3D, start: Vector3, end: Vector3, radius: float, color: Color) -> void:
	var offset := end - start
	if offset.length_squared() < 0.0001:
		return
	var rod := cylinder(parent, (start + end) * 0.5, radius, offset.length(), color, radius * 0.74)
	rod.quaternion = Quaternion(Vector3.UP, offset.normalized())
