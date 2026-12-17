extends Node3D

const Arena = preload("res://arena.tscn")
const Player = preload("res://player.gd")
const Chaser = preload("res://chaser.gd")
const Shard = preload("res://xp_shard.gd")
const Hud = preload("res://hud.gd")
const INPUT_INTERVAL := 1.0 / 30.0

var view: Node3D
var hud := Hud.new()
var fighters: Array[Player] = []
var enemy_views: Dictionary[int, Node3D] = {}
var shard_views: Dictionary[int, Node3D] = {}
var active := false
var ended := false
var selecting := false
var submitted_level := 0
var current_level := 1
var input_timer := 0.0
var current_code := ""

var lobby: ColorRect
var endpoint_field: LineEdit
var code_field: LineEdit
var status: Label
var create_button: Button
var join_button: Button
var copy_button: Button
var start_button: Button
var leave_button: Button


func _ready() -> void:
	view = Arena.instantiate()
	view.set("replica", true)
	add_child(view)
	add_child(hud)
	hud.upgrade_selected.connect(send_upgrade)
	hud.menu_requested.connect(back_to_menu)
	hud.update_run(60.0, Player.MAX_HEALTH, Player.MAX_HEALTH, 0, -1)
	hud.update_xp(1, 0, 3)
	build_lobby()

	FriendNetwork.room_changed.connect(on_room_changed)
	FriendNetwork.status_changed.connect(on_status)
	FriendNetwork.match_state.connect(on_match_state)
	var invite := FriendNetwork.browser_query()
	if invite.has("room"):
		code_field.text = invite["room"]
	if invite.has("server"):
		endpoint_field.text = invite["server"]


func build_lobby() -> void:
	var ui := hud.get_child(0) as Control
	leave_button = make_button("Leave room", back_to_menu)
	ui.add_child(leave_button)
	leave_button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	leave_button.offset_left = -146
	leave_button.offset_top = -55
	leave_button.offset_right = -24
	leave_button.offset_bottom = -16
	leave_button.focus_mode = Control.FOCUS_NONE
	leave_button.hide()

	lobby = hud.make_overlay(ui)
	var center := CenterContainer.new()
	lobby.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var card := hud.panel()
	card.custom_minimum_size.x = 496
	center.add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	card.add_child(column)
	column.add_child(hud.label("Play with a Friend", 30, Hud.MINT))
	column.add_child(hud.label("Server address", 13, Hud.DIM))
	endpoint_field = LineEdit.new()
	endpoint_field.max_length = 512
	endpoint_field.text = default_endpoint()
	column.add_child(endpoint_field)
	column.add_child(hud.label("Room code", 13, Hud.DIM))
	code_field = LineEdit.new()
	code_field.max_length = 6
	code_field.placeholder_text = "Enter a friend's code to join"
	code_field.text_submitted.connect(func(_value: String) -> void: join_room())
	column.add_child(code_field)

	var actions := HBoxContainer.new()
	column.add_child(actions)
	create_button = make_button("Create room", create_room)
	join_button = make_button("Join room", join_room)
	for button in [create_button, join_button]:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		actions.add_child(button)

	var room_actions := HBoxContainer.new()
	column.add_child(room_actions)
	copy_button = make_button(
		"Copy invite link" if OS.has_feature("web") else "Copy room code", copy_invite
	)
	start_button = make_button("Start run", func() -> void: FriendNetwork.start_match.rpc_id(1))
	for button in [copy_button, start_button]:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.hide()
		room_actions.add_child(button)
	status = hud.label("Create a room or enter an invite code.", 14, Hud.INK)
	status.custom_minimum_size.x = 458
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(status)
	column.add_child(make_button("Back to menu", back_to_menu))
	lobby.show()
	create_button.grab_focus()


func make_button(title: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = title
	button.custom_minimum_size.y = 38
	button.pressed.connect(action)
	return button


func default_endpoint() -> String:
	if OS.has_feature("web"):
		var location = JavaScriptBridge.get_interface("window").location
		if location.protocol == "https:":
			return "wss://%s/relay-yard" % location.host
	return "ws://127.0.0.1:%d" % FriendNetwork.PORT


func create_room() -> void:
	FriendNetwork.open_room(endpoint_field.text, "")


func join_room() -> void:
	if code_field.text.strip_edges().length() != 6:
		status.text = "Enter the six-character room code."
		return
	FriendNetwork.open_room(endpoint_field.text, code_field.text)


func on_room_changed(code: String, player_count: int, is_host: bool) -> void:
	current_code = code
	code_field.text = code
	endpoint_field.editable = false
	code_field.editable = false
	create_button.hide()
	join_button.hide()
	copy_button.show()
	start_button.visible = is_host
	start_button.disabled = player_count != 2
	status.text = "Room %s  |  %d / 2 players" % [code, player_count]
	if player_count == 1:
		status.text += "  |  Waiting for your friend"
	elif not is_host:
		status.text += "  |  Waiting for the host"
	if start_button.visible and not start_button.disabled:
		start_button.grab_focus()
	else:
		copy_button.grab_focus()


func copy_invite() -> void:
	DisplayServer.clipboard_set(FriendNetwork.invite_link(current_code))
	status.text = "Invite copied." if OS.has_feature("web") else "Room code copied. Share it with the server address."


func on_status(message: String) -> void:
	active = false
	selecting = false
	hud.hide_upgrades()
	leave_button.hide()
	lobby.show()
	status.text = message
	if fighters.is_empty():
		current_code = ""
		endpoint_field.editable = true
		code_field.editable = true
		create_button.show()
		join_button.show()
		copy_button.hide()
		start_button.hide()
		create_button.grab_focus()


func send_upgrade(choice: Hud.Upgrade) -> void:
	if not active or not selecting or submitted_level == current_level:
		return
	submitted_level = current_level
	selecting = false
	hud.hide_upgrades()
	FriendNetwork.submit_upgrade.rpc_id(1, choice)


func _physics_process(delta: float) -> void:
	if not active or ended or not FriendNetwork.connected:
		return
	input_timer -= delta
	if input_timer <= 0.0:
		input_timer = INPUT_INTERVAL
		var direction := Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
		FriendNetwork.submit_move.rpc_id(1, direction)


func _process(delta: float) -> void:
	if not active:
		return
	var weight := 1.0 - exp(-22.0 * delta)
	for fighter in fighters:
		update_transform(fighter, fighter.model, weight)
	for actor in enemy_views.values():
		update_transform(actor, actor, weight)
	for actor in shard_views.values():
		update_transform(actor, actor, weight)


func update_transform(actor: Node3D, facing: Node3D, weight: float) -> void:
	actor.position = actor.position.lerp(actor.get_meta(&"target_position", actor.position), weight)
	facing.rotation.y = lerp_angle(facing.rotation.y, actor.get_meta(&"target_yaw", facing.rotation.y), weight)


func on_match_state(state: Dictionary, seat: int) -> void:
	if ended:
		return
	var members: Array = state["fighters"]
	if not active:
		active = true
		lobby.hide()
		leave_button.show()
		for index in members.size():
			var fighter := Player.new()
			fighter.alternate_color = index != seat
			fighter.position = members[index][0]
			add_child(fighter)
			fighters.append(fighter)

	for index in members.size():
		var row: Array = members[index]
		var fighter := fighters[index]
		fighter.set_meta(&"target_position", row[0])
		fighter.set_meta(&"target_yaw", row[1])
		fighter.visible = row[2] > 0
	sync_actors(enemy_views, state["enemies"], false)
	sync_actors(shard_views, state["shards"], true)
	for shot: Array in state["shots"]:
		view.draw_shot(shot[0], shot[1], int(shot[2]) != seat)

	var remaining: float = state["remaining"]
	hud.update_run(remaining, members[seat][2], Player.MAX_HEALTH, state["kills"], members[1 - seat][2], "FRIEND")
	current_level = state["level"]
	hud.update_xp(current_level, state["xp"], state["goal"])

	var choosing: bool = state["pending"][seat] and submitted_level != current_level
	if choosing and not selecting:
		hud.show_upgrades(current_level, "")
	if choosing:
		hud.upgrade_title.text = "Level %d  /  %ds" % [current_level, ceili(state["upgrade_time"])]
	elif selecting:
		hud.hide_upgrades()
	selecting = choosing

	if state["finished"]:
		ended = true
		leave_button.hide()
		hud.hide_upgrades()
		hud.show_results(state["won"], floori(60.0 - remaining), state["kills"], true)


func sync_actors(actors: Dictionary[int, Node3D], rows: Array, is_shard: bool) -> void:
	var live_ids := {}
	for row: Array in rows:
		var id: int = row[0]
		live_ids[id] = true
		if not actors.has(id):
			var actor: Node3D = Shard.new() if is_shard else Chaser.new()
			actor.position = row[1]
			actor.rotation.y = row[2]
			add_child(actor)
			actors[id] = actor
		actors[id].set_meta(&"target_position", row[1])
		actors[id].set_meta(&"target_yaw", row[2])
	for id in actors.keys():
		if not live_ids.has(id):
			actors[id].queue_free()
			actors.erase(id)


func back_to_menu() -> void:
	FriendNetwork.leave()
	get_tree().change_scene_to_file("res://arena.tscn")
