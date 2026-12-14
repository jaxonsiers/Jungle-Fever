extends CanvasLayer

signal selected(mode: String, cpu: bool)

const GOLD := Color("#ffda84")
const MINT := Color("#91efba")
var solo := false
var options := VBoxContainer.new()
var profile := ConfigFile.new()


func _ready() -> void:
	layer = 8
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var veil := ColorRect.new()
	add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color("#041c19ff"), Color("#061e1bee"), Color("#061e1b00")])
	gradient.offsets = PackedFloat32Array([0, 0.32, 0.78])
	var image := GradientTexture2D.new()
	image.gradient = gradient
	var shade := TextureRect.new()
	shade.texture = image
	veil.color = Color.TRANSPARENT
	veil.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(options)
	options.position = Vector2(58, 48)
	options.add_theme_constant_override("separation", 10)
	_line("L I O N ’ S   D E N     /     0 1", 15, MINT)
	_line("JUNGLE FEVER", 56, GOLD)
	profile.load("user://jungle.cfg")
	var cleared := int(profile.get_value("story", "round", 0))
	_line("Choose your path", 20, Color.WHITE)
	if cleared > 0:
		_choice("Continue    ·    Round %d" % (cleared + 1), "resume")
	_choice("New story    /    The stolen cub" if cleared else "Story    /    The stolen cub", "story")
	_choice("Den Defense    /    Survive the waves", "defense")
	_choice("Apex Trials    /    Mirror duel", "duel")
	_choice("The Hunt    /    Rescue relay", "hunt")
	_choice("Boss Rush    /    Beat the clock", "rush")
	var toggle := _button("Rival    ·    Player 2    ·    Switch to CPU")
	toggle.pressed.connect(func() -> void:
		solo = not solo
		toggle.text = "Rival    ·    CPU    ·    Switch to Player 2" if solo else "Rival    ·    Player 2    ·    Switch to CPU"
	)
	_line("Duel & Hunt   /   One keyboard or practice against CPU", 15, MINT)
	var score := float(profile.get_value("records", "rush", 0.0))
	if score > 0:
		_line("Boss Rush best    %.2f s" % score, 16, GOLD)


func _line(value: String, size: int, ink: Color) -> void:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", ink)
	options.add_child(label)


func _button(title: String) -> Button:
	var button := Button.new()
	options.add_child(button)
	button.text = title
	button.custom_minimum_size = Vector2(460, 50)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.add_theme_font_size_override("font_size", 19)
	for state: String in ["normal", "hover", "pressed", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("#143c34ed") if state == "normal" else Color("#29634e")
		style.border_width_left = 4
		style.border_color = GOLD if state != "normal" else MINT
		style.content_margin_left = 18
		style.set_corner_radius_all(6)
		button.add_theme_stylebox_override(state, style)
	return button


func _choice(title: String, mode: String) -> void:
	var button := _button(title)
	button.pressed.connect(func() -> void:
		if mode == "story" and profile.has_section("story") and button.text == title:
			button.text = "Start over?    Click again to confirm"
			return
		selected.emit(mode, solo)
	)
