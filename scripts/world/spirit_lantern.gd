@tool
class_name SpiritLantern
extends Node3D
## The lantern as it exists in the spirit world: a translucent lantern (glowing outline,
## no solid matter) holding a small living flame, with motes of light turning around it.
## Placeholder shape: replace it with your own model under the same node if you like.

@export var color := Color("#9ff7ff"):
	set(v):
		color = v
		_rebuild()

const SIDES := 6
const R := 0.2   # radius of the glass
const H := 0.42  # height of the glass

var _built: Node3D


func _ready() -> void:
	_rebuild()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	if _built:
		_built.queue_free()
	_built = Node3D.new()
	add_child(_built)
	var spirit := ShaderMaterial.new()
	spirit.shader = load("res://shaders/spectral.gdshader")
	spirit.set_shader_parameter("silver", color)
	spirit.set_shader_parameter("body", 0.05)
	spirit.set_shader_parameter("intensity", 1.6)
	# roof, base, glass and the thin pillars of the frame
	var roof := CylinderMesh.new()
	roof.top_radius = 0.02
	roof.bottom_radius = R * 1.25
	roof.height = 0.18
	roof.radial_segments = SIDES
	_add(roof, spirit, Vector3(0, H / 2.0 + 0.09, 0))
	var base := CylinderMesh.new()
	base.top_radius = R * 1.15
	base.bottom_radius = R * 0.9
	base.height = 0.06
	base.radial_segments = SIDES
	_add(base, spirit, Vector3(0, -H / 2.0 - 0.03, 0))
	var glass := CylinderMesh.new()
	glass.top_radius = R
	glass.bottom_radius = R
	glass.height = H
	glass.radial_segments = SIDES
	_add(glass, spirit, Vector3.ZERO)
	for k in SIDES:
		var a := TAU * k / SIDES
		var p := Vector3(cos(a) * R, 0, sin(a) * R)
		_add(MeshUtils.tube([p + Vector3(0, -H / 2.0, 0), p + Vector3(0, H / 2.0, 0)], 0.012, 5), spirit, Vector3.ZERO)
	var ring := TorusMesh.new()  # handle
	ring.inner_radius = 0.07
	ring.outer_radius = 0.09
	_add(ring, spirit, Vector3(0, H / 2.0 + 0.24, 0)).rotation.x = PI / 2.0
	# the flame inside
	var fm := ShaderMaterial.new()
	fm.shader = load("res://shaders/flame.gdshader")
	fm.set_shader_parameter("color", Vector3(color.r, color.g, color.b))
	fm.set_shader_parameter("seed", 5.1)
	MeshUtils.quad(_built, Vector2(0.22, 0.32), fm, Vector3(0, -H / 2.0 + 0.16, 0))
	# motes of light turning slowly around it
	var motes := GPUParticles3D.new()
	motes.amount = 16
	motes.lifetime = 3.0
	motes.preprocess = 3.0
	motes.local_coords = true
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_axis = Vector3.UP
	pm.emission_ring_radius = 0.55
	pm.emission_ring_inner_radius = 0.35
	pm.emission_ring_height = 0.5
	pm.orbit_velocity_min = 0.08
	pm.orbit_velocity_max = 0.15
	pm.gravity = Vector3(0, 0.08, 0)
	pm.scale_min = 0.5
	pm.scale_max = 1.0
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 0))
	grad.set_color(1, Color(1, 1, 1, 0))
	grad.add_point(0.3, Color(1, 1, 1, 1))
	var gt := GradientTexture1D.new()
	gt.gradient = grad
	pm.color_ramp = gt
	motes.process_material = pm
	var mote_mat := ShaderMaterial.new()
	mote_mat.shader = load("res://shaders/firefly.gdshader")
	mote_mat.set_shader_parameter("color", color)
	var mq := QuadMesh.new()
	mq.size = Vector2(0.12, 0.12)
	mq.material = mote_mat
	motes.draw_pass_1 = mq
	_built.add_child(motes)
	MeshUtils.quad(_built, Vector2(2.0, 2.0), MeshUtils.glow_material(color, 0.3))
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = 1.4
	light.omni_range = 7.0
	_built.add_child(light)


func _add(mesh: Mesh, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	_built.add_child(mi)
	return mi
