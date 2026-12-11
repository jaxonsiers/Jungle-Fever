extends RefCounted

const Art = preload("res://den_art.gd")

enum Behavior { MELEE, RUSH, BURST, ZONE, RALLY, MEND, WARDEN, QUAKE, OVERSEER }

const STANDARD := &"standard"
const ORDER: Array[StringName] = [
	&"runner", &"shieldbearer", &"charger", &"burster", &"breaker", &"snarer",
	&"captain", &"mender",
]

const ROLES := {
	STANDARD: {
		"label": "Poacher", "behavior": Behavior.MELEE, "health": 1.0, "speed": 2.1,
		"windup": 0.58, "cooldown": 1.15, "damage": 14, "reach": 1.45,
		"shelter": 1.0, "build": Vector3.ONE, "color": Color("#ffe1a2"),
	},
	&"runner": {
		"label": "Runner", "behavior": Behavior.MELEE, "health": 0.84, "speed": 3.25,
		"windup": 0.36, "cooldown": 0.78, "damage": 11, "reach": 1.36,
		"shelter": 0.8, "build": Vector3(0.91, 0.97, 0.93), "color": Color("#d2e984"),
	},
	&"shieldbearer": {
		"label": "Shieldbearer", "behavior": Behavior.MELEE, "health": 1.17, "speed": 1.56,
		"windup": 0.75, "cooldown": 1.4, "damage": 15, "reach": 1.48,
		"shelter": 1.12, "build": Vector3(1.10, 1.04, 1.07), "color": Color("#82dad1"),
		"shield": 23,
	},
	&"charger": {
		"label": "Charger", "behavior": Behavior.RUSH, "health": 1.03, "speed": 2.0,
		"windup": 0.87, "cooldown": 1.62, "damage": 19, "reach": 4.65,
		"shelter": 1.25, "build": Vector3(1.08, 1.05, 1.11), "color": Color("#ffb56d"),
	},
	&"burster": {
		"label": "Burster", "behavior": Behavior.BURST, "health": 0.97, "speed": 1.85,
		"windup": 0.73, "cooldown": 1.56, "damage": 6, "reach": 6.55,
		"shelter": 1.0, "build": Vector3(0.94, 1.02, 0.97), "color": Color("#b8c3ff"),
	},
	&"breaker": {
		"label": "Breaker", "behavior": Behavior.MELEE, "health": 1.52, "speed": 1.52,
		"windup": 0.81, "cooldown": 1.42, "damage": 19, "reach": 1.56,
		"shelter": 1.9, "build": Vector3(1.14, 1.09, 1.16), "color": Color("#ff8d79"),
		"prefers_shelter": true,
	},
	&"snarer": {
		"label": "Snarer", "behavior": Behavior.ZONE, "health": 1.01, "speed": 1.94,
		"windup": 0.98, "cooldown": 1.59, "damage": 20, "reach": 5.8,
		"shelter": 1.1, "build": Vector3(1.0, 1.01, 0.97), "color": Color("#e2abff"),
	},
	&"captain": {
		"label": "Captain", "behavior": Behavior.RALLY, "health": 1.23, "speed": 2.05,
		"windup": 0.66, "cooldown": 1.26, "damage": 15, "reach": 1.52,
		"shelter": 1.18, "build": Vector3(1.04, 1.07, 1.03), "color": Color("#ffd67b"),
	},
	&"mender": {
		"label": "Mender", "behavior": Behavior.MEND, "health": 1.09, "speed": 1.91,
		"windup": 0.64, "cooldown": 1.27, "damage": 13, "reach": 1.43,
		"shelter": 0.98, "build": Vector3(0.95, 0.99, 1.07), "color": Color("#8deab0"),
	},
	&"boss_warden": {
		"label": "Bramble Warden", "behavior": Behavior.WARDEN, "health": 3.05, "speed": 1.58,
		"windup": 1.12, "cooldown": 2.15, "damage": 16, "reach": 2.68,
		"shelter": 1.0, "build": Vector3(1.24, 1.15, 1.20), "color": Color("#a7e78d"),
		"boss": true, "shield": 32,
	},
	&"boss_breaker": {
		"label": "Faultline Breaker", "behavior": Behavior.QUAKE, "health": 3.50, "speed": 1.73,
		"windup": 1.08, "cooldown": 2.30, "damage": 23, "reach": 3.10,
		"shelter": 1.0, "build": Vector3(1.32, 1.22, 1.26), "color": Color("#ffac72"),
		"boss": true,
	},
	&"boss_overseer": {
		"label": "Thornwire Overseer", "behavior": Behavior.OVERSEER, "health": 2.93, "speed": 2.1,
		"windup": 1.0, "cooldown": 2.05, "damage": 8, "reach": 7.4,
		"shelter": 1.0, "build": Vector3(1.10, 1.19, 1.12), "color": Color("#c9b0ff"),
		"boss": true,
	},
}


static func get_profile(id: StringName) -> Dictionary:
	return ROLES.get(id, ROLES[STANDARD])


static func is_boss(id: StringName) -> bool:
	return get_profile(id).get("boss", false)


static func for_round(round_number: int, slot: int) -> StringName:
	if round_number <= 1 or posmod(slot + round_number, 5) == 0:
		return STANDARD
	var unlocked := mini(round_number, ORDER.size())
	return ORDER[posmod(round_number - 2 + slot, unlocked)]


static func prefers_shelter(id: StringName) -> bool:
	return get_profile(id).get("prefers_shelter", false)


static func outfit(id: StringName, model: Node3D, rig: Skeleton3D) -> Array[Node3D]:
	var gear: Array[Node3D] = []
	if id == STANDARD:
		return gear

	var accent: Color = get_profile(id)["color"]
	var canvas := accent.darkened(0.55)
	var leather := Color("#372921")
	var metal := Color("#62554c")
	var chest := _mount(model, rig, &"Chest")
	gear.append(chest)

	# The small badge remains identifiable when the character is seen head-on.
	var badge := Art.box(chest, Vector3(-0.105, 0.096, -0.161), Vector3(0.082, 0.080, 0.025), canvas)
	badge.rotation.z = PI * 0.25
	var pin := Art.box(chest, Vector3(-0.105, 0.096, -0.177), Vector3(0.043, 0.043, 0.016), accent)
	pin.rotation.z = PI * 0.25

	match id:
		&"runner":
			Art.segment(chest, Vector3(-0.203, 0.257, -0.159), Vector3(0.185, -0.090, -0.154), 0.024, canvas)
			Art.segment(chest, Vector3(-0.211, 0.262, -0.182), Vector3(0.179, -0.080, -0.176), 0.009, accent)
			for side: float in [-1.0, 1.0]:
				var tag := Art.box(chest, Vector3(0.160 + side * 0.032, -0.133, 0.131), Vector3(0.039, 0.18, 0.023), accent)
				tag.rotation.z = side * 0.17
		&"shieldbearer":
			var wrist := _mount(model, rig, &"HandL")
			gear.append(wrist)
			var plate := Art.cylinder(wrist, Vector3(-0.035, 0.147, -0.109), 0.246, 0.082, leather)
			plate.rotation.x = PI * 0.5
			plate.scale = Vector3(0.93, 1.0, 1.38)
			var rim := _torus(wrist, Vector3(-0.035, 0.147, -0.154), 0.225, accent)
			rim.rotation.x = PI * 0.5
			rim.scale = Vector3(0.93, 1.0, 1.38)
			for x: float in [-0.12, 0.05]:
				Art.box(wrist, Vector3(x, 0.147, -0.151), Vector3(0.044, 0.496, 0.029), metal)
			Art.ball(wrist, Vector3(-0.034, 0.147, -0.189), Vector3(0.108, 0.108, 0.085), accent)
		&"charger":
			var head := _mount(model, rig, &"Head")
			gear.append(head)
			for side: float in [-1.0, 1.0]:
				Art.segment(head, Vector3(side * 0.085, 0.257, -0.014), Vector3(side * 0.168, 0.384, 0.014), 0.030, canvas)
				Art.segment(head, Vector3(side * 0.152, 0.357, 0.007), Vector3(side * 0.183, 0.425, 0.021), 0.016, accent)
				Art.ball(chest, Vector3(side * 0.190, 0.14, -0.095), Vector3(0.15, 0.12, 0.087), canvas)
		&"burster":
			var wrist := _mount(model, rig, &"HandR")
			gear.append(wrist)
			Art.ball(wrist, Vector3(0, 0.063, -0.067), Vector3(0.141, 0.17, 0.14), leather)
			for i in range(3):
				var z := -0.127 - 0.026 * (i % 2)
				Art.ball(wrist, Vector3((i - 1) * 0.048, 0.07, z), Vector3(0.047, 0.062, 0.052), accent)
			Art.ball(chest, Vector3(0.006, 0.065, 0.150), Vector3(0.181, 0.26, 0.11), canvas)
		&"breaker":
			for side: float in [-1.0, 1.0]:
				var shoulder := Art.ball(chest, Vector3(side * 0.200, 0.193, 0.007), Vector3(0.23, 0.17, 0.214), canvas)
				shoulder.rotation.z = side * 0.30
				var wrist := _mount(model, rig, &"HandL" if side < 0.0 else &"HandR")
				gear.append(wrist)
				Art.cylinder(wrist, Vector3(0, 0.070, 0), 0.092, 0.118, leather)
				Art.cylinder(wrist, Vector3(0, 0.106, 0), 0.096, 0.028, accent)
			Art.box(chest, Vector3(0, 0.014, -0.144), Vector3(0.258, 0.235, 0.062), leather)
			for i in range(3):
				Art.box(chest, Vector3(0, 0.086 - i * 0.054, -0.186), Vector3(0.227, 0.017, 0.024), accent)
		&"snarer":
			var coil := _torus(chest, Vector3(0, 0.025, 0.167), 0.137, accent)
			coil.rotation.x = PI * 0.5
			var inner := _torus(chest, Vector3(0, 0.025, 0.182), 0.101, canvas)
			inner.rotation.x = PI * 0.5
			Art.ball(chest, Vector3(0, 0.025, 0.175), Vector3(0.118, 0.118, 0.094), leather)
			Art.segment(chest, Vector3(0.144, 0.211, -0.142), Vector3(0.195, -0.14, -0.153), 0.017, canvas)
			var cuff := _mount(model, rig, &"HandL")
			gear.append(cuff)
			Art.cylinder(cuff, Vector3(0, 0.089, 0), 0.076, 0.112, leather)
			for y: float in [0.053, 0.124]:
				Art.cylinder(cuff, Vector3(0, y, 0), 0.078, 0.016, accent)
		&"captain":
			Art.box(chest, Vector3(0.0, 0.090, 0.178), Vector3(0.172, 0.227, 0.078), leather)
			Art.segment(chest, Vector3(0.119, 0.173, 0.17), Vector3(0.153, 0.564, 0.169), 0.015, metal)
			Art.ball(chest, Vector3(0.160, 0.552, 0.168), Vector3(0.073, 0.071, 0.073), accent)
			Art.box(chest, Vector3(0.197, 0.223, -0.034), Vector3(0.133, 0.041, 0.163), canvas)
			for j in range(3):
				Art.box(chest, Vector3(0.158 + j * 0.036, 0.248, -0.035), Vector3(0.018, 0.010, 0.103), accent)
		&"mender":
			for side: float in [-1.0, 1.0]:
				var jar := Vector3(side * 0.090, -0.024, 0.174)
				Art.cylinder(chest, jar, 0.062, 0.24, canvas, 0.051)
				Art.ball(chest, jar + Vector3.UP * 0.097, Vector3(0.073, 0.090, 0.073), accent)
				Art.cylinder(chest, jar - Vector3.UP * 0.077, 0.066, 0.031, leather)
			var pouch := Art.box(chest, Vector3(0.113, -0.091, -0.163), Vector3(0.136, 0.131, 0.056), canvas)
			pouch.rotation.z = -0.13
			Art.box(pouch, Vector3(0, 0.030, -0.034), Vector3(0.094, 0.020, 0.012), accent)
			Art.box(pouch, Vector3(0, 0.030, -0.034), Vector3(0.020, 0.073, 0.012), accent)
		&"boss_warden":
			gear.append_array(_warden_gear(model, rig, chest, accent))
		&"boss_breaker":
			gear.append_array(_faultline_gear(model, rig, chest, accent))
		&"boss_overseer":
			gear.append(_overseer_gear(model, rig, chest, accent))
	if is_boss(id):
		for mount in gear:
			for piece: MeshInstance3D in mount.find_children("*", "MeshInstance3D", true, false):
				piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return gear


static func _warden_gear(model: Node3D, rig: Skeleton3D, chest: Node3D, accent: Color) -> Array[Node3D]:
	var bark := Color("#322d24")
	var leaf := Color("#475c38")
	var wrist := _mount(model, rig, &"HandL")
	var shield := Art.cylinder(wrist, Vector3(-0.08, 0.205, -0.15), 0.35, 0.089, bark)
	shield.rotation.x = PI * 0.5
	shield.scale.z = 1.35
	var rim := _torus(wrist, Vector3(-0.08, 0.205, -0.201), 0.317, leaf)
	rim.rotation.x = PI * 0.5
	rim.scale.z = 1.34
	Art.ball(wrist, Vector3(-0.08, 0.21, -0.248), Vector3(0.17, 0.17, 0.085), accent)
	for side: float in [-1.0, 1.0]:
		var rib := Art.box(wrist, Vector3(-0.08 + 0.14 * side, 0.205, -0.211), Vector3(0.07, 0.70, 0.035), leaf)
		rib.rotation.z = side * 0.12
		Art.segment(
			wrist, Vector3(-0.08 + side * 0.275, 0.45, -0.187),
			Vector3(-0.08 + side * 0.456, 0.60, -0.178), 0.054, accent.darkened(0.26)
		)
		var shoulder := Art.ball(chest, Vector3(side * 0.235, 0.19, 0.033), Vector3(0.27, 0.18, 0.21), leaf)
		shoulder.rotation.z = side * 0.44
		Art.segment(chest, Vector3(side * 0.22, 0.22, 0.06), Vector3(side * 0.32, 0.41, 0.09), 0.041, bark)
		Art.segment(chest, Vector3(side * 0.27, 0.31, 0.08), Vector3(side * 0.34, 0.38, 0.15), 0.025, accent)
	return [wrist]


static func _faultline_gear(model: Node3D, rig: Skeleton3D, chest: Node3D, accent: Color) -> Array[Node3D]:
	var plate := Color("#514039")
	var straps := Color("#302b28")
	var bright := accent.darkened(0.18)
	Art.box(chest, Vector3(0, 0.029, -0.151), Vector3(0.31, 0.262, 0.085), plate)
	var seam := Art.box(chest, Vector3(-0.031, 0.026, -0.204), Vector3(0.036, 0.225, 0.012), bright)
	seam.rotation.z = -0.31
	var gear: Array[Node3D] = []
	for side: float in [-1.0, 1.0]:
		var shoulder := Art.box(chest, Vector3(side * 0.235, 0.200, 0.005), Vector3(0.24, 0.185, 0.29), plate)
		shoulder.rotation.z = side * 0.30
		Art.box(shoulder, Vector3(side * 0.016, 0.079, -0.001), Vector3(0.177, 0.049, 0.24), straps)
		Art.box(shoulder, Vector3(side * 0.042, 0.105, -0.031), Vector3(0.034, 0.015, 0.18), bright)
		var wrist := _mount(model, rig, &"HandL" if side < 0.0 else &"HandR")
		gear.append(wrist)
		Art.cylinder(wrist, Vector3(side * 0.012, 0.080, 0), 0.131, 0.21, straps, 0.15)
		Art.box(wrist, Vector3(side * 0.031, 0.048, -0.080), Vector3(0.215, 0.18, 0.115), plate)
		Art.box(wrist, Vector3(side * 0.031, 0.051, -0.151), Vector3(0.156, 0.046, 0.023), bright)
	return gear


static func _overseer_gear(model: Node3D, rig: Skeleton3D, chest: Node3D, accent: Color) -> Node3D:
	var alloy := Color("#392d49")
	var pale := Color("#82dbc6")
	Art.box(chest, Vector3(0, 0.04, 0.23), Vector3(0.29, 0.31, 0.18), alloy)
	var coil := _torus(chest, Vector3(0, 0.075, 0.33), 0.155, accent)
	coil.rotation.x = PI * 0.5
	Art.ball(chest, Vector3(0, 0.075, 0.335), Vector3(0.16, 0.16, 0.09), pale)
	Art.box(chest, Vector3(0.0, 0.085, -0.17), Vector3(0.18, 0.07, 0.05), alloy)
	Art.box(chest, Vector3(0.0, 0.085, -0.201), Vector3(0.135, 0.022, 0.018), accent)
	for side: float in [-1.0, 1.0]:
		Art.segment(
			chest, Vector3(side * 0.1, 0.16, 0.27), Vector3(side * 0.35, 0.53, 0.23), 0.039, alloy
		)
		Art.ball(chest, Vector3(side * 0.35, 0.53, 0.23), Vector3(0.112, 0.125, 0.112), accent)
	var control := _mount(model, rig, &"HandR")
	var rotor := _torus(control, Vector3(0.035, 0.115, -0.13), 0.116, accent)
	rotor.rotation.x = PI * 0.5
	Art.ball(control, Vector3(0.038, 0.115, -0.125), Vector3(0.125, 0.125, 0.09), pale)
	return control


static func _mount(model: Node3D, rig: Skeleton3D, bone: StringName) -> Node3D:
	if rig != null and rig.find_bone(bone) >= 0:
		var attachment := BoneAttachment3D.new()
		attachment.bone_name = bone
		rig.add_child(attachment)
		return attachment
	var fallback := Node3D.new()
	model.add_child(fallback)
	fallback.position.y = 1.1
	return fallback


static func _torus(parent: Node3D, at: Vector3, radius: float, color: Color) -> MeshInstance3D:
	var mesh := TorusMesh.new()
	mesh.inner_radius = radius - 0.023
	mesh.outer_radius = radius + 0.022
	mesh.rings = 20
	mesh.ring_segments = 6
	return Art.piece(parent, at, mesh, color)
