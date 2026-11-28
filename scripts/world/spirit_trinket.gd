@tool
class_name SpiritTrinket
extends Node3D
## Placeholder for a small glowing fragment (the music box, the knife), in the same
## spectral style as SpiritLantern. Replace it with a model: keep the node named "Fragment".

enum Kind { MUSIC_BOX, KNIFE }

@export var kind: Kind = Kind.MUSIC_BOX:
	set(v):
		kind = v
		_rebuild()
@export var color := Color("#9ff7ff"):
	set(v):
		color = v
		_rebuild()

const GLOW_SIZE := 1.6  # m: the soft halo around it


func _ready() -> void:
	_rebuild()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	for c in get_children():
		if c.owner == null:  # only what this script built
			c.queue_free()
	var body := StandardMaterial3D.new()
	body.albedo_color = Color(color.r, color.g, color.b, 0.55)
	body.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	body.emission_enabled = true
	body.emission = color
	body.emission_energy_multiplier = 1.8
	body.rim_enabled = true
	match kind:
		Kind.MUSIC_BOX:
			_box(Vector3(0.5, 0.26, 0.36), Vector3(0, 0.13, 0), Vector3.ZERO, body)
			_box(Vector3(0.52, 0.05, 0.38), Vector3(0, 0.36, -0.1), Vector3(-0.9, 0, 0), body)  # open lid
			var crank := _box(Vector3(0.04, 0.04, 0.16), Vector3(0.29, 0.14, 0), Vector3.ZERO, body)
			crank.rotation.z = 0.4
		Kind.KNIFE:
			var blade := PrismMesh.new()
			blade.size = Vector3(0.08, 0.55, 0.02)
			var b := MeshInstance3D.new()
			b.mesh = blade
			b.material_override = body
			b.position = Vector3(0, 0.42, 0)
			add_child(b)
			_box(Vector3(0.07, 0.22, 0.05), Vector3(0, 0.05, 0), Vector3.ZERO, body)  # handle
	MeshUtils.quad(self, Vector2.ONE * GLOW_SIZE, MeshUtils.glow_material(color, 0.3), Vector3(0, 0.25, 0))
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = 0.5
	light.omni_range = 4.0
	light.position = Vector3(0, 0.3, 0)
	add_child(light)


func _box(size: Vector3, pos: Vector3, rot: Vector3, mat: Material) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	add_child(mi)
	return mi
