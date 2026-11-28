class_name UnlockArea
extends Node3D
## A group of things that only appear once a memory is complete (for example the great tree
## and the obstacles around it). Hidden until then: what is inside does not block the boat.

@export var appears_after := "house"  ## memory_id
@export_range(0.5, 10.0, 0.1, "suffix:s") var grow_time := 3.0


func _ready() -> void:
	if not Engine.is_editor_hint():
		add_to_group("unlock_areas")
		visible = false


## Called by main.gd: everything rises out of the water
func appear() -> void:
	if visible:
		return
	visible = true
	for c in get_children():
		if c is Node3D:
			var n := c as Node3D
			var s := n.scale
			n.scale = Vector3(s.x, s.y * 0.01, s.z)
			create_tween().tween_property(n, "scale", s, grow_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
