class_name DialogueBox
extends CanvasLayer
## Shows the game's lines at the bottom of the screen, one at a time, with a soft fade.
## Lines come from data/dialogue.json. Two styles: Rynka (warm pink) and the memories
## (silver, a little smaller). Rynka is heard on both sides: from the surface her words
## ripple like a reflection in the water (set_underwater).
## An entry can end with "choices": the player answers with 1 / 2 / 3 or the mouse,
## then Rynka's "reply" lines for that answer play.

signal finished(key: String)
signal answered(key: String, index: int)  ## the player picked answer `index` (0, 1 or 2)

const DIALOGUE_FILE := "res://data/dialogue.json"
const FADE := 0.7               # seconds to fade a line in or out
const HOLD_BASE := 1.8          # seconds a line stays, plus...
const HOLD_PER_CHAR := 0.045    # ...a little more for longer lines
const RYNKA_COLOR := Color("#ffd3ef")
const MEMORY_COLOR := Color("#e6ecf5")
const LINE_Y := -110.0          # px from the bottom of the screen
const CHOICE_LIFT := 120.0      # px the line moves up while the answers show

var lines := {}
var label: Label
var current_key := ""
var _queue: Array = []
var _tween: Tween
var _text_mat: ShaderMaterial
var _underwater := false
var _is_rynka := false
var _choices: Array = []        # the answers on screen, while waiting
var _asked := false             # this moment's question was shown (the reply must not ask again)
var _choice_box: VBoxContainer


func _ready() -> void:
	layer = 5
	var f := FileAccess.open(DIALOGUE_FILE, FileAccess.READ)
	lines = JSON.parse_string(f.get_as_text())
	_text_mat = ShaderMaterial.new()
	_text_mat.shader = load("res://shaders/rippled_text.gdshader")
	label = Label.new()
	label.material = _text_mat
	label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	label.custom_minimum_size = Vector2(1100, 0)
	label.position.y += LINE_Y
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 26)
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.7))
	label.add_theme_constant_override("shadow_offset_y", 2)
	label.add_theme_constant_override("shadow_outline_size", 8)
	label.modulate.a = 0.0
	add_child(label)
	_choice_box = VBoxContainer.new()
	_choice_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_choice_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_choice_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_choice_box.position.y -= 40
	_choice_box.alignment = BoxContainer.ALIGNMENT_END
	_choice_box.modulate.a = 0.0
	add_child(_choice_box)


func has_key(key: String) -> bool:
	return lines.has(key)


func has_choices(key: String) -> bool:
	return lines.has(key) and (lines[key] as Dictionary).has("choices")


func is_playing() -> bool:
	return current_key != ""


## On the surface Rynka's words ripple, as if read in the water
func set_underwater(on: bool) -> void:
	_underwater = on
	_update_ripple()


## Plays all the lines of one moment, then its answers if it has some, then emits `finished`
func play(key: String) -> void:
	if not lines.has(key):
		push_warning("Dialogue key not found: " + key)
		return
	stop()
	current_key = key
	_asked = false
	var entry: Dictionary = lines[key]
	var memory: bool = entry.get("speaker", "rynka") != "rynka"  # memories, hints, credits: plain silver
	_is_rynka = not memory
	_update_ripple()
	label.add_theme_color_override("font_color", MEMORY_COLOR if memory else RYNKA_COLOR)
	label.add_theme_font_size_override("font_size", 24 if memory else 26)
	_queue = (entry.lines as Array).duplicate()
	_next()


func stop() -> void:
	if _tween:
		_tween.kill()
	_queue.clear()
	current_key = ""
	label.modulate.a = 0.0
	_hide_choices()


func _update_ripple() -> void:
	_text_mat.set_shader_parameter("amount", 1.0 if _underwater and _is_rynka else 0.0)


func _next() -> void:
	if _queue.is_empty():
		var key := current_key
		current_key = ""
		finished.emit(key)
		return
	var text: String = _queue.pop_front()
	label.text = text
	var asking := _queue.is_empty() and not _asked and (lines[current_key] as Dictionary).has("choices")
	_tween = create_tween()
	_tween.tween_property(label, "modulate:a", 1.0, FADE)
	if asking:  # the question stays on screen until it is answered
		_tween.tween_callback(_show_choices)
		return
	_tween.tween_interval(HOLD_BASE + text.length() * HOLD_PER_CHAR)
	_tween.tween_property(label, "modulate:a", 0.0, FADE)
	_tween.tween_callback(_next)


# ---------------------------------------------------------------------------
# Answers
# ---------------------------------------------------------------------------
func _show_choices() -> void:
	_asked = true
	_choices = (lines[current_key] as Dictionary).choices
	for i in _choices.size():
		var b := Button.new()
		b.flat = true
		b.text = "%d   %s" % [i + 1, _choices[i].answer]
		b.add_theme_font_size_override("font_size", 22)
		b.add_theme_color_override("font_color", Color(1, 1, 1, 0.75))
		b.add_theme_color_override("font_hover_color", RYNKA_COLOR)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(_answer.bind(i))
		_choice_box.add_child(b)
	create_tween().tween_property(label, "position:y", label.position.y - CHOICE_LIFT, 0.5).set_trans(Tween.TRANS_SINE)
	create_tween().tween_property(_choice_box, "modulate:a", 1.0, 0.6)


func _hide_choices() -> void:
	if _choices.is_empty():
		return
	_choices = []
	for c in _choice_box.get_children():
		c.queue_free()
	_choice_box.modulate.a = 0.0
	label.position.y += CHOICE_LIFT


func _unhandled_input(event: InputEvent) -> void:
	if _choices.is_empty() or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var i: int = [KEY_1, KEY_2, KEY_3].find(event.physical_keycode)
	if i == -1:
		i = [KEY_KP_1, KEY_KP_2, KEY_KP_3].find(event.keycode)
	if i != -1 and i < _choices.size():
		get_viewport().set_input_as_handled()
		_answer(i)


## The player answered: the question fades, then Rynka's reply for that answer
func _answer(i: int) -> void:
	var reply: Array = (_choices[i].get("reply", []) as Array).duplicate()
	_choices = []
	answered.emit(current_key, i)
	for c in _choice_box.get_children():
		c.queue_free()
	_choice_box.modulate.a = 0.0
	_queue = reply
	_tween = create_tween()
	_tween.tween_property(label, "modulate:a", 0.0, FADE)
	_tween.tween_callback(func(): label.position.y += CHOICE_LIFT)  # back down, unseen
	_tween.tween_callback(_next)
