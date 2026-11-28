@tool
class_name KitTint
extends Node3D
## Recolours the models placed under this node (e.g. turns the leaves of a tree pink
## and makes them glow softly). Only the surfaces whose material name contains `part`.

@export var part := "Leaves"
@export var color := Color("#f4a6d8")
@export var glow := Color("#ff70c8")
@export_range(0.0, 3.0, 0.01) var glow_energy := 0.25


func _ready() -> void:
	_apply.call_deferred()  # after the models below are ready


func _apply() -> void:
	NatureKit.tint(self, part, color, glow, glow_energy)
