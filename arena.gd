extends Node3D

const Geometry = preload("res://geometry.gd")
const LIMIT := Vector2(12.0, 8.0)

@onready var player = $Player


func _ready() -> void:
	build_yard()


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
