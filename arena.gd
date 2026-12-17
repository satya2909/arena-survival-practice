extends Node3D

const Geometry = preload("res://geometry.gd")
const Player = preload("res://player.gd")
const LIMIT := Player.BOUNDS
const BotPilot = preload("res://bot_pilot.gd")
const Chaser = preload("res://chaser.gd")
const Hud = preload("res://hud.gd")
const XpShard = preload("res://xp_shard.gd")
const RUN_LENGTH := 60.0
const RESTART_MODE := &"relay_yard_restart_with_bot"
const COOP_SPAWN_INTERVAL_SCALE := 0.78
const CONTACT_RANGE_SQUARED := 0.75 * 0.75

var chasers: Array[Node3D] = []
var elapsed := 0.0
var bot: Player
var guest: Player
var dedicated_match := false
var replica := false
var friend_inputs := [Vector2.ZERO, Vector2.ZERO]
var input_deadlines := [0, 0]
var pending_upgrades := [false, false]
var upgrade_time := 0.0
var recent_shots: Array = []
var won_run := false
var fighters: Array[Player] = []
var started := false
var level := 1
var xp := 0
var xp_goal := 3
var choosing_upgrade := false
var shards: Array[XpShard] = []
var kills := 0
var spawn_timer := 0.65
var spawn_count := 0
var spawn_offset := 0
var finished := false
var hud := Hud.new()

@onready var player: Player = $Player


func _ready() -> void:
	spawn_offset = randi_range(0, 3)
	if dedicated_match or FriendNetwork.serving:
		hud.free()
		return

	build_yard()
	if replica:
		hud.free()
		player.hide()
		return

	var invite := FriendNetwork.browser_query()
	if invite.has("room") and not FriendNetwork.invite_consumed:
		FriendNetwork.invite_consumed = true
		open_friend_game.call_deferred()
		return
	add_child(hud)
	hud.bind_camera($Camera3D)
	hud.mode_selected.connect(start_run)
	hud.friend_requested.connect(open_friend_game)
	hud.menu_requested.connect(restart_to_menu)
	hud.restart_requested.connect(restart_run)
	hud.upgrade_selected.connect(apply_upgrade)
	hud.update_xp(level, xp, xp_goal)
	update_hud()
	if get_tree().has_meta(RESTART_MODE):
		var restart_with_bot: bool = get_tree().get_meta(RESTART_MODE)
		get_tree().remove_meta(RESTART_MODE)
		start_run(restart_with_bot)
	else:
		hud.show_menu()


func open_friend_game() -> void:
	get_tree().change_scene_to_file("res://friend_game.tscn")


func start_friend_match() -> void:
	started = true
	player.position.x = -1.25
	guest = Player.new()
	guest.alternate_color = true
	guest.position.x = 1.25
	add_child(guest)
	fighters.append(player)
	fighters.append(guest)


func set_friend_input(seat: int, direction: Vector2) -> void:
	friend_inputs[seat] = direction
	input_deadlines[seat] = Time.get_ticks_msec() + 350


func choose_friend_upgrade(seat: int, choice: Hud.Upgrade) -> void:
	if not choosing_upgrade or not pending_upgrades[seat]:
		return
	pending_upgrades[seat] = false
	upgrade_fighter(fighters[seat], choice)
	choosing_upgrade = pending_upgrades.has(true)


func friend_snapshot() -> Dictionary:
	var members := []
	for fighter in fighters:
		members.append([fighter.position, fighter.model.rotation.y, fighter.health])
	var enemies := []
	for enemy in chasers:
		enemies.append([enemy.get_instance_id(), enemy.position, enemy.rotation.y])
	var tokens := []
	for shard in shards:
		tokens.append([shard.get_instance_id(), shard.position, 0.0])
	var shots := recent_shots
	recent_shots = []
	return {
		"fighters": members, "enemies": enemies, "shards": tokens, "shots": shots,
		"remaining": RUN_LENGTH - elapsed, "kills": kills, "xp": xp, "level": level,
		"goal": xp_goal, "pending": pending_upgrades.duplicate(), "upgrade_time": upgrade_time,
		"finished": finished, "won": won_run
	}


func start_run(with_bot: bool) -> void:
	if started:
		return
	started = true
	fighters.append(player)
	if with_bot:
		player.position.x = -1.25
		bot = Player.new()
		bot.is_bot = true
		bot.position.x = 1.25
		add_child(bot)
		fighters.append(bot)
	hud.hide_menu()
	hud.show_run()
	update_hud()


func update_hud() -> void:
	hud.update_run(
		RUN_LENGTH - elapsed, player.health, Player.MAX_HEALTH, kills,
		bot.health if bot else -1
	)


func build_yard() -> void:
	var floor_color := Color("#233943")
	var track_color := Color("#40565e")
	var steel := Color("#17232e")
	var circuit := Color("#4b837e")
	var marker := Color("#e0ad65")
	Geometry.box(self, Vector3(0, -0.5, 0), Vector3(27, 0.8, 19), steel)
	Geometry.box(self, Vector3(0, -0.1, 0), Vector3(25, 0.2, 17), floor_color)
	for x in range(-10, 11, 2):
		var line := Geometry.box(self, Vector3(x, 0.010, 0), Vector3(0.025, 0.004, 16), track_color, true)
		line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for z in range(-6, 7, 2):
		var line := Geometry.box(self, Vector3(0, 0.013, z), Vector3(24, 0.004, 0.025), track_color, true)
		line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	for side in [-1, 1]:
		Geometry.box(self, Vector3(0, 0.02, side * 8.2), Vector3(24.5, 0.03, 0.10), circuit, true)
		Geometry.box(self, Vector3(side * 12.3, 0.02, 0), Vector3(0.10, 0.03, 16.4), circuit, true)
		for lane in [-1, 1]:
			var corner := Vector3(side * 12.65, 0.23, lane * 8.55)
			Geometry.box(self, corner, Vector3(0.6, 0.6, 0.6), steel)
			Geometry.box(self, corner + Vector3.UP * 0.30, Vector3(0.48, 0.06, 0.48), marker, true)

	var landing_pad: MeshInstance3D = Geometry.cylinder(
		self, Vector3(0, 0.018, 0), 1.5, 1.5, 0.018, 8, circuit
	)
	landing_pad.rotation_degrees.y = 22.5
	var center: MeshInstance3D = Geometry.cylinder(
		self, Vector3(0, 0.031, 0), 1.37, 1.37, 0.018, 8, floor_color
	)
	center.rotation_degrees.y = 22.5
	landing_pad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	center.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _physics_process(delta: float) -> void:
	if not started or finished:
		return
	if choosing_upgrade:
		if dedicated_match:
			upgrade_time -= delta
			if upgrade_time <= 0.0:
				for seat in fighters.size():
					choose_friend_upgrade(seat, Hud.Upgrade.DAMAGE)
		return

	elapsed = minf(RUN_LENGTH, elapsed + delta)
	spawn_timer -= delta
	if spawn_timer <= 0.0:
		spawn_chaser()
		spawn_timer = lerpf(2.3, 0.62, elapsed / RUN_LENGTH)
		if fighters.size() == 2:
			spawn_timer *= COOP_SPAWN_INTERVAL_SCALE

	if dedicated_match:
		var now := Time.get_ticks_msec()
		for seat in fighters.size():
			if fighters[seat].is_alive() and now < input_deadlines[seat]:
				fighters[seat].move(friend_inputs[seat], delta)
	elif player.is_alive():
		player.move(Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down"), delta)
	if bot and bot.is_alive():
		bot.move(BotPilot.move_direction(bot, player, chasers, shards), delta)

	for fighter in fighters:
		if not fighter.is_alive():
			continue
		fighter.shot_timer -= delta
		fighter.hit_timer -= delta
		if fighter.shot_timer <= 0.0:
			fire_at_nearest(fighter)

	for enemy: Chaser in chasers:
		var target := nearest_survivor(enemy.position)
		if target == null:
			break
		enemy.pursue(target.position, chasers, delta)
		for fighter in fighters:
			if enemy.position.distance_squared_to(fighter.position) < CONTACT_RANGE_SQUARED:
				fighter.take_contact_hit()

	if not dedicated_match:
		update_hud()
	var team_alive := nearest_survivor(Vector3.ZERO) != null
	if not team_alive or elapsed >= RUN_LENGTH:
		finish_run(team_alive)
		return
	collect_shards(delta)


func nearest_survivor(from: Vector3) -> Player:
	var nearest: Player
	var best_distance := INF
	for fighter in fighters:
		if not fighter.is_alive():
			continue
		var squared_distance := from.distance_squared_to(fighter.position)
		if squared_distance < best_distance:
			best_distance = squared_distance
			nearest = fighter
	return nearest


func spawn_chaser() -> void:
	var enemy := Chaser.new()
	var side := (spawn_offset + spawn_count) % 4
	spawn_count += 1
	if side < 2:
		var edge := LIMIT.x if side == 0 else -LIMIT.x
		enemy.position = Vector3(edge, 0, randf_range(-LIMIT.y, LIMIT.y))
	else:
		var edge := LIMIT.y if side == 2 else -LIMIT.y
		enemy.position = Vector3(randf_range(-LIMIT.x, LIMIT.x), 0, edge)

	enemy.speed = lerpf(2.7, 4.4, elapsed / RUN_LENGTH) + randf_range(-0.18, 0.18)
	add_child(enemy)
	chasers.append(enemy)


func fire_at_nearest(shooter: Player) -> void:
	var target: Chaser
	var distance_limit := 7.5 * 7.5
	for enemy: Chaser in chasers:
		var distance := shooter.position.distance_squared_to(enemy.position)
		if distance < distance_limit:
			target = enemy
			distance_limit = distance

	if target == null:
		return

	shooter.shot_timer = shooter.shot_interval
	var from := shooter.position + Vector3.UP * 0.47
	var toward := target.position + Vector3.UP * 0.44
	if dedicated_match:
		recent_shots.append([from, toward, shooter != player])
	else:
		draw_shot(from, toward, shooter.is_bot)
	target.health -= shooter.shot_damage
	if target.health <= 0:
		drop_shard(target.position)
		chasers.erase(target)
		target.queue_free()
		kills += 1


func drop_shard(at: Vector3) -> void:
	var shard := XpShard.new()
	shard.position = at
	add_child(shard)
	shards.append(shard)


func collect_shards(delta: float) -> void:
	for index in range(shards.size() - 1, -1, -1):
		var shard := shards[index]
		var collector := nearest_survivor(shard.position)
		if collector == null or not shard.try_collect(collector.position, delta):
			continue
		shards.remove_at(index)
		shard.queue_free()
		xp += 1

		if xp >= xp_goal:
			xp -= xp_goal
			xp_goal += 2
			level += 1
			if dedicated_match:
				for seat in fighters.size():
					pending_upgrades[seat] = fighters[seat].is_alive()
				choosing_upgrade = true
				upgrade_time = 8.0
				return

			var bot_upgrade := ""
			if bot and bot.is_alive():
				var choice := ((level - 2) % Hud.UPGRADE_NAMES.size()) as Hud.Upgrade
				upgrade_fighter(bot, choice)
				bot_upgrade = Hud.UPGRADE_NAMES[choice]

			if player.is_alive():
				choosing_upgrade = true
				get_tree().paused = true
				hud.update_xp(level, xp, xp_goal)
				hud.show_upgrades(level, bot_upgrade)
				return

		if not dedicated_match:
			hud.update_xp(level, xp, xp_goal)


func apply_upgrade(choice: Hud.Upgrade) -> void:
	if not choosing_upgrade or finished:
		return

	upgrade_fighter(player, choice)
	choosing_upgrade = false
	hud.hide_upgrades()
	get_tree().paused = false


func upgrade_fighter(fighter: Player, choice: Hud.Upgrade) -> void:
	match choice:
		Hud.Upgrade.DAMAGE:
			fighter.shot_damage += 1
		Hud.Upgrade.FIRE_RATE:
			fighter.shot_interval *= 0.8
			fighter.shot_timer = minf(fighter.shot_timer, fighter.shot_interval)
		Hud.Upgrade.MOVEMENT:
			fighter.speed += 0.9


func draw_shot(from: Vector3, toward: Vector3, from_bot: bool) -> void:
	var distance := from.distance_to(toward)
	if distance < 0.02:
		return
	var tint := Color("#c7b9ff") if from_bot else Color("#a2ffe2")
	var tracer := Geometry.box(self, from.lerp(toward, 0.5), Vector3(0.055, 0.055, distance), tint, true)
	tracer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tracer.look_at(toward)
	var flash := create_tween()
	flash.tween_property(tracer, "scale", Vector3(0.1, 0.1, 1), 0.12)
	flash.tween_callback(tracer.queue_free)


func finish_run(won: bool) -> void:
	finished = true
	won_run = won
	if not dedicated_match:
		hud.show_results(won, floori(elapsed), kills)


func restart_run() -> void:
	get_tree().set_meta(RESTART_MODE, bot != null)
	restart_to_menu()


func restart_to_menu() -> void:
	get_tree().reload_current_scene()
