extends CanvasLayer

signal restart_requested

const INK := Color("#dceeea")
const MINT := Color("#85ebd0")
const DIM := Color("#94b5ba")
const SURFACE := Color("#101e2a")
const BORDER := Color("#385761")

var health_label: Label
var timer_label: Label
var kills_label: Label
var health_bar: ProgressBar
var results: CenterContainer
var result_title: Label
var result_detail: Label
var restart_button: Button


func _ready() -> void:
	var ui := Control.new()
	add_child(ui)
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var bar := panel()
	ui.add_child(bar)
	bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	bar.offset_left = 24
	bar.offset_top = 20
	bar.offset_right = -24
	bar.offset_bottom = 91

	var box := HBoxContainer.new()
	bar.add_child(box)
	var left := VBoxContainer.new()
	var middle := VBoxContainer.new()
	var right := VBoxContainer.new()
	for column in [left, middle, right]:
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_child(column)

	left.add_child(label("RELAY YARD", 19, MINT))
	health_label = label("", 12, DIM)
	left.add_child(health_label)
	health_bar = ProgressBar.new()
	health_bar.show_percentage = false
	health_bar.custom_minimum_size = Vector2(138, 4)
	health_bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	health_bar.add_theme_stylebox_override("background", style(BORDER, BORDER, 2))
	health_bar.add_theme_stylebox_override("fill", style(MINT, MINT, 2))
	left.add_child(health_bar)

	timer_label = label("", 29, INK, HORIZONTAL_ALIGNMENT_CENTER)
	middle.add_child(timer_label)
	middle.add_child(label("TIME LEFT", 11, DIM, HORIZONTAL_ALIGNMENT_CENTER))
	kills_label = label("", 23, INK, HORIZONTAL_ALIGNMENT_RIGHT)
	right.add_child(kills_label)
	right.add_child(label("ELIMINATIONS", 11, DIM, HORIZONTAL_ALIGNMENT_RIGHT))

	var controls := label("WASD / ARROW KEYS TO MOVE   •   WEAPON FIRES AUTOMATICALLY", 13, DIM, HORIZONTAL_ALIGNMENT_CENTER)
	ui.add_child(controls)
	controls.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	controls.offset_top = -42
	controls.offset_bottom = -16

	var veil := ColorRect.new()
	veil.color = Color(0.02, 0.04, 0.06, 0.77)
	ui.add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.hide()

	results = CenterContainer.new()
	veil.add_child(results)
	results.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var card := panel()
	card.custom_minimum_size.x = 406
	results.add_child(card)
	var summary := VBoxContainer.new()
	summary.add_theme_constant_override("separation", 14)
	card.add_child(summary)
	result_title = label("", 36, MINT, HORIZONTAL_ALIGNMENT_CENTER)
	result_detail = label("", 17, INK, HORIZONTAL_ALIGNMENT_CENTER)
	summary.add_child(result_title)
	summary.add_child(result_detail)
	restart_button = Button.new()
	restart_button.text = "Play again"
	restart_button.custom_minimum_size.y = 42
	restart_button.pressed.connect(func() -> void: restart_requested.emit())
	summary.add_child(restart_button)


func update_run(remaining: float, health: int, maximum_health: int, kills: int) -> void:
	var seconds := ceili(remaining)
	timer_label.text = "%02d:%02d" % [floori(seconds / 60.0), seconds % 60]
	health_label.text = "HEALTH   %d / %d" % [health, maximum_health]
	health_bar.max_value = maximum_health
	health_bar.value = health
	kills_label.text = "%02d" % kills


func show_results(won: bool, seconds: int, kills: int) -> void:
	result_title.text = "Yard secured" if won else "Signal lost"
	result_detail.text = "%ds survived  /  %d eliminations" % [seconds, kills]
	(results.get_parent() as ColorRect).show()
	restart_button.grab_focus()


func panel() -> PanelContainer:
	var card := PanelContainer.new()
	var skin := style(SURFACE, BORDER, 8)
	skin.content_margin_left = 18
	skin.content_margin_right = 18
	skin.content_margin_top = 10
	skin.content_margin_bottom = 10
	card.add_theme_stylebox_override("panel", skin)
	return card


func style(fill: Color, edge: Color, radius: int) -> StyleBoxFlat:
	var skin := StyleBoxFlat.new()
	skin.bg_color = fill
	skin.border_color = edge
	skin.set_border_width_all(1)
	skin.set_corner_radius_all(radius)
	return skin


func label(
	content: String, size: int, tint: Color, alignment := HORIZONTAL_ALIGNMENT_LEFT
) -> Label:
	var item := Label.new()
	item.text = content
	item.horizontal_alignment = alignment
	item.add_theme_font_size_override("font_size", size)
	item.add_theme_color_override("font_color", tint)
	return item
