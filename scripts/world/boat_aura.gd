@tool
class_name BoatAura
extends Node3D
## Rynka's energy carrying the boat, kept discreet: a soft glow on the water under the hull,
## breathing slowly, a little stronger with speed.

const NO_REFLECTION_LAYER := 3  # render layer the mirror camera ignores (see main.gd)

@export var color := Color("#ff70c8"):
	set(v):
		color = v
		_rebuild()

var _built: Node3D
var _pool_mat: ShaderMaterial
var _strength := 0.0
var _t := 0.0


func _ready() -> void:
	_rebuild()


## Its light's material (main.gd keeps it out of the hull, like the water)
func pool_material() -> ShaderMaterial:
	return _pool_mat


## speed01: 0 = still, 1 = full speed
func update(dt: float, speed01: float) -> void:
	_t += dt
	var target := 0.15 + 0.85 * clampf(speed01, 0.0, 1.0)
	_strength += (target - _strength) * minf(1.0, dt * 2.0)
	var breath := 0.9 + 0.1 * sin(_t * 1.3)  # slow breathing, so it feels alive even when still
	_pool_mat.set_shader_parameter("strength", _strength * breath)


func _rebuild() -> void:
	if not is_inside_tree():
		return
	if _built:
		_built.queue_free()
	_built = Node3D.new()
	add_child(_built)
	# light on the water (not reflected: its reflection would be torn apart by the ripples)
	_pool_mat = ShaderMaterial.new()
	_pool_mat.shader = load("res://shaders/aura_pool.gdshader")
	_pool_mat.set_shader_parameter("color", Vector3(color.r, color.g, color.b))
	_pool_mat.set_shader_parameter("strength", 0.15)
	var pool := MeshUtils.quad(_built, Vector2(3.0, 5.0), _pool_mat, Vector3(0, 0.1, 0))
	pool.rotation.x = -PI / 2.0
	pool.layers = 1 << (NO_REFLECTION_LAYER - 1)
