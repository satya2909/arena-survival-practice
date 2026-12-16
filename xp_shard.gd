extends Node3D

const Geometry = preload("res://geometry.gd")
const ATTRACTION_RANGE := 2.1
const COLLECTION_RANGE := 0.48
const ATTRACTION_SPEED := 13.0

var attracted := false


func _ready() -> void:
	var diamond := Geometry.box(self, Vector3.UP * 0.23, Vector3.ONE * 0.24, Color("#beabff"), true)
	diamond.rotation_degrees = Vector3(35, 45, 35)
	diamond.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func try_collect(target: Vector3, delta: float) -> bool:
	attracted = attracted or position.distance_squared_to(target) <= ATTRACTION_RANGE * ATTRACTION_RANGE
	if not attracted:
		return false

	position = position.move_toward(target, ATTRACTION_SPEED * delta)
	return position.distance_squared_to(target) <= COLLECTION_RANGE * COLLECTION_RANGE
