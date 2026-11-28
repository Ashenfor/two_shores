class_name BonusSpot
extends Node3D
## A quiet place off the story's way (lanterns, a stone circle, an old pier...): nothing to
## solve, just something to find. The first time the boat comes within `radius`, Rynka says
## her line `dialogue_key` (data/dialogue.json). Put the place's look as children.

@export_range(2.0, 40.0, 0.5, "suffix:m") var radius := 12.0
@export var dialogue_key := ""

var found := false


func _ready() -> void:
	if not Engine.is_editor_hint():
		add_to_group("bonus_spots")


## True once, the first time the boat is close enough
func discover(boat: Vector3) -> bool:
	if found or not is_visible_in_tree():
		return false
	if Vector2(boat.x - global_position.x, boat.z - global_position.z).length() < radius:
		found = true
		return true
	return false
