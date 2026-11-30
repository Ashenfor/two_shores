@tool
class_name RowboatModel
extends Node3D
## Holds the boat's model (Ashenfor's rowboat, a child instance placed and scaled in boat.tscn).
## Its paddles stick far out on both sides; the boat glides on Rynka's energy, so by default
## they are laid inside it, along the benches, where they never touch the decor.
## Boat.gd reads the hull's shape from the meshes under this node (the paddles left out)
## for the hitbox and to keep the water out of the hull.

enum Paddles { STOWED, HIDDEN, OUT }

@export var paddles := Paddles.STOWED:  ## inside the boat, hidden, or out as in the model
	set(v):
		paddles = v
		if is_inside_tree():
			_place_paddles()
@export var stowed_height := 0.16  ## m above the boat's origin where the stowed paddles lie (on the benches)
@export var stowed_spread := 0.3   ## m from the middle line to each stowed paddle
@export var stowed_at := 0.54      ## m toward the stern where they lie (their middle)

var _out := {}  # paddle -> its transform as in the model (relative to this node)


func _ready() -> void:
	_place_paddles()


## The paddle meshes of the model (by name)
func paddle_meshes() -> Array[MeshInstance3D]:
	var found: Array[MeshInstance3D] = []
	for m in find_children("*", "MeshInstance3D", true, false):
		if String(m.name).to_lower().contains("paddle"):
			found.append(m)
	return found


func _place_paddles() -> void:
	var list := paddle_meshes()
	for i in list.size():
		var mi := list[i]
		var rel := global_transform.affine_inverse() * mi.global_transform
		if not _out.has(mi):
			_out[mi] = rel
		mi.visible = paddles != Paddles.HIDDEN
		if paddles == Paddles.OUT:
			mi.global_transform = global_transform * (_out[mi] as Transform3D)
		elif paddles == Paddles.STOWED:
			mi.global_transform = global_transform * _stowed(mi, _out[mi], -1.0 if i % 2 == 0 else 1.0)


## Lying along the boat, flat, on one side of the middle line
func _stowed(mi: MeshInstance3D, out: Transform3D, side: float) -> Transform3D:
	var box := mi.get_aabb()
	var sizes := [box.size.x * out.basis.x.length(), box.size.y * out.basis.y.length(), box.size.z * out.basis.z.length()]
	var longest := 0
	var thinnest := 0
	for k in 3:
		if sizes[k] > sizes[longest]:
			longest = k
		if sizes[k] < sizes[thinnest]:
			thinnest = k
	var middle := 3 - longest - thinnest
	var cols := [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
	cols[longest] = Vector3(0, 0, side) * out.basis[longest].length()   # along the boat (blades at either end)
	cols[thinnest] = Vector3.UP * out.basis[thinnest].length()         # lying flat
	cols[middle] = Vector3(side, 0, 0) * out.basis[middle].length()
	var b := Basis(cols[0], cols[1], cols[2])
	if b.determinant() < 0.0:  # not mirrored (its faces would turn inside out)
		cols[middle] = -cols[middle]
		b = Basis(cols[0], cols[1], cols[2])
	var at := Vector3(side * stowed_spread, stowed_height, stowed_at)
	return Transform3D(b, at - b * box.get_center())
