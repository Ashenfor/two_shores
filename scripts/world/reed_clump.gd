@tool
class_name ReedClump
extends LakeProp
## A clump of reeds: thin stems, cattails and long leaves, drawn in many copies.
## They sway, and bend away when the boat goes through them (the boat passes,
## leaving a ripple). A dense clump blocks the boat instead.
## Change the size, density or seed in the inspector: the clump rebuilds itself.

@export_range(1.0, 8.0, 0.1, "suffix:m") var size := 3.0:
	set(v):
		size = v
		_rebuild()
@export var dense := false:  ## dense beds have twice the stems and block the boat
	set(v):
		dense = v
		_rebuild()
@export var shape_seed := 0:  ## change it to get another arrangement of stems
	set(v):
		shape_seed = v
		_rebuild()

const STEMS := 60
const DENSE_STEMS := 140

var last_ripple := -10.0  # used by main.gd
var _built: Node3D


func _ready() -> void:
	super()
	if not Engine.is_editor_hint() and not dense:
		add_to_group("reed_clumps")
	_rebuild()


## How close the boat must come to push through the clump
func reach() -> float:
	return size * 0.35


func _rebuild() -> void:
	if not is_inside_tree():
		return
	blocks_boat = dense
	block_radius = size * 0.32
	if _built:
		_built.queue_free()
	_built = Node3D.new()
	add_child(_built)
	var rng := RandomNumberGenerator.new()
	rng.seed = shape_seed
	var copies := {"stem": [], "cattail": [], "leaf": []}
	var radius := size * (0.45 if dense else 0.35)
	for i in (DENSE_STEMS if dense else STEMS):
		var a := rng.randf() * TAU
		var r := radius * sqrt(rng.randf()) * (0.4 + 0.6 * rng.randf())  # more stems in the middle
		var h := size * (0.55 + 0.5 * rng.randf())
		var variant: String = ["stem", "cattail", "leaf", "cattail", "leaf"][rng.randi() % 5]
		var thick := 0.8 + rng.randf() * 0.6
		var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(thick, h, thick))
		var lean_axis := Vector3(rng.randf() - 0.5, 0, rng.randf() - 0.5 + 0.001).normalized()
		b = Basis(lean_axis, rng.randf() * 0.12) * b  # slight lean
		copies[variant].append(Transform3D(b, Vector3(cos(a) * r, -0.05, sin(a) * r)))
	for variant: String in copies:
		Plants.add_copies(_built, variant, copies[variant], "reed")
