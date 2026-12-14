extends CanvasLayer

const GOLD := Color("#ffe0a2")
const TEXT := Color("#fff3d5")
const MUTED := Color("#c8d0b7")

var _objective_panel: Panel
var _objective: Label
var _round_detail: Label
var _prompt: Label
var _prompt_panel: Panel
var _subtitle: Label
var _subtitle_panel: Panel
var _reticle: Label
var _lens: ColorRect
var _controls: Label
var _fight_panel: Panel
var _health: Label
var _shelter: Label
var _health_bar: ProgressBar
var _boss_panel: Panel
var _boss_name: Label
var _boss_status: Label
var _boss_health: Label
var _boss_bar: ProgressBar
var _previous_hud: Array = []
var _previous_boss: Array = []
var _previous_fight: Array = []


func _ready() -> void:
	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_lens = ColorRect.new()
	_lens.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_lens)
	_lens.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;

void fragment() {
	vec2 offset = (UV - vec2(0.5)) * vec2(1.1, 1.36);
	float edge = smoothstep(0.43, 0.56, length(offset));
	COLOR = vec4(0.05, 0.07, 0.055, edge);
}"""
	var lens_material := ShaderMaterial.new()
	lens_material.shader = shader
	_lens.material = lens_material
	_lens.hide()

	_objective_panel = _panel(root, Vector2.ZERO, Rect2(24, 24, 432, 115))
	_label(_objective_panel, Vector2(16, 12), Vector2(400, 22), "JUNGLE FEVER", 15, GOLD)
	_label(_objective_panel, Vector2(16, 33), Vector2(400, 32), "Lion's Den", 25, TEXT)
	_objective = _label(_objective_panel, Vector2(16, 72), Vector2(400, 30), "", 17, MUTED)
	_round_detail = _label(_objective_panel, Vector2(16, 101), Vector2(400, 28), "", 15, GOLD)
	_round_detail.hide()

	_fight_panel = _panel(root, Vector2(1, 0), Rect2(-282, 24, 258, 104))
	_health = _label(_fight_panel, Vector2(15, 11), Vector2(230, 25), "", 17, TEXT)
	_health_bar = ProgressBar.new()
	_health_bar.position = Vector2(16, 41)
	_health_bar.max_value = 100
	_health_bar.show_percentage = false
	_health_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var track := StyleBoxFlat.new()
	track.bg_color = Color("#39443a")
	track.set_corner_radius_all(4)
	var fill := track.duplicate() as StyleBoxFlat
	fill.bg_color = Color("#9cce75")
	_health_bar.add_theme_stylebox_override("background", track)
	_health_bar.add_theme_stylebox_override("fill", fill)
	_fight_panel.add_child(_health_bar)
	_health_bar.size = Vector2(226, 9)
	_shelter = _label(_fight_panel, Vector2(15, 60), Vector2(230, 29), "", 16, MUTED)
	_fight_panel.hide()

	_boss_panel = _panel(root, Vector2(0.5, 0), Rect2(-169, 24, 338, 99))
	_boss_name = _label(_boss_panel, Vector2(15, 8), Vector2(308, 30), "", 20, TEXT)
	_boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_bar = ProgressBar.new()
	_boss_bar.position = Vector2(16, 41)
	_boss_bar.show_percentage = false
	_boss_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var boss_fill := track.duplicate() as StyleBoxFlat
	boss_fill.bg_color = Color("#df8970")
	_boss_bar.add_theme_stylebox_override("background", track)
	_boss_bar.add_theme_stylebox_override("fill", boss_fill)
	_boss_panel.add_child(_boss_bar)
	_boss_bar.size = Vector2(306, 11)
	_boss_status = _label(_boss_panel, Vector2(16, 57), Vector2(226, 27), "", 15, GOLD)
	_boss_health = _label(_boss_panel, Vector2(235, 57), Vector2(87, 27), "", 15, TEXT)
	_boss_health.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_boss_panel.hide()

	_subtitle_panel = _panel(root, Vector2(0.5, 1), Rect2(-358, -178, 716, 58))
	_subtitle = _label(_subtitle_panel, Vector2(12, 0), Vector2(692, 58), "", 18, TEXT)
	_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_subtitle_panel.hide()

	_prompt_panel = _panel(root, Vector2(0.5, 1), Rect2(-224, -108, 448, 52))
	_prompt = _label(_prompt_panel, Vector2.ZERO, Vector2(448, 52), "", 19, GOLD)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt_panel.hide()

	_controls = _label(root, Vector2.ZERO, Vector2(750, 27), "", 14, TEXT)
	_controls.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	_controls.offset_left = 26
	_controls.offset_right = 776
	_controls.offset_top = -39
	_controls.offset_bottom = -12
	_controls.add_theme_constant_override("outline_size", 5)
	_controls.add_theme_color_override("font_outline_color", Color("#1a211c"))
	_reticle = _label(root, Vector2.ZERO, Vector2(30, 30), "+", 26, TEXT)
	_reticle.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_reticle.offset_left = -15
	_reticle.offset_right = 15
	_reticle.offset_top = -15
	_reticle.offset_bottom = 15
	_reticle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_reticle.add_theme_constant_override("outline_size", 4)
	_reticle.add_theme_color_override("font_outline_color", Color("#1a211c"))
	_reticle.hide()


func update_hud(
	objective: String, prompt: String, caption: String, peeking: bool, armed: bool, round_detail := ""
) -> void:
	var state := [objective, prompt, caption, peeking, armed, round_detail, Input.mouse_mode]
	if state == _previous_hud:
		return
	_previous_hud = state
	_objective.text = objective
	_round_detail.text = round_detail
	_round_detail.visible = not round_detail.is_empty()
	_objective_panel.offset_bottom = 162 if _round_detail.visible else 139
	_prompt.text = prompt
	_prompt_panel.visible = not prompt.is_empty()
	_subtitle.text = caption
	_subtitle_panel.visible = not caption.is_empty()
	_lens.visible = peeking
	_objective_panel.visible = not peeking
	_reticle.visible = armed and not peeking
	_controls.visible = not peeking
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		_controls.text = "Click to aim    WASD Move    Shift Sprint    C Slide    Space Jump    E Use    F Vine    M Menu" if armed else \
			"Click to look    WASD Move    Shift Sprint    C Slide    Space Jump    E Use    M Menu"
	elif armed:
		_controls.text = "WASD Move    Shift Sprint    C Slide    Space Jump    E Use    Click Vine    Q Roar    Esc Mouse    M Menu"
	else:
		_controls.text = "WASD Move    Shift Sprint    C Slide    Space Jump    E Use    Esc Mouse    M Menu"


func update_fight(show_panel: bool, health: int, integrity: int, closed: bool, threatened: bool) -> void:
	var state := [show_panel, health, integrity, closed, threatened]
	if state == _previous_fight:
		return
	_previous_fight = state
	_fight_panel.visible = show_panel
	if not show_panel:
		return
	_health.text = "Guardian HP  ·  %d / 100" % health
	_health_bar.value = health
	var status := "Secured" if closed else "Open gate"
	if threatened:
		status = "Under attack"
	_shelter.text = "%s  ·  Shelter %d%%" % [status, integrity]
	_shelter.modulate = Color("#ffac92") if threatened else Color.WHITE


func update_boss(title: String, hp: int, max_hp: int, status: String) -> void:
	var state := [title, hp, max_hp, status]
	if state == _previous_boss:
		return
	_previous_boss = state
	_boss_panel.visible = not title.is_empty()
	if not _boss_panel.visible:
		return
	_boss_name.text = title
	_boss_bar.max_value = max_hp
	_boss_bar.value = hp
	_boss_status.text = status
	_boss_health.text = "%d / %d" % [hp, max_hp]


func _panel(parent: Control, anchor: Vector2, bounds: Rect2) -> Panel:
	var panel := Panel.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(panel)
	panel.anchor_left = anchor.x
	panel.anchor_right = anchor.x
	panel.anchor_top = anchor.y
	panel.anchor_bottom = anchor.y
	panel.offset_left = bounds.position.x
	panel.offset_top = bounds.position.y
	panel.offset_right = bounds.end.x
	panel.offset_bottom = bounds.end.y
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.09, 0.13, 0.105, 0.91)
	style.border_color = Color(0.7, 0.59, 0.38, 0.8)
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	panel.add_theme_stylebox_override("panel", style)
	return panel


func _label(parent: Control, at: Vector2, extent: Vector2, text: String, size: int, ink: Color) -> Label:
	var label := Label.new()
	label.position = at
	label.size = extent
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.text = text
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", ink)
	parent.add_child(label)
	return label
