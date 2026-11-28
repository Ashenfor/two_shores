@tool
class_name Waterfall
extends Barrier
## A curtain of water falling across a river (for example from a stone arch).
## On the surface it blocks the way; in the reflection the water rises, the curtain parts
## in the middle and the boat can pass. Its local X axis runs across the river.

@export_range(0.5, 10.0, 0.1, "suffix:m") var height := 2.6:
	set(v):
		height = v
		_rebuild()
@export_range(0.1, 5.0, 0.1, "suffix:m/s") var fall_speed := 2.4
@export var color := Color("#a8e6ff"):
	set(v):
		color = v
		_rebuild()

var _mat: ShaderMaterial
var _curtain: MeshInstance3D


func is_blocking() -> bool:
	return not in_reflection and is_visible_in_tree()


func set_world(reflection: bool) -> void:
	super.set_world(reflection)
	if not _mat:
		return
	var tw := create_tween().set_parallel()
	tw.tween_method(func(v: float): _mat.set_shader_parameter("flow_speed", v),
		_mat.get_shader_parameter("flow_speed"), _flow(reflection), 1.5)
	tw.tween_method(func(v: float): _mat.set_shader_parameter("opening", v),
		_mat.get_shader_parameter("opening"), 1.0 if reflection else 0.0, 2.0)


## UV per second: falling on the surface, rising in the reflection
func _flow(reflection: bool) -> float:
	return (1.0 if reflection else -1.0) * fall_speed / height  # quad UV.y = 0 is the top


func _rebuild() -> void:
	if not is_inside_tree():
		return
	if not _curtain:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://shaders/flowing_water.gdshader")
		_curtain = MeshInstance3D.new()
		_curtain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_curtain.material_override = _mat
		add_child(_curtain)  # not owned: rebuilt each time, never saved in the scene
	var q := QuadMesh.new()
	q.size = Vector2(width, height)
	_curtain.mesh = q
	_curtain.position = Vector3(0, height * 0.5, 0)
	_mat.set_shader_parameter("color", color)
	_mat.set_shader_parameter("intensity", 0.9)
	_mat.set_shader_parameter("length_m", height)
	_mat.set_shader_parameter("width_m", width)
	_mat.set_shader_parameter("end_fade", 0.4)
	_mat.set_shader_parameter("flow_speed", _flow(in_reflection))
	_mat.set_shader_parameter("opening", 1.0 if in_reflection else 0.0)
