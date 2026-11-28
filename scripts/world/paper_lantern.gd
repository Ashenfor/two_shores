class_name PaperLantern
extends LakeProp
## A paper lantern drifting slowly around where it was placed, bobbing a little.
## It moves gently out of the boat's way, so it never fills the camera.

const CLEARANCE := 7.0  # m kept from the boat

@export_range(0.0, 10.0, 0.1, "suffix:m") var drift := 3.0  ## how far it wanders
@export var phase := 0.0

var _home := Vector3.ZERO
var _t := 0.0


func _ready() -> void:
	super()
	_home = position


func _process(dt: float) -> void:
	_t += dt
	var p := _home + Vector3(sin(_t * 0.05 + phase) * drift, sin(_t * 0.6 + phase) * 0.15, cos(_t * 0.04 + phase) * drift)
	var away := Vector2(p.x - Boat.current.x, p.z - Boat.current.z)
	if away.length() < CLEARANCE:
		var push := away.normalized() * (CLEARANCE - away.length()) if away.length() > 0.01 else Vector2(CLEARANCE, 0)
		p.x += push.x
		p.z += push.y
	position = p
