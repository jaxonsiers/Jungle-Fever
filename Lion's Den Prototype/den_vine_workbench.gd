extends CanvasLayer

signal closed

const Upgrades = preload("res://den_vine_upgrades.gd")
const PartArt = preload("res://den_vine_part_art.gd")
const THUMBNAIL_PIXELS := 88
const CELL_WIDTH := 1.05
const GOLD := Color("#ffe0a2")
const INK := Color("#fff3d5")
const MUTED := Color("#c8d0b7")
const DIM := Color("#a3ab97")
const LINE := Color("#53684c")

var _upgrades: Upgrades
var _slot: StringName = &"weave"
var _open := false
var _previous_mouse_mode := Input.MOUSE_MODE_VISIBLE
var _screen: ColorRect
var _inventory: Label
var _stats: Label
var _effects: Label
var _reset: Button
var _slot_buttons: Dictionary = {}
var _cards: Array[Dictionary] = []
var _thumbnails: Dictionary = {}


func _ready() -> void:
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_screen.hide()


func open(upgrades: Upgrades) -> void:
	if _open or upgrades == null:
		return
	_upgrades = upgrades
	_upgrades.changed.connect(refresh)
	_open = true
	_previous_mouse_mode = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_build_thumbnails()
	refresh()
	_screen.show()
	_slot_buttons[_slot].grab_focus()


func close() -> void:
	if not _open:
		return
	_open = false
	_upgrades.changed.disconnect(refresh)
	_upgrades = null
	_screen.hide()
	Input.mouse_mode = _previous_mouse_mode
	closed.emit()


func is_open() -> bool:
	return _open


func _input(event: InputEvent) -> void:
	if _open and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func refresh() -> void:
	if _upgrades == null:
		return
	_inventory.text = "%d / %d upgrades collected" % [_upgrades.unlocked_count(), Upgrades.PARTS.size()]
	for slot: StringName in Upgrades.SLOT_ORDER:
		var button: Button = _slot_buttons[slot]
		var part: Dictionary = _upgrades.get_part(_upgrades.equipped(slot))
		button.text = "%s\n%s" % [Upgrades.SLOT_LABELS[slot], part.get("name", "Stock")]
		button.set_pressed_no_signal(slot == _slot)
	var parts: Array = Upgrades.SLOT_PARTS[_slot]
	var active := _upgrades.equipped(_slot)
	for index: int in range(_cards.size()):
		var id: StringName = parts[index]
		var row := _cards[index]
		var part := _upgrades.get_part(id)
		var owned := _upgrades.has_part(id)
		var equipped := active == id
		row["name"].text = part["name"]
		row["name"].add_theme_color_override("font_color", GOLD if equipped else (INK if owned else DIM))
		row["type"].text = part["type"]
		row["icon"].texture = _thumbnails[id]
		row["icon"].modulate = Color.WHITE if owned else Color(0.67, 0.72, 0.65, 0.86)
		row["description"].text = part["description"]
		row["description"].add_theme_color_override("font_color", MUTED if owned else DIM)
		row["state"].text = "Equipped" if equipped else ("Install" if owned else "Locked")
		row["state"].add_theme_color_override("font_color", GOLD if owned else DIM)
		var button: Button = row["button"]
		button.disabled = not owned
		button.tooltip_text = part["description"] if owned else "Recover this item from a poacher."
		button.set_pressed_no_signal(equipped)
	_reset.disabled = active.is_empty()

	var stats := _upgrades.stats()
	_stats.text = "%d damage per strand   ·   %d %s   ·   %.2fs regrow   ·   %.1f m range" % [
		stats["damage"], stats["strands"], "strand" if stats["strands"] == 1 else "strands",
		stats["cooldown"], stats["range"],
	]
	var extras := PackedStringArray()
	if stats["strands"] > 1:
		extras.append("%.0f° spread" % stats["spread_degrees"])
	if stats["pierce"] > 0:
		extras.append("Pierces %d extra" % stats["pierce"])
	if stats["splash_radius"] > 0.0:
		extras.append("%.1f m burst (%d%% damage)" % [stats["splash_radius"], roundi(stats["splash_multiplier"] * 100.0)])
	if stats["snare_seconds"] > 0.0:
		extras.append("%d%% slow for %.2fs" % [roundi((1.0 - stats["snare_factor"]) * 100.0), stats["snare_seconds"]])
	_effects.text = "   ·   ".join(extras) if not extras.is_empty() else "Equip upgrades to add spread, pierce, burst or slowing."
	var highlight: Color = stats["visual"]["highlight"]
	_effects.add_theme_color_override("font_color", highlight.lerp(INK, 0.24) if not extras.is_empty() else MUTED)


func _build() -> void:
	_screen = ColorRect.new()
	_screen.color = Color(0.035, 0.052, 0.039, 0.83)
	add_child(_screen)
	_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	_screen.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(966, 0)
	panel.add_theme_stylebox_override("panel", _box(Color("#17271e"), Color("#9a8057"), 1, 16, 24))
	center.add_child(panel)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 14)
	panel.add_child(body)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 20)
	body.add_child(head)
	var title := _label("Vine Gun Workbench", 30, GOLD)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	_inventory = _label("", 16, MUTED)
	head.add_child(_inventory)
	var exit := _button("Close  [Esc]")
	exit.custom_minimum_size.x = 122
	exit.pressed.connect(close)
	head.add_child(exit)

	var main := HBoxContainer.new()
	main.add_theme_constant_override("separation", 18)
	body.add_child(main)
	var slots := VBoxContainer.new()
	slots.custom_minimum_size.x = 205
	slots.add_theme_constant_override("separation", 8)
	main.add_child(slots)
	for slot: StringName in Upgrades.SLOT_ORDER:
		var button := _button("")
		button.custom_minimum_size.y = 60
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.toggle_mode = true
		button.pressed.connect(_select_slot.bind(slot))
		slots.add_child(button)
		_slot_buttons[slot] = button
	var space := Control.new()
	space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	slots.add_child(space)
	_reset = _button("Restore stock part")
	_reset.pressed.connect(_clear_selected_slot)
	slots.add_child(_reset)

	var parts := VBoxContainer.new()
	parts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parts.add_theme_constant_override("separation", 7)
	main.add_child(parts)
	for index: int in range(5):
		var button := _button("")
		button.custom_minimum_size.y = 70
		button.toggle_mode = true
		button.pressed.connect(_install.bind(index))
		parts.add_child(button)
		var gutter := MarginContainer.new()
		button.add_child(gutter)
		gutter.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		gutter.mouse_filter = Control.MOUSE_FILTER_IGNORE
		gutter.add_theme_constant_override("margin_left", 13)
		gutter.add_theme_constant_override("margin_right", 13)
		var entry := HBoxContainer.new()
		entry.mouse_filter = Control.MOUSE_FILTER_IGNORE
		entry.add_theme_constant_override("separation", 12)
		gutter.add_child(entry)
		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(62, 62)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		entry.add_child(icon)
		var stack := VBoxContainer.new()
		stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stack.alignment = BoxContainer.ALIGNMENT_CENTER
		stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stack.add_theme_constant_override("separation", 0)
		entry.add_child(stack)
		var top := HBoxContainer.new()
		top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stack.add_child(top)
		var name_label := _label("", 17, INK)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(name_label)
		var state_label := _label("", 15, GOLD)
		top.add_child(state_label)
		var type_label := _label("", 13, Color("#c9ad80"))
		stack.add_child(type_label)
		var description := _label("", 14, MUTED)
		description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		stack.add_child(description)
		_cards.append({
			"button": button, "name": name_label, "state": state_label,
			"description": description, "type": type_label, "icon": icon,
		})

	var readout := PanelContainer.new()
	readout.add_theme_stylebox_override("panel", _box(Color("#111f18"), LINE, 1, 9, 11))
	body.add_child(readout)
	var details := VBoxContainer.new()
	details.add_theme_constant_override("separation", 5)
	readout.add_child(details)
	_stats = _label("", 18, GOLD)
	_effects = _label("", 15, MUTED)
	details.add_child(_stats)
	details.add_child(_effects)


func _build_thumbnails() -> void:
	if not _thumbnails.is_empty():
		return
	var rows := Upgrades.SLOT_ORDER.size()
	var columns := _cards.size()
	var atlas := SubViewport.new()
	atlas.size = Vector2i(columns, rows) * THUMBNAIL_PIXELS
	atlas.transparent_bg = true
	atlas.own_world_3d = true
	atlas.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(atlas)

	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-29, -32, 4)
	light.light_energy = 1.36
	light.light_color = Color("#fff2d6")
	atlas.add_child(light)
	var camera := Camera3D.new()
	camera.position.z = 8.0
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.size = columns * CELL_WIDTH
	var environment := Environment.new()
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#d6e8dc")
	environment.ambient_light_energy = 0.67
	camera.environment = environment
	atlas.add_child(camera)
	camera.make_current()

	for j: int in range(rows):
		var ids: Array = Upgrades.SLOT_PARTS[Upgrades.SLOT_ORDER[j]]
		for i: int in range(columns):
			var id: StringName = ids[i]
			var part := PartArt.create(id)
			var bounds := part.mesh.get_aabb()
			var extent := maxf(bounds.size.x, bounds.size.y)
			part.rotation = Vector3(-0.16, 0.23, 0.0)
			part.scale = Vector3.ONE * (0.82 / extent)
			var center := Vector3(i - (columns - 1) * 0.5, (rows - 1) * 0.5 - j, 0) * CELL_WIDTH
			part.position = center - part.basis * bounds.get_center()
			atlas.add_child(part)
			var tile := AtlasTexture.new()
			tile.atlas = atlas.get_texture()
			tile.region = Rect2(Vector2(i, j) * THUMBNAIL_PIXELS, Vector2.ONE * THUMBNAIL_PIXELS)
			tile.filter_clip = true
			_thumbnails[id] = tile

	# A single render supplies every tab. The atlas stays idle during play.
	atlas.render_target_update_mode = SubViewport.UPDATE_ONCE


func _select_slot(slot: StringName) -> void:
	_slot = slot
	refresh()


func _install(index: int) -> void:
	_upgrades.equip(Upgrades.SLOT_PARTS[_slot][index])
	refresh()


func _clear_selected_slot() -> void:
	_upgrades.clear_slot(_slot)
	_slot_buttons[_slot].grab_focus()


func _label(content: String, size: int, tint: Color) -> Label:
	var label := Label.new()
	label.text = content
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", tint)
	return label


func _button(caption: String) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size.y = 39
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", 15)
	button.add_theme_color_override("font_color", INK)
	button.add_theme_color_override("font_hover_color", GOLD)
	button.add_theme_color_override("font_pressed_color", GOLD)
	button.add_theme_color_override("font_focus_color", GOLD)
	button.add_theme_stylebox_override("normal", _box(Color("#243a2b"), LINE, 1, 8, 10))
	button.add_theme_stylebox_override("hover", _box(Color("#304a36"), Color("#a0a778"), 1, 8, 10))
	button.add_theme_stylebox_override("pressed", _box(Color("#344731"), Color("#d8b676"), 1, 8, 10))
	button.add_theme_stylebox_override("disabled", _box(Color("#1b2b21"), Color("#344537"), 1, 8, 10))
	var focus := _box(Color.TRANSPARENT, Color("#eac88b"), 2, 8, 0)
	button.add_theme_stylebox_override("focus", focus)
	return button


func _box(fill: Color, border: Color, width: int, radius: int, inset: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(width)
	box.set_corner_radius_all(radius)
	box.content_margin_left = inset
	box.content_margin_right = inset
	box.content_margin_top = inset
	box.content_margin_bottom = inset
	return box
