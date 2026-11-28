@tool
class_name BoatAura
extends Node3D
## Rynka's energy carrying the boat, kept discreet: a soft light on the water under the
## hull and a few thin streaks of light rising and left behind. Stronger with speed.

const NO_REFLECTION_LAYER := 3  # render layer the mirror camera ignores (see main.gd)

@export var color := Color("#ff70c8"):
	set(v):
		color = v
		_rebuild()

var _built: Node3D
var _pool_mat: ShaderMaterial
var _streaks: GPUParticles3D
var _strength := 0.0
var _t := 0.0


func _ready() -> void:
	_rebuild()


## speed01: 0 = still, 1 = full speed
func update(dt: float, speed01: float) -> void:
	_t += dt
	var target := 0.15 + 0.85 * clampf(speed01, 0.0, 1.0)
	_strength += (target - _strength) * minf(1.0, dt * 2.0)
	var breath := 0.9 + 0.1 * sin(_t * 1.3)  # slow breathing, so it feels alive even when still
	_pool_mat.set_shader_parameter("strength", _strength * breath)
	_streaks.amount_ratio = 0.3 + 0.7 * _strength  # a few streaks even when still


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
	var pool := MeshUtils.quad(_built, Vector2(3.4, 5.4), _pool_mat, Vector3(0, 0.1, 0))
	pool.rotation.x = -PI / 2.0
	pool.layers = 1 << (NO_REFLECTION_LAYER - 1)
	# thin streaks rising around the hull (world space: left behind when the boat moves)
	_streaks = GPUParticles3D.new()
	_streaks.amount = 12
	_streaks.lifetime = 1.4
	_streaks.position = Vector3(0, 0.15, 0)
	_streaks.scale = Vector3(1.0, 1.0, 2.4)  # stretch the emission ring along the boat
	_streaks.visibility_aabb = AABB(Vector3(-6, -2, -6), Vector3(12, 6, 12))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_axis = Vector3.UP
	pm.emission_ring_radius = 0.75
	pm.emission_ring_inner_radius = 0.6
	pm.emission_ring_height = 0.1
	pm.direction = Vector3.UP
	pm.spread = 5.0
	pm.initial_velocity_min = 0.4
	pm.initial_velocity_max = 0.9
	pm.gravity = Vector3.ZERO
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.6
	pm.turbulence_noise_scale = 3.0
	pm.turbulence_influence_min = 0.03
	pm.turbulence_influence_max = 0.08
	pm.scale_min = 0.6
	pm.scale_max = 1.2
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 0))
	grad.set_color(1, Color(1, 1, 1, 0))
	grad.add_point(0.2, Color(1, 1, 1, 1))
	grad.add_point(0.6, Color(1, 1, 1, 0.7))
	var gt := GradientTexture1D.new()
	gt.gradient = grad
	pm.color_ramp = gt
	_streaks.process_material = pm
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/streak.gdshader")
	sm.set_shader_parameter("color", color.lerp(Color.WHITE, 0.2))
	sm.set_shader_parameter("intensity", 1.1)
	var q := QuadMesh.new()
	q.size = Vector2(0.08, 0.45)
	q.material = sm
	_streaks.draw_pass_1 = q
	_streaks.amount_ratio = 0.3
	_built.add_child(_streaks)
