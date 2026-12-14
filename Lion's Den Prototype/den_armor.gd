extends CanvasLayer

signal equipment_changed(id: StringName)
signal armor_unlocked(id: StringName)
signal menu_closed

const Art = preload("res://den_art.gd")
const STYLE_IDS: Array[StringName] = [&"leafweave", &"vinebound", &"barkplate", &"stonebloom", &"canopy"]
const GEAR := {
	&"leafweave": {
		"name": "Leafweave Mantle", "protection": 10, "mobility": 119,
		"accent": Color("#96ae63"), "detail": "Layers of spring leaves over a soft traveling wrap.",
	},
	&"vinebound": {
		"name": "Vinebound Vest", "protection": 16, "mobility": 112,
		"accent": Color("#bdab6f"), "detail": "Reed padding held by a cross-weave of flexible vines.",
	},
	&"barkplate": {
		"name": "Ironbark Vest", "protection": 28, "mobility": 94,
		"accent": Color("#c78654"), "detail": "Overlapping ironbark panels with amber woodgrain.",
	},
	&"stonebloom": {
		"name": "Stonebloom Guard", "protection": 34, "mobility": 90,
		"accent": Color("#8abdc2"), "detail": "Riverstone plates with turquoise blossoms between them.",
	},
	&"canopy": {
		"name": "Canopy Warden", "protection": 22, "mobility": 109,
		"accent": Color("#80d9ad"), "detail": "A fitted fern shoulder wrap and resilient braided lining.",
	},
}
const PARCHMENT := Color("#fff1d0")
const GOLD := Color("#e8c981")
const MUTED := Color("#bcc5ac")

var equipped_id: StringName = &""
var _available: Array[StringName] = []
var _rig: Skeleton3D
var _sockets: Dictionary = {}
var _surface: Control
var _equipped_label: Label
var _unequip: Button
var _close: Button
var _choices: Dictionary = {}
var _prior_mouse: Input.MouseMode


func _ready() -> void:
	layer = 7
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_picker()
	_refresh_picker()


func set_rig(rig: Skeleton3D) -> void:
	_rig = rig
	_update_model()


func is_unlocked(id: StringName) -> bool:
	return id == &"" or _available.has(id)


func unlock(id: StringName) -> bool:
	if not GEAR.has(id) or is_unlocked(id):
		return false
	_available.append(id)
	_refresh_picker()
	armor_unlocked.emit(id)
	return true


func unlock_next() -> StringName:
	for id: StringName in STYLE_IDS:
		if unlock(id):
			return id
	return &""


func equip(id: StringName) -> bool:
	if not is_unlocked(id):
		return false
	if id == equipped_id:
		return true
	equipped_id = id
	_update_model()
	_refresh_picker()
	equipment_changed.emit(id)
	return true


func equipped_name() -> String:
	if equipped_id == &"":
		return "Plain clothes"
	return GEAR[equipped_id]["name"]


func movement_multiplier() -> float:
	if equipped_id == &"":
		return 1.0
	return float(GEAR[equipped_id]["mobility"]) / 100.0


func protected_damage(raw: int) -> int:
	if raw <= 0 or equipped_id == &"":
		return maxi(0, raw)
	var reduction := float(GEAR[equipped_id]["protection"]) / 100.0
	return maxi(1, roundi(raw * (1.0 - reduction)))


func is_open() -> bool:
	return _surface != null and _surface.visible


func open_picker() -> void:
	if _surface == null or is_open():
		return
	_prior_mouse = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refresh_picker()
	_surface.show()
	if equipped_id != &"":
		(_choices[equipped_id] as Button).grab_focus()
	elif not _available.is_empty():
		(_choices[_available[0]] as Button).grab_focus()
	else:
		_close.grab_focus()


func close_picker() -> void:
	if not is_open():
		return
	_surface.hide()
	Input.mouse_mode = _prior_mouse
	menu_closed.emit()


func _input(event: InputEvent) -> void:
	if not is_open() or not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_picker()
		return
	var key_event := event as InputEventKey
	var key := key_event.physical_keycode if key_event.physical_keycode != 0 else key_event.keycode
	var slot := int(key) - KEY_1
	if slot >= 0 and slot < STYLE_IDS.size():
		get_viewport().set_input_as_handled()
		var id := STYLE_IDS[slot]
		if equip(id):
			(_choices[id] as Button).grab_focus()


func _build_picker() -> void:
	_surface = Control.new()
	_surface.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_surface)
	_surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var backdrop := ColorRect.new()
	backdrop.color = Color(0.031, 0.048, 0.040, 0.78)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_surface.add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	_surface.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 650
	var frame := _style(Color("#15251c"), Color("#8b7650"))
	frame.content_margin_left = 26
	frame.content_margin_right = 26
	frame.content_margin_top = 21
	frame.content_margin_bottom = 19
	panel.add_theme_stylebox_override("panel", frame)
	center.add_child(panel)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 11)
	panel.add_child(rows)

	var title := HBoxContainer.new()
	rows.add_child(title)
	var title_label := _label("Armor", 32, PARCHMENT)
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_child(title_label)
	_close = _button("Close", Vector2(86, 39))
	_close.pressed.connect(close_picker)
	title.add_child(_close)

	_equipped_label = _label("", 15, GOLD)
	rows.add_child(_equipped_label)
	for index: int in range(STYLE_IDS.size()):
		var id := STYLE_IDS[index]
		var definition: Dictionary = GEAR[id]
		var entry := HBoxContainer.new()
		entry.add_theme_constant_override("separation", 11)
		rows.add_child(entry)
		var swatch := ColorRect.new()
		swatch.color = definition["accent"]
		swatch.custom_minimum_size.x = 5
		swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
		entry.add_child(swatch)
		var pick := _button("", Vector2(287, 54))
		pick.alignment = HORIZONTAL_ALIGNMENT_LEFT
		pick.pressed.connect(equip.bind(id))
		entry.add_child(pick)
		_choices[id] = pick
		var detail := VBoxContainer.new()
		detail.add_theme_constant_override("separation", 1)
		detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		entry.add_child(detail)
		var stats := _label(
			"%d%% protection   ·   %d%% movement" % [definition["protection"], definition["mobility"]],
			14, definition["accent"]
		)
		detail.add_child(stats)
		var caption := _label(definition["detail"], 14, MUTED)
		caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		detail.add_child(caption)
		pick.set_meta("slot_number", index + 1)

	var footer := HBoxContainer.new()
	rows.add_child(footer)
	var keyboard := _label("1–5 Equip    Esc Close", 14, MUTED)
	keyboard.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(keyboard)
	_unequip = _button("Unequip", Vector2(103, 38))
	_unequip.pressed.connect(equip.bind(&""))
	footer.add_child(_unequip)
	_surface.hide()


func _refresh_picker() -> void:
	if _surface == null:
		return
	_equipped_label.text = "Equipped · %s" % equipped_name()
	for id: StringName in STYLE_IDS:
		var definition: Dictionary = GEAR[id]
		var button: Button = _choices[id]
		button.disabled = not is_unlocked(id)
		var suffix := "   ·   Locked" if button.disabled else ""
		if id == equipped_id:
			suffix = "   ·   Equipped"
		button.text = "%d   %s%s" % [button.get_meta("slot_number"), definition["name"], suffix]
	_unequip.disabled = equipped_id == &""


func _label(value: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


func _button(value: String, extent: Vector2) -> Button:
	var button := Button.new()
	button.text = value
	button.custom_minimum_size = extent
	button.add_theme_font_size_override("font_size", 15)
	button.add_theme_color_override("font_color", PARCHMENT)
	button.add_theme_color_override("font_disabled_color", Color("#9da891"))
	button.add_theme_color_override("font_focus_color", PARCHMENT)
	button.add_theme_stylebox_override("normal", _style(Color("#24372a"), Color("#526749")))
	button.add_theme_stylebox_override("disabled", _style(Color("#1c2b23"), Color("#344739")))
	button.add_theme_stylebox_override("hover", _style(Color("#344a31"), GOLD))
	button.add_theme_stylebox_override("pressed", _style(Color("#41563a"), GOLD))
	button.add_theme_stylebox_override("focus", _style(Color(0, 0, 0, 0), GOLD))
	return button


func _style(background: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.content_margin_left = 10
	style.content_margin_right = 10
	return style


func _update_model() -> void:
	for socket: BoneAttachment3D in _sockets.values():
		socket.hide()
		socket.queue_free()
	_sockets.clear()
	if _rig == null:
		return
	match equipped_id:
		&"leafweave":
			_leafweave()
		&"vinebound":
			_vinebound()
		&"barkplate":
			_barkplate()
		&"stonebloom":
			_stonebloom()
		&"canopy":
			_canopy()


func _socket(bone: StringName) -> BoneAttachment3D:
	if _sockets.has(bone):
		return _sockets[bone]
	var attachment := BoneAttachment3D.new()
	attachment.bone_name = bone
	_rig.add_child(attachment)
	_sockets[bone] = attachment
	return attachment


func _leafweave() -> void:
	var chest := _socket(&"Chest")
	_patch(chest, Vector3(0, 0.025, 0.136), Vector2(0.49, 0.55), Color("#425836"))
	var leaves := [Color("#789355"), Color("#90a560"), Color("#59804b")]
	for row: int in range(3):
		for column: int in range(-1, 2):
			var y := 0.185 - row * 0.137
			var position := Vector3(column * 0.136, y, 0.165 + row * 0.016)
			var blade := _patch(chest, position, Vector2(0.16, 0.235), leaves[(row + column + 1) % 3], true)
			blade.rotation.z = column * -0.29
	for side: float in [-1.0, 1.0]:
		var wrap := _patch(chest, Vector3(side * 0.147, 0.148, -0.133), Vector2(0.14, 0.31), Color("#708952"), true)
		wrap.rotation.z = side * 0.24
	Art.ball(chest, Vector3(0, 0.207, -0.161), Vector3(0.073, 0.081, 0.027), Color("#d5b15f"))


func _vinebound() -> void:
	var chest := _socket(&"Chest")
	for side: float in [-1.0, 1.0]:
		_patch(chest, Vector3(0, 0.023, side * 0.145), Vector2(0.38, 0.42), Color("#8f7548"))
		for line: int in range(-2, 3):
			var height := line * 0.064
			var ridge := 0.151 + (2 - absi(line)) * 0.012
			Art.segment(chest, Vector3(-0.171, height, side * ridge), Vector3(0.173, height + 0.035, side * ridge), 0.023, Color("#bda46b"))
		Art.segment(chest, Vector3(-0.186, 0.191, side * 0.163), Vector3(0.179, -0.176, side * 0.172), 0.031, Color("#596a42"))
		Art.segment(chest, Vector3(0.186, 0.191, side * 0.165), Vector3(-0.177, -0.164, side * 0.17), 0.025, Color("#524f32"))
	Art.ball(chest, Vector3(0, 0.016, 0.216), Vector3(0.083, 0.092, 0.035), Color("#8b9154"))
	Art.ball(_socket(&"Hips"), Vector3(0.19, -0.025, 0.069), Vector3(0.144, 0.18, 0.13), Color("#665133"))


func _barkplate() -> void:
	var chest := _socket(&"Chest")
	for side: float in [-1.0, 1.0]:
		_patch(chest, Vector3(0, 0.02, side * 0.138), Vector2(0.47, 0.47), Color("#49352c"))
		for row: int in range(3):
			for column: float in [-1.0, 1.0]:
				var position := Vector3(0.118 * column, 0.163 - row * 0.134, side * (0.165 + row * 0.008))
				var tile := _patch(chest, position, Vector2(0.226, 0.179), Color("#9a5834").lightened(row * 0.056))
				tile.rotation.z = column * (0.105 + row * 0.035)
				Art.segment(tile, Vector3(-0.062, 0.019, 0.017), Vector3(0.063, 0.045, 0.023), 0.006, Color("#da9360"))
	for bone: StringName in [&"UpperArmL", &"UpperArmR"]:
		var shoulder := _socket(bone)
		Art.ball(shoulder, Vector3(0, -0.076, 0.008), Vector3(0.222, 0.21, 0.219), Color("#694634"))
		var pad := _patch(shoulder, Vector3(0, -0.078, 0.099), Vector2(0.196, 0.237), Color("#a96640"))
		pad.rotation.z = -0.12


func _stonebloom() -> void:
	var chest := _socket(&"Chest")
	for side: float in [-1.0, 1.0]:
		_patch(chest, Vector3(0, 0.015, side * 0.148), Vector2(0.45, 0.44), Color("#35484c"))
		for row: int in range(3):
			var y := 0.116 - row * 0.134
			_patch(chest, Vector3(0, y, side * 0.183), Vector2(0.351 - row * 0.052, 0.166), Color("#5a767b").lightened(row * 0.065))
			Art.ball(chest, Vector3(0, y + 0.007, side * 0.222), Vector3(0.072, 0.075, 0.043), Color("#72b6ad"))
	for bone: StringName in [&"UpperArmL", &"UpperArmR"]:
		var shoulder := _socket(bone)
		Art.ball(shoulder, Vector3(0, -0.054, 0.01), Vector3(0.251, 0.217, 0.273), Color("#618087"))
		_patch(shoulder, Vector3(0, -0.051, 0.125), Vector2(0.172, 0.168), Color("#9ec7be"))


func _canopy() -> void:
	var chest := _socket(&"Chest")
	for side: float in [-1.0, 1.0]:
		_patch(chest, Vector3(0, 0.025, side * 0.148), Vector2(0.41, 0.455), Color("#195848"))
		Art.segment(chest, Vector3(0, 0.192, side * 0.174), Vector3(0, -0.189, side * 0.174), 0.018, Color("#b5d98a"))
		for leaf: int in range(6):
			var sign_x := -1.0 if leaf % 2 == 0 else 1.0
			var angle := 0.45 + leaf * 0.08
			var blade := _patch(chest, Vector3(sign_x * 0.076, 0.167 - leaf * 0.05, side * 0.174), Vector2(0.10, 0.197), Color("#53b480").lightened(0.028 * leaf), true)
			blade.rotation.z = -angle * sign_x
	for bone: StringName in [&"UpperArmL", &"UpperArmR"]:
		var shoulder := _socket(bone)
		for leaf: int in range(3):
			_patch(shoulder, Vector3((leaf - 1) * 0.068, -0.109, 0.101), Vector2(0.093, 0.219 - leaf * 0.021), Color("#469966").lightened(0.1 * leaf), true)
		_patch(shoulder, Vector3(0, -0.084, -0.082), Vector2(0.171, 0.217), Color("#469966"), true)
	Art.ball(_socket(&"Hips"), Vector3(0, 0.003, 0.159), Vector3(0.114, 0.103, 0.058), Color("#d1e397"))


# A shallow, ridged panel gives the different materials shape from either camera angle.
func _patch(parent: Node3D, at: Vector3, extent: Vector2, paint: Color, leaf := false) -> MeshInstance3D:
	var ring: Array[Vector2] = [
		Vector2(0.0, 0.50), Vector2(0.38, 0.38), Vector2(0.50, 0.085), Vector2(0.36, -0.32),
		Vector2(0, -0.5), Vector2(-0.36, -0.32), Vector2(-0.50, 0.085), Vector2(-0.38, 0.38),
	]
	var material := StandardMaterial3D.new()
	material.albedo_color = paint
	material.vertex_color_use_as_albedo = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.roughness = 0.94
	var shape := SurfaceTool.new()
	shape.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index: int in range(ring.size()):
		var corner := ring[index] * extent
		var next := ring[(index + 1) % ring.size()] * extent
		var light := Color(1, 1, 1) if index < 4 else Color(0.72, 0.77, 0.68)
		shape.set_color(light)
		shape.add_vertex(Vector3(0, 0, 0.036 if leaf else 0.024))
		shape.set_color(light.darkened(0.07))
		shape.add_vertex(Vector3(corner.x, corner.y, 0))
		shape.add_vertex(Vector3(next.x, next.y, 0))
	shape.generate_normals()
	var mesh := MeshInstance3D.new()
	mesh.mesh = shape.commit()
	mesh.material_override = material
	mesh.position = at
	# Put the ridge on the outside of a front-facing panel.
	if at.z < -0.04:
		mesh.rotation.y = PI
	parent.add_child(mesh)
	return mesh
