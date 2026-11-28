class_name CaveMouth
extends Node3D
## A way into (or out of) the cave. When the boat sails within `radius` (and the memory
## `opens_after` is complete), the screen fades to black and the boat is taken to `exit`
## (a Marker3D: the boat ends up facing its -Z axis). `into_cave` says which way it leads:
## inside the cave the lake is hidden (nodes in the "outside" group) and it is pitch dark.

@export var exit: Marker3D
@export var opens_after := ""  ## memory_id that must be complete first (empty: always open)
@export var needs_fragment := ""  ## memory_id whose fragment must be on the boat (or delivered) to go through
@export var into_cave := true
@export_range(1.0, 10.0, 0.1, "suffix:m") var radius := 3.5


func _ready() -> void:
	if not Engine.is_editor_hint():
		add_to_group("cave_mouths")


func leads_from(boat: Vector3) -> bool:
	return Vector2(boat.x - global_position.x, boat.z - global_position.z).length() < radius
