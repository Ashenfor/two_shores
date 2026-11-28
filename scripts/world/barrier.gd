@tool
class_name Barrier
extends LakeProp
## Something lying across a channel (a fallen tree, thorns, a waterfall...): it blocks
## a strip `width` wide along its local X axis. Use "side" to make it exist on one side
## only: the boat then has to Shift to get past. Put its look (models) as children.

@export_range(1.0, 30.0, 0.1, "suffix:m") var width := 8.0:
	set(v):
		width = v
		_rebuild()
		_update_outline()

@export_range(0.1, 4.0, 0.05, "suffix:m") var thickness := 0.4:  ## half-depth of the blocking strip (match the models)
	set(v):
		thickness = v
		_update_outline()


func _ready() -> void:
	blocks_boat = true  # main.gd sends blockers to the boat; is_blocking() decides when
	super._ready()
	_rebuild()


## Override: whether it stops the boat right now (default: while it exists in this world)
func is_blocking() -> bool:
	return is_visible_in_tree()


func blocks(p: Vector3, boat_radius: float) -> bool:
	if not is_blocking():
		return false
	var l := to_local(p)
	return absf(l.x) < width * 0.5 and absf(l.z) < thickness + boat_radius


## The boat is pushed back to the side it came from
func push_out(p: Vector3, boat_radius: float) -> Vector3:
	var l := to_local(p)
	l.z = signf(l.z if l.z != 0.0 else 1.0) * (thickness + boat_radius)
	var g := to_global(l)
	return Vector3(g.x, p.y, g.z)


func outline_mesh() -> Mesh:
	var b := BoxMesh.new()
	b.size = Vector3(width, 0.05, thickness * 2.0)
	return b


## Override to build a placeholder look in code
func _rebuild() -> void:
	pass
