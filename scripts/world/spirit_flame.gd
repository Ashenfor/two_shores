@tool
class_name SpiritFlame
extends Node3D
## A small living flame: the shape of a soul (Hender, Rynka...). Its base is at the
## node's position. Stylised flame shape (flame.gdshader), a few rising sparks,
## a soft glow and a flickering light. Change the colours in the inspector.

@export var color := Color("#36f0d2"):
	set(v):
		color = v
		_rebuild()
@export var spark_color := Color(0, 0, 0, 0):  ## leave transparent: a paler version of the flame
	set(v):
		spark_color = v
		_rebuild()
@export_range(0.0, 4.0, 0.05) var energy := 1.0  ## strength of its light
@export var size := Vector2(0.6, 0.9):  ## width and height of the flame (m)
	set(v):
		size = v
		_rebuild()
@export var flame_seed := 0.0:  ## different values, so two flames never move alike
	set(v):
		flame_seed = v
		_rebuild()
@export_range(0, 20) var render_layer := 0:  ## 0 = normal; other layers are used for Rynka (see Boat)
	set(v):
		render_layer = v
		_rebuild()
@export var light_enabled := true:
	set(v):
		light_enabled = v
		if _light:
			_light.visible = v

var _built: Node3D
@export var fox := false:  ## Rynka: two fox ears and a tail of light
	set(v):
		fox = v
		_rebuild()

const TAIL_PUFFS := 9      # glowing puffs making the tail
const WAG_TIME := 1.6      # seconds a wag lasts

var _light: OmniLight3D
var _t := 0.0
var _tail: Array[MeshInstance3D] = []
var _wag := 0.0
var _tail_show := 0.0
var motion := 0.0  ## 0..1, set by the boat: her tail shows while she moves


func _ready() -> void:
	_rebuild()


func _process(dt: float) -> void:
	if Engine.is_editor_hint() or _light == null:
		return
	_t += dt
	_light.light_energy = energy * (0.9 + 0.1 * sin(_t * 11.0) * sin(_t * 6.1 + 1.3))
	if not _tail.is_empty():  # the tail sways slowly; a wag is quicker and wider
		_wag = maxf(0.0, _wag - dt / WAG_TIME)
		var speed := 1.3 + _wag * 7.0
		var amp := 0.06 + _wag * 0.12
		_tail_show = move_toward(_tail_show, clampf(motion * 1.2 + _wag, 0.0, 1.0), dt * 1.5)
		for i in _tail.size():
			var u := float(i) / (_tail.size() - 1)
			_tail[i].position = _tail_point(u) + Vector3(sin(_t * speed - u * 2.2) * amp * u * 2.0, 0, 0)
			_tail[i].transparency = 1.0 - _tail_show * (1.0 - u * 0.3)
			_tail[i].visible = _tail_show > 0.01


## Rynka's tail moves, as if she were laughing
func wag() -> void:
	_wag = 1.0


## The tail's resting curve: from behind the flame's base, sweeping back and curling up
func _tail_point(u: float) -> Vector3:
	var h := size.y
	return Vector3(0, h * (0.12 + 0.55 * u * u), h * (0.15 + 0.6 * u))


func _rebuild() -> void:
	if not is_inside_tree():
		return
	if _built:
		_built.queue_free()
	_built = Node3D.new()
	add_child(_built)
	var sc := spark_color if spark_color.a > 0.0 else color.lerp(Color.WHITE, 0.5)
	# soft glow behind, then the flame on top
	MeshUtils.quad(_built, Vector2(1.4, 1.4) * size.y / 0.9, MeshUtils.glow_material(color, 0.2), Vector3(0, size.y * 0.27, 0))
	var fm := ShaderMaterial.new()
	fm.shader = load("res://shaders/flame.gdshader")
	fm.set_shader_parameter("color", Vector3(color.r, color.g, color.b))
	fm.set_shader_parameter("seed", flame_seed)
	fm.set_shader_parameter("ears", 1.0 if fox else 0.0)
	fm.render_priority = 1
	MeshUtils.quad(_built, size, fm, Vector3(0, size.y / 2.0, 0))
	# a few sparks drifting up from the tip (world space: they trail behind when moving)
	var sparks := GPUParticles3D.new()
	sparks.amount = 6
	sparks.lifetime = 1.6
	sparks.preprocess = 1.6
	sparks.position = Vector3(0, size.y * 0.55, 0)
	sparks.visibility_aabb = AABB(Vector3(-1, -0.5, -1), Vector3(2, 3, 2))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.05
	pm.direction = Vector3.UP
	pm.spread = 25.0
	pm.initial_velocity_min = 0.2
	pm.initial_velocity_max = 0.45
	pm.gravity = Vector3(0, 0.15, 0)
	pm.scale_min = 0.6
	pm.scale_max = 1.0
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 0))
	grad.set_color(1, Color(1, 1, 1, 0))
	grad.add_point(0.1, Color(1, 1, 1, 1))
	grad.add_point(0.5, Color(1, 1, 1, 0.8))
	var gt := GradientTexture1D.new()
	gt.gradient = grad
	pm.color_ramp = gt
	sparks.process_material = pm
	var spark_mat := ShaderMaterial.new()
	spark_mat.shader = load("res://shaders/firefly.gdshader")
	spark_mat.set_shader_parameter("color", sc)
	spark_mat.set_shader_parameter("intensity", 1.6)
	var q := QuadMesh.new()
	q.size = Vector2(0.06, 0.06)
	q.material = spark_mat
	sparks.draw_pass_1 = q
	_built.add_child(sparks)
	_light = OmniLight3D.new()
	_light.position = Vector3(0, size.y * 0.35, 0)
	_light.light_color = color
	_light.light_energy = energy
	_light.omni_range = 6.0
	_light.omni_attenuation = 1.6
	_light.visible = light_enabled
	_built.add_child(_light)
	_tail.clear()
	if fox:
		_add_fox_features()
	if render_layer > 0:
		for v in _built.find_children("*", "VisualInstance3D", true, false):
			(v as VisualInstance3D).layers = 1 << (render_layer - 1)


## The ears are drawn by the flame itself (shader "ears"); the tail is a few soft puffs
## that only show while she moves (motion) or laughs (wag)
func _add_fox_features() -> void:
	var h := size.y
	var tm := MeshUtils.glow_material(color.lerp(Color.WHITE, 0.15), 0.35)
	for i in TAIL_PUFFS:  # puffs getting bigger, then a pale tip, like a fox's brush
		var u := float(i) / (TAIL_PUFFS - 1)
		var s := h * (0.14 + 0.16 * sin(u * PI * 0.85))
		var mat := tm if u < 0.85 else MeshUtils.glow_material(color.lerp(Color.WHITE, 0.6), 0.45)
		var q := MeshUtils.quad(_built, Vector2.ONE * s, mat, _tail_point(u))
		q.transparency = 1.0
		_tail.append(q)
