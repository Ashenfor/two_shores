@tool
class_name River
extends LakeProp
## A stream flowing into the lake. Its course is the child Path3D "Course": draw it in the
## editor from the mouth (first point, on the lake) up to the source (last point).
## On the surface the current runs down to the lake and pushes the boat back;
## in the reflection everything is upside down, so the current runs up and carries the boat.
## The banks are not part of the river: place land (GroundBlob + LakeProp) along it.

@export_range(1.0, 20.0, 0.1, "suffix:m") var width := 5.0:
	set(v):
		width = v
		_rebuild()
@export_range(0.0, 6.0, 0.1, "suffix:m/s") var surface_speed := 2.8  ## down to the lake (boat max is 2.2)
@export_range(0.0, 6.0, 0.1, "suffix:m/s") var reflection_speed := 1.2  ## up to the source
@export_range(0.0, 20.0, 0.5, "suffix:m") var mouth_fade := 4.0  ## the current fades out into the lake
@export var color := Color("#8fdcff"):
	set(v):
		color = v
		_rebuild()

const STREAK_HEIGHT := 0.04   # m above the water
const STEP := 1.0             # m between two rows of the ribbon
const NO_REFLECTION_LAYER := 3

var _mat: ShaderMaterial
var _ribbon: MeshInstance3D
var _course: Path3D


func _ready() -> void:
	super._ready()
	_course = get_node_or_null("Course")
	if _course and _course.curve and Engine.is_editor_hint():
		_course.curve.changed.connect(_rebuild)
	_rebuild()


## The current at `p`, in m/s (zero outside the river)
func flow_at(p: Vector3) -> Vector3:
	if not _course or not _course.curve or _course.curve.point_count < 2:
		return Vector3.ZERO
	var c := _course.curve
	var local := _course.to_local(Vector3(p.x, _course.global_position.y, p.z))
	var off := c.get_closest_offset(local)
	var on := c.sample_baked(off)
	if Vector2(local.x - on.x, local.z - on.z).length() > width * 0.5:
		return Vector3.ZERO
	var ahead := c.sample_baked(minf(off + 0.5, c.get_baked_length()))
	var behind := c.sample_baked(maxf(off - 0.5, 0.0))
	var dir := _course.global_basis * (ahead - behind)
	dir.y = 0.0
	var speed := reflection_speed if in_reflection else -surface_speed
	return dir.normalized() * speed * smoothstep(0.0, maxf(mouth_fade, 0.01), off)


func set_world(reflection: bool) -> void:
	super.set_world(reflection)
	if _mat:  # the streaks turn around with the current
		var speed := reflection_speed if reflection else -surface_speed
		create_tween().tween_method(_set_flow, _mat.get_shader_parameter("flow_speed"), _flow_uv(speed), 1.5)


func _set_flow(v: float) -> void:
	_mat.set_shader_parameter("flow_speed", v)


## m/s along the course -> UV per second for the shader (its flow > 0 runs toward the mouth)
func _flow_uv(speed: float) -> float:
	var length := maxf(_course.curve.get_baked_length(), 1.0)
	return -speed / length


## A flat ribbon of streaks following the course
func _rebuild() -> void:
	if not is_inside_tree() or not _course or not _course.curve:
		return
	var c := _course.curve
	var length := c.get_baked_length()
	if length < 1.0:
		return
	if not _ribbon:
		_ribbon = MeshInstance3D.new()
		_ribbon.layers = 1 << (NO_REFLECTION_LAYER - 1)
		_ribbon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_course.add_child(_ribbon)  # not owned: rebuilt each time, never saved in the scene
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://shaders/flowing_water.gdshader")
		_ribbon.material_override = _mat
	_mat.set_shader_parameter("color", color)
	_mat.set_shader_parameter("length_m", length)
	_mat.set_shader_parameter("width_m", width)
	_mat.set_shader_parameter("flow_speed", _flow_uv(-surface_speed))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var rows := int(ceil(length / STEP))
	for i in rows + 1:
		var off := minf(i * STEP, length)
		var p := c.sample_baked(off)
		var nxt := c.sample_baked(minf(off + 0.5, length))
		var prv := c.sample_baked(maxf(off - 0.5, 0.0))
		var side := (nxt - prv).cross(Vector3.UP).normalized() * width * 0.5
		for k in 2:
			st.set_uv(Vector2(k, off / length))
			st.add_vertex(Vector3(p.x, STREAK_HEIGHT, p.z) + side * (1.0 if k == 0 else -1.0))
	_ribbon.mesh = st.commit()
