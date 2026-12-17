extends RefCounted

const Fighter = preload("res://player.gd")
const XpShard = preload("res://xp_shard.gd")
const FOLLOW_DISTANCE := 2.8
const DANGER_RANGE := 2.5
const SEARCH_RANGE := 5.0
const TEAM_RANGE := 7.0


static func move_direction(
	bot: Fighter, teammate: Fighter, enemies: Array[Node3D], shards: Array[XpShard]
) -> Vector2:
	var retreat := Vector3.ZERO
	for enemy in enemies:
		var gap := bot.position - enemy.position
		var distance := gap.length()
		if distance > 0.0 and distance < DANGER_RANGE:
			retreat += gap / distance * (DANGER_RANGE - distance)

	# Steer inward when a retreat reaches the arena wall.
	if retreat.length_squared() > 0.01:
		var edge := bot.position + retreat.normalized()
		if absf(edge.x) > Fighter.BOUNDS.x or absf(edge.z) > Fighter.BOUNDS.y:
			var sidestep := Vector3(-retreat.z, 0, retreat.x).normalized()
			if sidestep.dot(-bot.position) < 0.0:
				sidestep = -sidestep
			retreat += sidestep * retreat.length()
		return ground_vector(retreat.normalized())

	var shard_target: XpShard
	var best_distance := SEARCH_RANGE * SEARCH_RANGE
	for shard in shards:
		if teammate.is_alive() and teammate.position.distance_squared_to(shard.position) > TEAM_RANGE * TEAM_RANGE:
			continue
		var distance := bot.position.distance_squared_to(shard.position)
		if distance < best_distance:
			shard_target = shard
			best_distance = distance

	if shard_target:
		return ground_vector(bot.position.direction_to(shard_target.position))

	if teammate.is_alive():
		var toward := teammate.position - bot.position
		var distance := toward.length()
		if distance > FOLLOW_DISTANCE:
			return ground_vector(toward.normalized()) * minf(1.0, distance - FOLLOW_DISTANCE)
		if distance < 1.35:
			return ground_vector(-toward.normalized()) * 0.6

	return Vector2.ZERO


static func ground_vector(direction: Vector3) -> Vector2:
	return Vector2(direction.x, direction.z)
