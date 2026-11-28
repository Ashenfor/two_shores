@tool
class_name GroundBlob
extends Node3D
## A piece of land in the water (an islet or a piece of shore): a rounded stone base
## with a grassy top, built in code. Put trees, rocks and plants on it as children.

@export_range(0.5, 20.0, 0.1, "suffix:m") var radius := 2.5:
	set(v):
		radius = v
		_rebuild()
@export_range(0.1, 1.0, 0.01) var flatness := 0.36:  ## height compared to the width
	set(v):
		flatness = v
		_rebuild()
@export var shape_seed := 0:
	set(v):
		shape_seed = v
		_rebuild()
@export var stone_color := Color("#1d1a27"):
	set(v):
		stone_color = v
		_rebuild()
@export var grass_color := Color("#16241e"):
	set(v):
		grass_color = v
		_rebuild()

var _built: Node3D


func _ready() -> void:
	_rebuild()


## Height of the grassy top, to put things on it
func top_height() -> float:
	return radius * flatness * 0.72


func _rebuild() -> void:
	if not is_inside_tree():
		return
	if _built:
		_built.queue_free()
	_built = Node3D.new()
	add_child(_built)
	var stone := MeshInstance3D.new()
	stone.mesh = MeshUtils.blob(radius, flatness, 0.35, shape_seed)
	stone.material_override = MeshUtils.toon(stone_color)
	_built.add_child(stone)
	var grass := MeshInstance3D.new()
	grass.mesh = MeshUtils.blob(radius * 0.82, flatness * 0.62, 0.25, shape_seed + 1)
	grass.material_override = MeshUtils.toon(grass_color)
	grass.position.y = radius * flatness * 0.5
	_built.add_child(grass)
