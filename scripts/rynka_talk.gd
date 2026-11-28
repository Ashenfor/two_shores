class_name RynkaTalk
extends Node
## Rynka keeps the player company: now and then, after a calm while on the water,
## she says the next line of `lines` (each one once, in order). Some are questions
## (entries with "choices" in data/dialogue.json): those wait until we are in the reflection,
## so the answers can be read. main.gd calls update() every frame.

@export var lines: Array[String] = []  ## keys in data/dialogue.json, said in this order
@export_range(10.0, 600.0, 5.0, "suffix:s") var min_gap := 70.0   ## calm time before she speaks...
@export_range(10.0, 600.0, 5.0, "suffix:s") var max_gap := 130.0  ## ...somewhere between these two

var _next := 0
var _calm := 0.0
var _gap := 0.0


func _ready() -> void:
	_gap = randf_range(min_gap, max_gap)


## `can_talk`: nothing else is happening (no Shift, no scene, no other line)
func update(dt: float, can_talk: bool, in_reflection: bool, dialogue: DialogueBox) -> void:
	if _next >= lines.size():
		return
	if not can_talk:
		return
	_calm += dt
	if _calm < _gap:
		return
	var key := lines[_next]
	if dialogue.has_choices(key) and not in_reflection:
		return  # a question waits for the reflection
	dialogue.play(key)
	_next += 1
	_calm = 0.0
	_gap = randf_range(min_gap, max_gap)
