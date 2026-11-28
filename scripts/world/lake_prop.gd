@tool
class_name LakeProp
extends Node3D
## Anything placed on the lake. In the inspector, choose:
## - on which side of the reflection it exists (both, surface only, reflection only),
## - whether it blocks the boat, and how wide (a circle around the node, seen from above).
## One-side blockers are the base of the puzzles: an obstacle that only exists on one side.
## In the editor everything is shown; in game the hidden side disappears after each Shift.
## In the editor, a red outline on the water shows where it stops the boat.

enum WorldSide { BOTH, SURFACE, REFLECTION }

@export var side: WorldSide = WorldSide.BOTH
@export var blocks_boat := false:
	set(v):
		blocks_boat = v
		_update_outline()
@export_range(0.1, 30.0, 0.05, "suffix:m") var block_radius := 1.0:
	set(v):
		block_radius = v
		_update_outline()

const OUTLINE_COLOR := Color(1.0, 0.25, 0.2, 0.55)

var _outline: MeshInstance3D


func _ready() -> void:
	if not Engine.is_editor_hint():
		add_to_group("lake_props")
	_update_outline()


## Editor only: the shape that stops the boat (override outline_mesh() for other shapes)
func _update_outline() -> void:
	if not Engine.is_editor_hint() or not is_inside_tree():
		return
	if _outline:
		_outline.queue_free()
		_outline = null
	var m := outline_mesh()
	if not blocks_boat or m == null:
		return
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = OUTLINE_COLOR
	mat.no_depth_test = true
	_outline = MeshInstance3D.new()
	_outline.mesh = m
	_outline.material_override = mat
	_outline.position.y = 0.06
	add_child(_outline)  # not owned: never saved, never in the game


func outline_mesh() -> Mesh:
	var ring := TorusMesh.new()
	ring.inner_radius = maxf(block_radius - 0.08, 0.01)
	ring.outer_radius = block_radius
	ring.rings = 48
	return ring


var in_reflection := false  ## the world we are in (kept up to date by set_world)


## Called by main.gd when the world changes
func set_world(reflection: bool) -> void:
	in_reflection = reflection
	if side != WorldSide.BOTH:
		visible = (side == WorldSide.REFLECTION) == reflection


## True if the boat cannot be at `p` (only while this object exists in the current world)
func blocks(p: Vector3, boat_radius: float) -> bool:
	if not blocks_boat or not is_visible_in_tree():
		return false
	var c := global_position
	return Vector2(p.x - c.x, p.z - c.z).length() < block_radius + boat_radius


## Where the boat ends up if it sails into this object: pushed out of its circle
func push_out(p: Vector3, boat_radius: float) -> Vector3:
	var c := global_position
	var d := Vector2(p.x - c.x, p.z - c.z)
	var dist := maxf(d.length(), 0.0001)
	var mn := block_radius + boat_radius
	return Vector3(c.x + d.x / dist * mn, p.y, c.z + d.y / dist * mn)
