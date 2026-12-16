extends Node3D

const Geometry = preload("res://geometry.gd")
const ACCELERATION := 14.0
const SPACING := 0.72

var health := 2
var speed := 3.0
var velocity := Vector3.ZERO


func _ready() -> void:
	Geometry.cylinder(self, Vector3(0, 0.31, 0), 0.47, 0.29, 0.55, 5, Color("#d86a53"))
	Geometry.box(self, Vector3(0, 0.59, 0), Vector3(0.53, 0.28, 0.40), Color("#753d41"))
	Geometry.box(self, Vector3(0, 0.62, -0.21), Vector3(0.34, 0.09, 0.035), Color("#ffd496"), true)


func pursue(target: Vector3, neighbors: Array[Node3D], delta: float) -> void:
	var direction := position.direction_to(target)
	var separation := Vector3.ZERO
	for neighbor in neighbors:
		if neighbor == self:
			continue
		var gap := position - neighbor.position
		var distance := gap.length()
		if distance > 0.001 and distance < SPACING:
			separation += gap / distance * (1.0 - distance / SPACING)

	var desired := (direction + separation.limit_length(0.9)).limit_length() * speed
	velocity = velocity.move_toward(desired, ACCELERATION * delta)
	position += velocity * delta
	if direction.length_squared() > 0.001:
		rotation.y = atan2(-direction.x, -direction.z)
