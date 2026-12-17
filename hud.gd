extends CanvasLayer

signal restart_requested
signal menu_requested
signal friend_requested
signal mode_selected(with_bot: bool)
signal upgrade_selected(choice: Upgrade)

enum Upgrade { DAMAGE, FIRE_RATE, MOVEMENT }

const UPGRADE_NAMES := ["Power", "Rapid Fire", "Fleet Feet"]

const INK := Color("#dceeea")
const MINT := Color("#85ebd0")
const DIM := Color("#94b5ba")
const SURFACE := Color("#101e2a")
const BORDER := Color("#385761")

var mode_overlay: ColorRect
var solo_button: Button
var bot_button: Button
var menu_button: Button
var bot_health_label: Label
var bot_upgrade_label: Label
var xp_label: Label
var xp_bar: ProgressBar
var upgrade_overlay: ColorRect
var upgrade_title: Label
var upgrade_buttons: Array[Button] = []
var health_label: Label
var timer_label: Label
var kills_label: Label
var health_bar: ProgressBar
var results: CenterContainer
var result_title: Label
var result_detail: Label
var restart_button: Button


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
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
	bar.offset_bottom = 114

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
	bot_health_label = label("", 12, Color("#c7b9ff"))
	left.add_child(bot_health_label)

	timer_label = label("", 29, INK, HORIZONTAL_ALIGNMENT_CENTER)
	middle.add_child(timer_label)
	middle.add_child(label("TIME LEFT", 11, DIM, HORIZONTAL_ALIGNMENT_CENTER))
	kills_label = label("", 23, INK, HORIZONTAL_ALIGNMENT_RIGHT)
	right.add_child(kills_label)
	right.add_child(label("ELIMINATIONS", 11, DIM, HORIZONTAL_ALIGNMENT_RIGHT))
	xp_label = label("", 12, DIM, HORIZONTAL_ALIGNMENT_RIGHT)
	right.add_child(xp_label)
	xp_bar = ProgressBar.new()
	xp_bar.show_percentage = false
	xp_bar.custom_minimum_size = Vector2(138, 4)
	xp_bar.size_flags_horizontal = Control.SIZE_SHRINK_END
	xp_bar.add_theme_stylebox_override("background", style(BORDER, BORDER, 2))
	xp_bar.add_theme_stylebox_override("fill", style(Color("#beabff"), Color("#beabff"), 2))
	right.add_child(xp_bar)

	var controls := label("WASD / ARROW KEYS TO MOVE   •   WEAPON FIRES AUTOMATICALLY", 13, DIM, HORIZONTAL_ALIGNMENT_CENTER)
	ui.add_child(controls)
	controls.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	controls.offset_top = -42
	controls.offset_bottom = -16

	var veil := make_overlay(ui)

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
	menu_button = Button.new()
	menu_button.text = "Change mode"
	menu_button.custom_minimum_size.y = 38
	menu_button.pressed.connect(func() -> void: menu_requested.emit())
	summary.add_child(menu_button)
	build_upgrades(ui)
	build_mode_menu(ui)


func build_mode_menu(parent: Control) -> void:
	mode_overlay = make_overlay(parent)
	var center := CenterContainer.new()
	mode_overlay.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var card := panel()
	card.custom_minimum_size.x = 410
	center.add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	card.add_child(column)
	column.add_child(label("Relay Yard", 36, MINT, HORIZONTAL_ALIGNMENT_CENTER))
	column.add_child(label("Survive 60 seconds", 16, DIM, HORIZONTAL_ALIGNMENT_CENTER))

	solo_button = Button.new()
	solo_button.text = "Play Solo"
	solo_button.custom_minimum_size.y = 44
	solo_button.pressed.connect(func() -> void: mode_selected.emit(false))
	column.add_child(solo_button)

	bot_button = Button.new()
	bot_button.text = "Play with a Bot"
	bot_button.custom_minimum_size.y = 44
	bot_button.pressed.connect(func() -> void: mode_selected.emit(true))
	column.add_child(bot_button)

	var friend_button := Button.new()
	friend_button.text = "Play with a Friend"
	friend_button.custom_minimum_size.y = 44
	friend_button.pressed.connect(func() -> void: friend_requested.emit())
	column.add_child(friend_button)


func show_menu() -> void:
	mode_overlay.show()
	solo_button.grab_focus()


func hide_menu() -> void:
	mode_overlay.hide()


func make_overlay(parent: Control) -> ColorRect:
	var veil := ColorRect.new()
	veil.color = Color(0.02, 0.04, 0.06, 0.82)
	parent.add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.hide()
	return veil


func build_upgrades(parent: Control) -> void:
	upgrade_overlay = make_overlay(parent)
	var center := CenterContainer.new()
	upgrade_overlay.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var card := panel()
	card.custom_minimum_size.x = 436
	center.add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	card.add_child(column)
	upgrade_title = label("", 32, MINT, HORIZONTAL_ALIGNMENT_CENTER)
	column.add_child(upgrade_title)
	column.add_child(label("CHOOSE AN UPGRADE", 13, DIM, HORIZONTAL_ALIGNMENT_CENTER))
	bot_upgrade_label = label("", 13, Color("#c7b9ff"), HORIZONTAL_ALIGNMENT_CENTER)
	column.add_child(bot_upgrade_label)
	var options := {
		Upgrade.DAMAGE: "1   Power   /   +1 damage per shot",
		Upgrade.FIRE_RATE: "2   Rapid Fire   /   20% shorter cooldown",
		Upgrade.MOVEMENT: "3   Fleet Feet   /   +0.9 movement speed",
	}
	for choice: Upgrade in options:
		var button := Button.new()
		button.text = options[choice]
		button.custom_minimum_size.y = 46
		button.pressed.connect(func() -> void: upgrade_selected.emit(choice))
		column.add_child(button)
		upgrade_buttons.append(button)


func _unhandled_key_input(event: InputEvent) -> void:
	if not upgrade_overlay.visible or not event.is_pressed() or event.is_echo():
		return
	var key := (event as InputEventKey).keycode
	if key >= KEY_1 and key <= KEY_3:
		get_viewport().set_input_as_handled()
		upgrade_buttons[key - KEY_1].pressed.emit()


func update_xp(level: int, collected: int, goal: int) -> void:
	xp_label.text = "LV %d   •   %d / %d XP" % [level, collected, goal]
	xp_bar.max_value = goal
	xp_bar.value = collected


func show_upgrades(level: int, bot_upgrade: String) -> void:
	upgrade_title.text = "Level %d" % level
	bot_upgrade_label.visible = not bot_upgrade.is_empty()
	bot_upgrade_label.text = "BOT CHOSE " + bot_upgrade.to_upper()
	upgrade_overlay.show()
	upgrade_buttons[0].grab_focus()


func hide_upgrades() -> void:
	upgrade_overlay.hide()


func update_run(
	remaining: float, health: int, maximum_health: int, kills: int, bot_health: int,
	partner_name := "BOT"
) -> void:
	var seconds := ceili(remaining)
	timer_label.text = "%02d:%02d" % [floori(seconds / 60.0), seconds % 60]
	health_label.text = "YOU   %d / %d" % [health, maximum_health] if health > 0 else "YOU   DOWN"
	bot_health_label.visible = bot_health >= 0
	var health_detail := "%d / %d" % [bot_health, maximum_health] if bot_health > 0 else "DOWN"
	bot_health_label.text = "%s   %s" % [partner_name, health_detail]
	health_bar.max_value = maximum_health
	health_bar.value = health
	kills_label.text = "%02d" % kills


func show_results(won: bool, seconds: int, kills: int, online := false) -> void:
	restart_button.visible = not online
	menu_button.text = "Leave room" if online else "Change mode"
	result_title.text = "Yard secured" if won else "Signal lost"
	result_detail.text = "%ds survived  /  %d eliminations" % [seconds, kills]
	(results.get_parent() as ColorRect).show()
	if online:
		menu_button.grab_focus()
	else:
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
