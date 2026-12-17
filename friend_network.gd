extends Node

signal status_changed(message: String)
signal room_changed(code: String, player_count: int, is_host: bool)
signal match_state(state: Dictionary, seat: int)

const PORT := 8910
const SNAPSHOT_INTERVAL := 1.0 / 15.0
const ROOM_LIMIT := 8
const CODE_ALPHABET := "23456789ABCDEFGHJKLMNPQRSTUVWXYZ"


class Room:
	var peers: Array[int] = []
	var arena: Node3D
	var expires_at := Time.get_ticks_msec() + 300_000


var serving := false
var endpoint := ""
var invite_consumed := false
var rooms: Dictionary[String, Room] = {}
var peer_rooms: Dictionary[int, String] = {}
var snapshot_timer := 0.0
var request_deadline := 0
var requested_code := ""
var connected := false


func _ready() -> void:
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	multiplayer.peer_disconnected.connect(_on_peer_left)

	var args := OS.get_cmdline_user_args()
	if "--serve" not in args or OS.has_feature("web"):
		return
	serving = true
	var port := PORT
	var port_flag := args.find("--port")
	if port_flag >= 0 and port_flag + 1 < args.size():
		port = args[port_flag + 1].to_int()
	var server := WebSocketMultiplayerPeer.new()
	var error := server.create_server(port)
	if error != OK:
		push_error("Friend room server failed: " + error_string(error))
		get_tree().quit(1)
		return
	multiplayer.multiplayer_peer = server
	print("Relay Yard room server listening on port %d" % port)


func open_room(url: String, code: String) -> void:
	leave()
	endpoint = url.strip_edges()
	requested_code = code.strip_edges().to_upper()
	if not endpoint.begins_with("ws://") and not endpoint.begins_with("wss://"):
		status_changed.emit("Enter a ws:// or wss:// server address.")
		return
	var peer := WebSocketMultiplayerPeer.new()
	var error := peer.create_client(endpoint)
	if error != OK:
		status_changed.emit("Could not connect: " + error_string(error))
		return
	multiplayer.multiplayer_peer = peer
	request_deadline = Time.get_ticks_msec() + 8_000
	status_changed.emit("Connecting to the room server...")


func leave() -> void:
	connected = false
	request_deadline = 0
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()


func _on_connected() -> void:
	connected = true
	request_room.rpc_id(1, requested_code)


func _on_connection_failed() -> void:
	leave()
	status_changed.emit("Could not connect to the room server.")


func _on_server_disconnected() -> void:
	leave()
	status_changed.emit("Disconnected from the room server.")


func _process(delta: float) -> void:
	if not serving:
		if request_deadline > 0 and Time.get_ticks_msec() >= request_deadline:
			leave()
			status_changed.emit("The room server did not respond.")
		return

	snapshot_timer -= delta
	if snapshot_timer > 0.0:
		return
	snapshot_timer = SNAPSHOT_INTERVAL
	for code in rooms.keys():
		var room: Room = rooms[code]
		if room.arena and room.arena.finished and room.expires_at == 0:
			room.expires_at = Time.get_ticks_msec() + 60_000
		if room.expires_at != 0 and Time.get_ticks_msec() >= room.expires_at:
			close_room(code, "The room expired.")
			continue
		if room.arena:
			var state: Dictionary = room.arena.friend_snapshot()
			for index in room.peers.size():
				var peer_id := room.peers[index]
				if peer_is_open(peer_id):
					receive_match.rpc_id(peer_id, state, index)


@rpc("any_peer", "call_remote", "reliable")
func request_room(code: String) -> void:
	if not serving:
		return
	var peer_id := multiplayer.get_remote_sender_id()
	if peer_rooms.has(peer_id):
		return

	if code.is_empty():
		if rooms.size() >= ROOM_LIMIT:
			room_error.rpc_id(peer_id, "Server is full.")
			return
		code = make_room_code()
		rooms[code] = Room.new()
	elif not rooms.has(code):
		room_error.rpc_id(peer_id, "Room code was not found.")
		return

	var room: Room = rooms[code]
	if room.arena or room.peers.size() >= 2:
		room_error.rpc_id(peer_id, "The room already has two players or a match is running.")
		return

	peer_rooms[peer_id] = code
	room.peers.append(peer_id)
	for index in room.peers.size():
		receive_room.rpc_id(room.peers[index], code, room.peers.size(), index == 0)


func make_room_code() -> String:
	var code := ""
	while code.is_empty() or rooms.has(code):
		code = ""
		for value in Crypto.new().generate_random_bytes(6):
			code += CODE_ALPHABET[value % CODE_ALPHABET.length()]
	return code


@rpc("any_peer", "call_remote", "reliable")
func start_match() -> void:
	if not serving:
		return
	var peer_id := multiplayer.get_remote_sender_id()
	var room := room_for(peer_id)
	if room == null or room.peers.size() != 2 or room.peers[0] != peer_id or room.arena:
		return

	var scene := load("res://arena.tscn") as PackedScene
	room.arena = scene.instantiate()
	room.arena.set("dedicated_match", true)
	add_child(room.arena)
	room.expires_at = 0
	room.arena.start_friend_match()


@rpc("any_peer", "call_remote", "reliable")
func submit_move(direction: Vector2) -> void:
	if not serving or not direction.is_finite():
		return
	var peer_id := multiplayer.get_remote_sender_id()
	var room := room_for(peer_id)
	if room and room.arena:
		room.arena.set_friend_input(room.peers.find(peer_id), direction.limit_length())


@rpc("any_peer", "call_remote", "reliable")
func submit_upgrade(choice: int) -> void:
	if not serving or choice < 0 or choice > 2:
		return
	var peer_id := multiplayer.get_remote_sender_id()
	var room := room_for(peer_id)
	if room and room.arena:
		room.arena.choose_friend_upgrade(room.peers.find(peer_id), choice)


func peer_is_open(peer_id: int) -> bool:
	if not multiplayer.get_peers().has(peer_id):
		return false
	var transport := multiplayer.multiplayer_peer as WebSocketMultiplayerPeer
	var peer := transport.get_peer(peer_id)
	return peer != null and peer.get_ready_state() == WebSocketPeer.STATE_OPEN


func room_for(peer_id: int) -> Room:
	return rooms.get(peer_rooms.get(peer_id, ""))


func _on_peer_left(peer_id: int) -> void:
	if serving and peer_rooms.has(peer_id):
		close_room(peer_rooms[peer_id], "Your friend left the room.", peer_id)


func close_room(code: String, reason: String, departed := 0) -> void:
	var room: Room = rooms[code]
	for peer_id in room.peers:
		peer_rooms.erase(peer_id)
		if peer_id != departed and peer_is_open(peer_id):
			room_error.rpc_id(peer_id, reason)
	if room.arena:
		room.arena.queue_free()
	rooms.erase(code)


@rpc("authority", "call_remote", "reliable")
func room_error(message: String) -> void:
	request_deadline = 0
	status_changed.emit(message)


@rpc("authority", "call_remote", "reliable")
func receive_room(code: String, player_count: int, is_host: bool) -> void:
	request_deadline = 0
	room_changed.emit(code, player_count, is_host)


@rpc("authority", "call_remote", "reliable")
func receive_match(state: Dictionary, seat: int) -> void:
	match_state.emit(state, seat)


func browser_query() -> Dictionary:
	var result := {}
	if OS.has_feature("web"):
		var location = JavaScriptBridge.get_interface("window").location
		var query: String = location.search
		for pair in query.trim_prefix("?").split("&", false):
			var fields := pair.split("=", true, 1)
			if fields.size() == 2:
				result[fields[0]] = fields[1].uri_decode()
	return result


func invite_link(code: String) -> String:
	if OS.has_feature("web"):
		var location = JavaScriptBridge.get_interface("window").location
		return "%s%s?room=%s&server=%s" % [
			location.origin, location.pathname, code.uri_encode(), endpoint.uri_encode()
		]
	return code
