@tool
class_name LilyPatch
extends LakeProp
## A group of lily pads floating on the water, some with a flower.
## The flowers differ between the worlds: closed, faded buds on the surface,
## open glowing flowers in the reflection.

@export_range(1, 30) var count := 7:
	set(v):
		count = v
		_rebuild()
@export_range(0.5, 10.0, 0.1, "suffix:m") var spread := 3.5:
	set(v):
		spread = v
		_rebuild()
@export_range(1, 10) var flower_every := 3:  ## one pad in N carries a flower
	set(v):
		flower_every = v
		_rebuild()
@export var shape_seed := 0:
	set(v):
		shape_seed = v
		_rebuild()

const PAD_Y := 0.06  # m above the water

var _built: Node3D


func _ready() -> void:
	super()
	_rebuild()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	if _built:
		_built.queue_free()
	_built = Node3D.new()
	add_child(_built)
	var rng := RandomNumberGenerator.new()
	rng.seed = shape_seed
	var pads := []
	var flowers := []
	for i in count:
		var p := Vector2(rng.randf() - 0.5, rng.randf() - 0.5) * spread
		var s := 0.25 + rng.randf() * 0.3
		pads.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, 1.0, s)), Vector3(p.x, PAD_Y, p.y)))
		if i % flower_every == 0:
			var fs := 0.18 + rng.randf() * 0.08
			flowers.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * fs), Vector3(p.x, PAD_Y + 0.02, p.y)))
	Plants.add_copies(_built, "pad", pads, "pad")
	for cfg in [[WorldSide.SURFACE, "bud"], [WorldSide.REFLECTION, "flower"]]:
		var part := LakeProp.new()
		part.side = cfg[0]
		_built.add_child(part)
		Plants.add_copies(part, cfg[1], flowers, cfg[1])
