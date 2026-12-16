extends Node3D

const Geometry = preload("res://geometry.gd")
const BASE_SPEED := 7.2
const BOUNDS := Vector2(12.0, 8.0)

var speed := BASE_SPEED
var model := Node3D.new()


func _ready() -> void:
	bind_movement()
	add_child(model)
	Geometry.cylinder(model, Vector3(0, 0.38, 0), 0.31, 0.50, 0.65, 6, Color("#5ebdb8"))
	Geometry.box(model, Vector3(0, 0.77, 0), Vector3(0.45, 0.28, 0.37), Color("#b7e7dd"))
	Geometry.box(model, Vector3(0, 0.78, -0.195), Vector3(0.34, 0.10, 0.035), Color("#0c3d4c"), true)
	Geometry.box(model, Vector3(0.38, 0.43, -0.26), Vector3(0.17, 0.17, 0.62), Color("#347378"))


func _physics_process(delta: float) -> void:
	var input := Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
	position.x = clampf(position.x + input.x * speed * delta, -BOUNDS.x, BOUNDS.x)
	position.z = clampf(position.z + input.y * speed * delta, -BOUNDS.y, BOUNDS.y)
	if input.length_squared() > 0.0:
		model.rotation.y = lerp_angle(model.rotation.y, atan2(-input.x, -input.y), minf(1.0, delta * 16.0))


func bind_movement() -> void:
	var bindings := {
		&"move_left": [KEY_A, KEY_LEFT],
		&"move_right": [KEY_D, KEY_RIGHT],
		&"move_up": [KEY_W, KEY_UP],
		&"move_down": [KEY_S, KEY_DOWN],
	}
	for action in bindings:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for code in bindings[action]:
			var event := InputEventKey.new()
			event.physical_keycode = code
			InputMap.action_add_event(action, event)
