class_name FloatingRock
extends LakeProp
## A rock floating in the sky of the reflection: it turns slowly and drifts up and down.

@export var spin := Vector2(0.05, 0.1)  ## turning speed around x and y (rad/s)
@export_range(0.0, 5.0, 0.1, "suffix:m") var bob := 0.8  ## how far it drifts up and down
@export var phase := 0.0

var _base_y := 0.0
var _t := 0.0


func _ready() -> void:
	super()
	_base_y = position.y


func _process(dt: float) -> void:
	if not is_visible_in_tree():
		return
	_t += dt
	rotation.x += spin.x * dt
	rotation.y += spin.y * dt
	position.y = _base_y + sin(_t * 0.3 + phase) * bob
