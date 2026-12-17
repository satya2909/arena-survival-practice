extends Camera3D

signal view_changed(title: String)

const VIEWS := ["Tactical", "Angled"]
const PITCHES := [64.0, 39.0]
const HEIGHTS := [24.0, 18.8]
const MINIMUM_WIDTH := 30.0
const TARGET := Vector3(0.0, 0.0, -0.75)
const DISTANCE := 25.0

var view_index := 0
var blend := 0.0
var transition: Tween


func _ready() -> void:
	get_viewport().size_changed.connect(refresh)
	refresh()


func toggle_view() -> void:
	select_view(1 - view_index)


func select_view(index: int, animate := true) -> void:
	view_index = index
	if transition and transition.is_valid():
		transition.kill()
	if animate:
		transition = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		transition.tween_method(apply_blend, blend, float(index), 0.35)
	else:
		apply_blend(float(index))
	view_changed.emit(VIEWS[index])


func apply_blend(value: float) -> void:
	blend = value
	refresh()


func refresh() -> void:
	var pitch := deg_to_rad(lerpf(PITCHES[0], PITCHES[1], blend))
	var bounds := get_viewport().get_visible_rect().size
	var aspect := bounds.x / maxf(bounds.y, 1.0)
	var height := lerpf(HEIGHTS[0], HEIGHTS[1], blend)
	size = maxf(height, MINIMUM_WIDTH / maxf(aspect, 0.1))
	position = TARGET + Vector3(0.0, sin(pitch), cos(pitch)) * DISTANCE
	rotation = Vector3(-pitch, 0.0, 0.0)
