extends CanvasLayer

signal restart_requested
signal camera_requested
signal menu_requested
signal friend_requested
signal mode_selected(with_bot: bool)
signal upgrade_selected(choice: Upgrade)

enum Upgrade { DAMAGE, FIRE_RATE, MOVEMENT }

const ArenaCamera = preload("res://arena_camera.gd")
const UPGRADE_NAMES := ["Power", "Rapid Fire", "Fleet Feet"]

const INK := Color("#dceeea")
const MINT := Color("#85ebd0")
const DIM := Color("#94b5ba")
const SURFACE := Color("#101e2a")
const BORDER := Color("#385761")
const ALLY := Color("#c7b9ff")
const GOLD := Color("#ffd68f")

var mode_overlay: ColorRect
var solo_button: Button
var bot_button: Button
var menu_button: Button
var camera_button: Button
var run_bar: PanelContainer
var controls_hint: Label
var bot_health_label: Label
var bot_health_bar: ProgressBar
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
	run_bar = bar
	ui.add_child(bar)
	bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	bar.offset_left = 24
	bar.offset_top = 20
	bar.offset_right = -24
	bar.offset_bottom = 108

	var box := HBoxContainer.new()
	bar.add_child(box)
	var left := VBoxContainer.new()
	var middle := VBoxContainer.new()
	var right := VBoxContainer.new()
	for column in [left, middle, right]:
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_child(column)

	left.alignment = BoxContainer.ALIGNMENT_CENTER
	middle.alignment = BoxContainer.ALIGNMENT_CENTER
	right.alignment = BoxContainer.ALIGNMENT_CENTER

	health_label = label("", 13, MINT)
	left.add_child(health_label)
	health_bar = meter(MINT, 178, Control.SIZE_SHRINK_BEGIN)
	left.add_child(health_bar)
	bot_health_label = label("", 13, ALLY)
	left.add_child(bot_health_label)
	bot_health_bar = meter(ALLY, 178, Control.SIZE_SHRINK_BEGIN)
	left.add_child(bot_health_bar)

	middle.add_child(label("TIME LEFT", 11, DIM, HORIZONTAL_ALIGNMENT_CENTER))
	timer_label = label("", 37, INK, HORIZONTAL_ALIGNMENT_CENTER)
	middle.add_child(timer_label)
	kills_label = label("", 15, INK, HORIZONTAL_ALIGNMENT_RIGHT)
	right.add_child(kills_label)
	xp_label = label("", 13, GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	right.add_child(xp_label)
	xp_bar = meter(GOLD, 150, Control.SIZE_SHRINK_END)
	right.add_child(xp_bar)

	var controls := label("WASD / ARROW KEYS TO MOVE   •   WEAPON FIRES AUTOMATICALLY", 13, DIM, HORIZONTAL_ALIGNMENT_CENTER)
	controls_hint = controls
	ui.add_child(controls)
	controls.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	controls.offset_top = -42
	controls.offset_bottom = -16

	camera_button = styled_button("C  /  Tactical")
	camera_button.focus_mode = Control.FOCUS_NONE
	camera_button.pressed.connect(func() -> void: camera_requested.emit())
	ui.add_child(camera_button)
	camera_button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	camera_button.offset_left = 24
	camera_button.offset_right = 180
	camera_button.offset_top = -55
	camera_button.offset_bottom = -16
	hide_run()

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
	restart_button = styled_button("Play again", true)
	restart_button.pressed.connect(func() -> void: restart_requested.emit())
	summary.add_child(restart_button)
	menu_button = styled_button("Change mode")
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
	card.custom_minimum_size.x = 484
	center.add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	card.add_child(column)
	column.add_child(label("Relay Yard", 52, INK))
	column.add_child(label("Survive 60 seconds", 16, DIM))

	solo_button = add_mode(column, "Play Solo", "Take on the waves by yourself.", true)
	solo_button.pressed.connect(func() -> void: mode_selected.emit(false))

	bot_button = add_mode(column, "Play with a Bot", "Fight alongside a computer-controlled teammate.")
	bot_button.pressed.connect(func() -> void: mode_selected.emit(true))

	var friend_button := add_mode(column, "Play with a Friend", "Create or join a two-player room.")
	friend_button.pressed.connect(func() -> void: friend_requested.emit())


func add_mode(parent: VBoxContainer, title: String, detail: String, primary := false) -> Button:
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	parent.add_child(row)
	var button := styled_button(title, primary)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	row.add_child(button)
	row.add_child(label(detail, 14, DIM))
	return button


func show_run() -> void:
	run_bar.show()
	controls_hint.show()
	camera_button.show()


func hide_run() -> void:
	run_bar.hide()
	controls_hint.hide()
	camera_button.hide()


func bind_camera(camera: ArenaCamera) -> void:
	camera_requested.connect(camera.toggle_view)
	camera.view_changed.connect(func(title: String) -> void: camera_button.text = "C  /  " + title)


func meter(tint: Color, width: float, alignment: int) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(width, 6)
	bar.size_flags_horizontal = alignment
	bar.add_theme_stylebox_override("background", style(Color("#253642"), Color("#253642"), 3))
	bar.add_theme_stylebox_override("fill", style(tint, tint, 3))
	return bar


func styled_button(title: String, primary := false) -> Button:
	var button := Button.new()
	button.text = title
	button.custom_minimum_size.y = 40
	button.add_theme_font_size_override("font_size", 16)
	var fill := Color("#184d4b") if primary else Color("#1d303c")
	for state in ["normal", "hover", "pressed", "disabled"]:
		var tone := fill
		match state:
			"hover":
				tone = fill.lightened(0.12)
			"pressed":
				tone = fill.lightened(0.22)
			"disabled":
				tone = Color("#22323a")
		var skin := style(tone, BORDER, 6)
		skin.content_margin_left = 14.0
		skin.content_margin_right = 14.0
		button.add_theme_stylebox_override(state, skin)
	var focus := style(Color.TRANSPARENT, MINT, 6)
	focus.set_border_width_all(2)
	button.add_theme_stylebox_override("focus", focus)
	button.add_theme_color_override("font_color", INK)
	button.add_theme_color_override("font_hover_color", INK)
	button.add_theme_color_override("font_pressed_color", INK)
	button.add_theme_color_override("font_disabled_color", Color("#799298"))
	return button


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
		var button := styled_button(options[choice])
		button.custom_minimum_size.y = 46
		button.pressed.connect(func() -> void: upgrade_selected.emit(choice))
		column.add_child(button)
		upgrade_buttons.append(button)


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	var key_event := event as InputEventKey
	var key := key_event.keycode
	if not upgrade_overlay.visible:
		if camera_button.visible and key_event.physical_keycode == KEY_C and not (
			key_event.ctrl_pressed or key_event.meta_pressed or key_event.alt_pressed
		):
			get_viewport().set_input_as_handled()
			camera_requested.emit()
		return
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
	bot_health_bar.visible = bot_health >= 0
	bot_health_bar.max_value = maximum_health
	bot_health_bar.value = maxi(bot_health, 0)
	var health_detail := "%d / %d" % [bot_health, maximum_health] if bot_health > 0 else "DOWN"
	bot_health_label.text = "%s   %s" % [partner_name, health_detail]
	health_bar.max_value = maximum_health
	health_bar.value = health
	kills_label.text = "%02d  ELIMINATIONS" % kills
	timer_label.add_theme_color_override("font_color", GOLD if seconds <= 10 else INK)


func show_results(won: bool, seconds: int, kills: int, online := false) -> void:
	camera_button.hide()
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
	skin.content_margin_left = 20
	skin.content_margin_right = 20
	skin.content_margin_top = 14
	skin.content_margin_bottom = 14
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
