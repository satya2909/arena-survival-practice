extends Node3D

const Geometry = preload("res://geometry.gd")
const LIMIT := Vector2(12.0, 8.0)

const Player = preload("res://player.gd")
const Chaser = preload("res://chaser.gd")
const Hud = preload("res://hud.gd")
const XpShard = preload("res://xp_shard.gd")
const RUN_LENGTH := 60.0
const MAX_HEALTH := 5

var chasers: Array[Node3D] = []
var elapsed := 0.0
var health := MAX_HEALTH
var level := 1
var xp := 0
var xp_goal := 3
var shot_damage := 1
var shot_interval := 0.44
var choosing_upgrade := false
var shards: Array[XpShard] = []
var kills := 0
var spawn_timer := 0.65
var shot_timer := 0.0
var hit_timer := 0.0
var spawn_count := 0
var spawn_offset := 0
var finished := false
var hud := Hud.new()

@onready var player: Player = $Player


func _ready() -> void:
	build_yard()
	spawn_offset = randi_range(0, 3)
	add_child(hud)
	hud.restart_requested.connect(restart_run)
	hud.upgrade_selected.connect(apply_upgrade)
	hud.update_xp(level, xp, xp_goal)
	hud.update_run(RUN_LENGTH, health, MAX_HEALTH, kills)


func build_yard() -> void:
	var floor_color := Color("#233943")
	var track_color := Color("#38545c")
	var steel := Color("#17232e")
	var circuit := Color("#4b837e")
	var marker := Color("#e0ad65")
	Geometry.box(self, Vector3(0, -0.5, 0), Vector3(27, 0.8, 19), steel)
	Geometry.box(self, Vector3(0, -0.1, 0), Vector3(25, 0.2, 17), floor_color)
	for x in range(-10, 11, 2):
		Geometry.box(self, Vector3(x, 0.008, 0), Vector3(0.025, 0.014, 16), track_color)
	for z in range(-6, 7, 2):
		Geometry.box(self, Vector3(0, 0.009, z), Vector3(24, 0.014, 0.025), track_color)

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
	Geometry.cylinder(self, Vector3(0, 0.031, 0), 1.37, 1.37, 0.018, 8, floor_color)


func _physics_process(delta: float) -> void:
	if finished or choosing_upgrade:
		return

	elapsed = minf(RUN_LENGTH, elapsed + delta)
	spawn_timer -= delta
	shot_timer -= delta
	hit_timer -= delta

	if spawn_timer <= 0.0:
		spawn_chaser()
		spawn_timer = lerpf(2.3, 0.62, elapsed / RUN_LENGTH)
	if shot_timer <= 0.0:
		fire_at_nearest()

	var touched := false
	for enemy: Chaser in chasers:
		enemy.pursue(player.position, chasers, delta)
		touched = touched or enemy.position.distance_squared_to(player.position) < 0.75 * 0.75
	if touched and hit_timer <= 0.0:
		health -= 1
		hit_timer = 0.85
		player.scale = Vector3.ONE * 0.78
		var recoil := create_tween()
		recoil.tween_property(player, "scale", Vector3.ONE, 0.23)

	hud.update_run(RUN_LENGTH - elapsed, health, MAX_HEALTH, kills)
	if health <= 0 or elapsed >= RUN_LENGTH:
		finish_run(health > 0)
		return
	collect_shards(delta)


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


func fire_at_nearest() -> void:
	var target: Chaser
	var distance_limit := 7.5 * 7.5
	for enemy: Chaser in chasers:
		var distance := player.position.distance_squared_to(enemy.position)
		if distance < distance_limit:
			target = enemy
			distance_limit = distance

	if target == null:
		return

	shot_timer = shot_interval
	draw_shot(player.position + Vector3.UP * 0.47, target.position + Vector3.UP * 0.44)
	target.health -= shot_damage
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
		if not shard.try_collect(player.position, delta):
			continue
		shards.remove_at(index)
		shard.queue_free()
		xp += 1

		if xp >= xp_goal:
			xp -= xp_goal
			xp_goal += 2
			level += 1
			choosing_upgrade = true
			get_tree().paused = true
			hud.update_xp(level, xp, xp_goal)
			hud.show_upgrades(level)
			return

		hud.update_xp(level, xp, xp_goal)


func apply_upgrade(choice: Hud.Upgrade) -> void:
	if not choosing_upgrade or finished:
		return

	match choice:
		Hud.Upgrade.DAMAGE:
			shot_damage += 1
		Hud.Upgrade.FIRE_RATE:
			shot_interval *= 0.8
			shot_timer = minf(shot_timer, shot_interval)
		Hud.Upgrade.MOVEMENT:
			player.speed += 0.9
		_:
			return

	choosing_upgrade = false
	hud.hide_upgrades()
	get_tree().paused = false


func draw_shot(from: Vector3, toward: Vector3) -> void:
	var distance := from.distance_to(toward)
	if distance < 0.02:
		return
	var tracer := Geometry.box(self, from.lerp(toward, 0.5), Vector3(0.055, 0.055, distance), Color("#a2ffe2"), true)
	tracer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tracer.look_at(toward)
	var flash := create_tween()
	flash.tween_property(tracer, "scale", Vector3(0.1, 0.1, 1), 0.12)
	flash.tween_callback(tracer.queue_free)


func finish_run(won: bool) -> void:
	finished = true
	player.set_physics_process(false)
	hud.show_results(won, floori(elapsed), kills)


func restart_run() -> void:
	get_tree().reload_current_scene()
