@tool
class_name Gate
extends Barrier
## A veil of fireflies across a channel: it keeps the way closed until the memory
## `opens_after` is complete, then the fireflies scatter. Keeps the story in order.

@export var opens_after := "jetty"  ## memory_id of the MemoryPlace that opens it
@export var color := Color("#ffe9a8"):
	set(v):
		color = v
		_rebuild()

const LIGHTS_PER_M := 2.2
const VEIL_HEIGHT := 2.4  # m

var is_open := false
var _lights: Array[MeshInstance3D] = []
var _base: Array[Vector3] = []
var _t := 0.0


func is_blocking() -> bool:
	return not is_open


## Called by main.gd when a memory is complete
func open() -> void:
	if is_open:
		return
	is_open = true
	for i in _lights.size():  # they scatter upward and fade
		var l := _lights[i]
		var tw := create_tween().set_parallel()
		var to := l.position + Vector3(randf_range(-3, 3), randf_range(4, 9), randf_range(-3, 3))
		tw.tween_property(l, "position", to, randf_range(2.5, 4.5)).set_trans(Tween.TRANS_SINE)
		tw.tween_property(l, "transparency", 1.0, 4.0)


func _process(dt: float) -> void:
	if is_open or _lights.is_empty():
		return
	_t += dt
	for i in _lights.size():  # a gentle hovering
		_lights[i].position = _base[i] + Vector3(sin(_t * 0.7 + i) * 0.15, sin(_t * 1.1 + i * 1.7) * 0.2, 0)


func _rebuild() -> void:
	if not is_inside_tree():
		return
	for l in _lights:
		l.queue_free()
	_lights.clear()
	_base.clear()
	var mat := MeshUtils.glow_material(color, 0.85)
	var rng := RandomNumberGenerator.new()
	rng.seed = 17
	for i in int(width * LIGHTS_PER_M):
		var p := Vector3(rng.randf_range(-0.5, 0.5) * width, rng.randf_range(0.3, VEIL_HEIGHT), rng.randf_range(-0.3, 0.3))
		var l := MeshUtils.quad(self, Vector2.ONE * rng.randf_range(0.25, 0.5), mat, p)  # not owned: never saved
		_lights.append(l)
		_base.append(p)
