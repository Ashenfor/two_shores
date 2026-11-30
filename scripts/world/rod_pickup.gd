@tool
class_name RodPickup
extends LakeProp
## The hidden fishing rod: an old rod of light caught on the sunken pier, on one side of the
## reflection only (`side`: set to Reflection in main.tscn). Sail up to it to take it: main.gd
## then lets the player fish (scripts/fishing.gd). Built in code, so it shows in the editor.

@export_range(1.0, 8.0, 0.5, "suffix:m") var reach := 3.0  ## the boat this close takes it
@export var color := Color("#bff7ec")

var taken := false
var _built: Node3D
var _t := 0.0


func _ready() -> void:
	super()
	_build()


func _process(dt: float) -> void:
	if Engine.is_editor_hint() or taken:
		return
	_t += dt
	_built.position.y = sin(_t * 1.2) * 0.04  # it floats, leaning on its post
	_built.rotation.y = sin(_t * 0.5) * 0.08


## True once, when the boat comes close enough on the right side
func take_if_near(boat: Vector3) -> bool:
	if taken or not is_visible_in_tree():
		return false
	if Vector2(boat.x - global_position.x, boat.z - global_position.z).length() > reach:
		return false
	taken = true
	var tw := create_tween()  # it rises, glows and fades: now it is on the boat
	tw.tween_property(_built, "position:y", 1.2, 1.2).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(_built, "scale", Vector3.ONE * 0.2, 1.2)
	tw.tween_callback(_built.hide)
	return true


func _build() -> void:
	if _built:
		_built.queue_free()
	_built = Node3D.new()
	add_child(_built)
	var wood := MeshUtils.toon(Color("#d9c49a"))
	wood.emission_enabled = true
	wood.emission = color
	wood.emission_energy_multiplier = 0.5
	# the rod, leaning: from the water up against its post
	var base := Vector3(0, 0.0, 0.6)
	var tip := Vector3(0, 1.5, -0.5)
	_built.add_child(_mesh(MeshUtils.tube([base, base.lerp(tip, 0.5) + Vector3(0, 0.05, 0), tip], 0.025, 6, 0.008), wood))
	var reel := MeshInstance3D.new()
	var rm := CylinderMesh.new()
	rm.top_radius = 0.07
	rm.bottom_radius = 0.07
	rm.height = 0.05
	reel.mesh = rm
	reel.material_override = wood
	reel.rotation.z = PI / 2.0
	reel.position = base.lerp(tip, 0.18) + Vector3(0.06, 0, 0)
	_built.add_child(reel)
	var glow := MeshUtils.quad(_built, Vector2.ONE * 2.4, MeshUtils.glow_material(color, 0.6), base.lerp(tip, 0.5))
	glow.name = "Glow"


func _mesh(m: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	return mi
