@tool
class_name NatureKit
## Places models from the Stylized Nature MegaKit (Quaternius, CC0) found in assets/nature/.
## Models are loaded once and reused.

const FOLDER := "res://assets/nature/"

static var _scenes := {}


## Adds a copy of a kit model (file name without .gltf) to `parent`
static func spawn(model: String, parent: Node3D, pos: Vector3, rot_y := 0.0, scale := 1.0) -> Node3D:
	if not _scenes.has(model):
		_scenes[model] = load(FOLDER + model + ".gltf")
	var node: Node3D = _scenes[model].instantiate()
	node.position = pos
	node.rotation.y = rot_y
	node.scale = Vector3.ONE * scale
	parent.add_child(node)
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node


## Recolours the surfaces whose material name contains `material_part` (e.g. "Leaves"):
## the texture is kept, multiplied by `col`, with an optional soft glow
static func tint(node: Node, material_part: String, col: Color, glow := Color.BLACK, glow_energy := 0.0) -> void:
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = mi
		for i in m.mesh.get_surface_count():
			var mat := m.mesh.surface_get_material(i) as BaseMaterial3D
			if mat == null or not mat.resource_name.contains(material_part):
				continue
			var copy := mat.duplicate() as BaseMaterial3D
			copy.albedo_color = col
			if glow_energy > 0.0:
				copy.emission_enabled = true
				copy.emission = glow
				copy.emission_energy_multiplier = glow_energy
			m.set_surface_override_material(i, copy)


## A random name from a family, e.g. pick(rng, "Pine_", 5) -> "Pine_3"
static func pick(rng: RandomNumberGenerator, prefix: String, count: int) -> String:
	return prefix + str(1 + rng.randi() % count)
