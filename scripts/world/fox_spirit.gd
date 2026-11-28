@tool
class_name FoxSpirit
extends Node3D
## Rynka as a fox spirit (model: Quaternius "Fox", CC0): a see-through body of pink light.
## Others drive it: RynkaGuide makes it run ahead of the boat, main.gd makes it leap
## toward the next place after a memory. Animations: "Idle", "Gallop", "Gallop_Jump",
## "Jump_ToIdle", "Walk" (from the model).

@export var color := Color("#ff70c8"):
	set(v):
		color = v
		if _mat:
			_mat.set_shader_parameter("color", color)
@export_range(0.3, 3.0, 0.05, "suffix:m") var body_length := 1.9  ## nose to tail tip

const MODEL := "res://assets/characters/fox/fox.glb"
const LOOPING := ["Idle", "Idle_2", "Gallop", "Walk"]
const TAIL_STIFFNESS := 0.9   # low: the tail swings widely
const TAIL_DRAG := 0.25
const TAIL_GRAVITY := 0.4     # the tail droops a little when it lags behind
const EAR_STIFFNESS := 2.5    # ears are firmer: they only flick
const EAR_DRAG := 0.45

var opacity := 1.0:
	set(v):
		opacity = clampf(v, 0.0, 1.0)
		if _mat:
			_mat.set_shader_parameter("opacity", opacity)
		visible = opacity > 0.01

var _anim: AnimationPlayer
var _mat: ShaderMaterial
var _current := ""


func _ready() -> void:
	var model: Node3D = load(MODEL).instantiate()
	add_child(model)  # not owned: rebuilt each time, never saved in the scene
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/fox_spirit.gdshader")
	_mat.set_shader_parameter("color", color)
	var size := Vector3.ZERO
	for m in model.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).material_override = _mat
		(m as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		size = size.max((m as MeshInstance3D).get_aabb().size * (m as Node3D).global_transform.basis.get_scale())
	var longest := maxf(size.x, size.z)
	if longest > 0.0:
		model.scale = Vector3.ONE * body_length / longest
	_anim = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if _anim:
		for a in LOOPING:
			if _anim.has_animation(a):
				_anim.get_animation(a).loop_mode = Animation.LOOP_LINEAR
	var skeleton := model.find_children("*", "Skeleton3D", true, false)
	if not skeleton.is_empty() and not Engine.is_editor_hint():
		_add_springs(skeleton[0] as Skeleton3D)
	play("Idle")


## The tail and the ears follow the body with a little delay, like real fur:
## they swing behind her when she leaps and bounce when she lands
func _add_springs(skeleton: Skeleton3D) -> void:
	var springs := SpringBoneSimulator3D.new()
	skeleton.add_child(springs)
	springs.mutable_bone_axes = true  # they follow the animation, and add their swing to it
	springs.setting_count = 3
	var chains := [["Tail1", "Tail8"], ["Ear1.L", "Ear4.L"], ["Ear1.R", "Ear4.R"]]
	for i in chains.size():
		springs.set_root_bone_name(i, chains[i][0])
		springs.set_end_bone_name(i, chains[i][1])
		springs.set_extend_end_bone(i, true)
		springs.set_end_bone_length(i, 0.2)
		var tail: bool = i == 0
		springs.set_stiffness(i, TAIL_STIFFNESS if tail else EAR_STIFFNESS)  # how fast it comes back
		springs.set_drag(i, TAIL_DRAG if tail else EAR_DRAG)  # how fast the swing calms down
		springs.set_gravity(i, TAIL_GRAVITY if tail else 0.0)


func play(anim: String, speed := 1.0) -> void:
	if not _anim or not _anim.has_animation(anim):
		return
	_anim.speed_scale = speed
	if anim != _current or not _anim.is_playing():
		_current = anim
		_anim.play(anim, 0.25)


## Plays an animation from its start, sped up or slowed down to last `duration` seconds
func play_over(anim: String, duration: float) -> void:
	if not _anim or not _anim.has_animation(anim):
		return
	_current = anim
	_anim.speed_scale = _anim.get_animation(anim).length / maxf(duration, 0.05)
	_anim.play(anim, 0.1)
	_anim.seek(0.0, true)


## Plays an animation over and over, each round lasting `duration` seconds (one leap after another)
func play_loop_over(anim: String, duration: float) -> void:
	if not _anim or not _anim.has_animation(anim):
		return
	var a := _anim.get_animation(anim)
	a.loop_mode = Animation.LOOP_LINEAR
	_anim.speed_scale = a.length / maxf(duration, 0.05)
	if _current != anim:
		_current = anim
		_anim.play(anim, 0.2)
		_anim.seek(0.0, true)


## Faces a point on the water (turns around its up axis only)
func face(p: Vector3) -> void:
	var d := Vector3(p.x - global_position.x, 0, p.z - global_position.z)
	if d.length() > 0.01:
		rotation.y = atan2(d.x, d.z)  # the model looks along +Z


## Tilts the nose up (> 0) or down (< 0), to follow a jump's arc
func set_pitch(angle: float) -> void:
	rotation.x = -angle
