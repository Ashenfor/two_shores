class_name DialogueBox
extends CanvasLayer
## Shows the game's lines at the bottom of the screen, one at a time, with a soft fade.
## Lines come from data/dialogue.json. Styles: Rynka (warm pink), Hender (pale teal) and the
## memories (silver, a little smaller). Rynka is heard on both sides: from the surface her
## words ripple like a reflection in the water (set_underwater); Hender's never do.
## A "rynka" or "hender" entry can mix both: its "voices" says who says each line.
## An entry can end with "choices": the player answers with 1 / 2 / 3 or the mouse,
## then Rynka's "reply" lines for that answer play.
## In a cinematic, play(key, anchors) shows each line small, beside the flame that says it:
## an entry's "voices" names who says each line ("rynka" / "hender", the flames' node names
## in the memory's Scene); without it, a "rynka" entry is said by Rynka.

signal finished(key: String)
signal answered(key: String, index: int)  ## the player picked answer `index` (0, 1 or 2)

const DIALOGUE_FILE := "res://data/dialogue.json"
const FADE := 0.8               # seconds to fade a line in or out
const HOLD_BASE := 2.8          # seconds a line stays, plus...
const HOLD_PER_CHAR := 0.065    # ...a little more for longer lines
const LINE_GAP := 0.4           # seconds of nothing between two lines
const RYNKA_COLOR := Color("#ffd3ef")
const MEMORY_COLOR := Color("#e6ecf5")
const HENDER_COLOR := Color("#bff7ec")  # pale teal, like his flame
const LINE_Y := -110.0          # px from the bottom of the screen
const CHOICE_LIFT := 120.0      # px the line moves up while the answers show
const RIPPLE := 0.45            # how much her words ripple from the surface (1: hard to read)
const BUBBLE_WIDTH := 380.0     # px: a line beside a flame
const BUBBLE_GAP := 46.0        # px between the flame and its line
const BUBBLE_RISE := 0.8        # m above the flame's base where its line is held
const BAND_HEIGHT := 340.0     # px: the soft dark band under the lines at the bottom
const BAND_DARK := 0.62         # how dark the band is at the very bottom (0..1)
const NAME_SIZE := 15           # px: the speaker's name above the line
const NAME_SPACING := 4         # px between the name's letters
const NAMES := {"rynka": "RYNKA", "hender": "HENDER"}

var lines := {}
var label: Label
var current_key := ""
var _queue: Array = []
var _tween: Tween
var _text_mat: ShaderMaterial
var _underwater := false
var _is_rynka := false          # the line on screen is hers (it ripples from the surface)
var _memory := false            # a memory's, a hint's or the credits' (silver, no name)
var _choices: Array = []        # the answers on screen, while waiting
var _asked := false             # this moment's question was shown (the reply must not ask again)
var _choice_box: VBoxContainer
var clear := false              ## set by main.gd during cinematics: no ripple, the words are for reading
var _bubble: Label              # a line beside a flame
var _anchors := {}              # voice -> the flame that says it (this moment)
var _voices: Array = []         # who says each line of this moment
var _line_i := 0
var _anchor: Node3D = null      # the flame saying the current line (null: at the bottom)
var _shown: Label               # label or _bubble
var _band: TextureRect          # soft dark gradient behind the bottom lines
var _name: Label                # who speaks, small, above the bottom line


func _ready() -> void:
	layer = 5
	var f := FileAccess.open(DIALOGUE_FILE, FileAccess.READ)
	lines = JSON.parse_string(f.get_as_text())
	_text_mat = ShaderMaterial.new()
	_text_mat.shader = load("res://shaders/rippled_text.gdshader")
	_build_band()
	label = Label.new()
	label.material = _text_mat
	label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	label.custom_minimum_size = Vector2(1100, 0)
	label.position.y += LINE_Y
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 28)
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	label.add_theme_constant_override("shadow_offset_y", 2)
	label.add_theme_constant_override("shadow_outline_size", 10)
	label.modulate.a = 0.0
	add_child(label)
	_shown = label
	# the speaker's name: a child of the line, so it fades and moves with it
	_name = Label.new()
	var spaced := FontVariation.new()
	spaced.base_font = ThemeDB.fallback_font
	spaced.spacing_glyph = NAME_SPACING
	_name.add_theme_font_override("font", spaced)
	_name.add_theme_font_size_override("font_size", NAME_SIZE)
	_name.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	_name.add_theme_constant_override("shadow_outline_size", 6)
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_child(_name)
	_bubble = Label.new()
	_bubble.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bubble.custom_minimum_size = Vector2(BUBBLE_WIDTH, 0)
	_bubble.size = Vector2(BUBBLE_WIDTH, 0)
	_bubble.add_theme_font_size_override("font_size", 21)
	_bubble.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	_bubble.add_theme_constant_override("shadow_offset_y", 2)
	_bubble.add_theme_constant_override("shadow_outline_size", 10)
	_bubble.modulate.a = 0.0
	add_child(_bubble)
	_choice_box = VBoxContainer.new()
	_choice_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_choice_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_choice_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_choice_box.position.y -= 40
	_choice_box.alignment = BoxContainer.ALIGNMENT_END
	_choice_box.modulate.a = 0.0
	add_child(_choice_box)


## A soft dark gradient along the bottom of the screen, only there while a line shows there
func _build_band() -> void:
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, 0))
	g.set_color(1, Color(0, 0, 0, BAND_DARK))
	g.add_point(0.55, Color(0, 0, 0, BAND_DARK * 0.55))
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.width = 8
	tex.height = 128
	tex.fill_from = Vector2(0, 0)
	tex.fill_to = Vector2(0, 1)  # transparent at the top, dark at the bottom
	_band = TextureRect.new()
	_band.texture = tex
	_band.stretch_mode = TextureRect.STRETCH_SCALE
	_band.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_band.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_band.offset_top = -BAND_HEIGHT
	_band.modulate.a = 0.0
	add_child(_band)


func has_key(key: String) -> bool:
	return lines.has(key)


func has_choices(key: String) -> bool:
	return lines.has(key) and (lines[key] as Dictionary).has("choices")


func is_playing() -> bool:
	return current_key != ""


## Answers are on screen (they can be clicked)
func is_asking() -> bool:
	return not _choices.is_empty()


## On the surface Rynka's words ripple, as if read in the water
func set_underwater(on: bool) -> void:
	_underwater = on
	_update_ripple()


## Plays all the lines of one moment, then its answers if it has some, then emits `finished`
## `anchors`: voice -> flame (Node3D), to show the lines beside whoever says them
func play(key: String, anchors := {}) -> void:
	if not lines.has(key):
		push_warning("Dialogue key not found: " + key)
		return
	stop()
	current_key = key
	_asked = false
	var entry: Dictionary = lines[key]
	var speaker: String = entry.get("speaker", "rynka")
	_memory = not speaker in ["rynka", "hender"]  # memories, hints, credits: plain silver
	_is_rynka = speaker == "rynka"
	_update_ripple()
	_bubble.add_theme_color_override("font_color", MEMORY_COLOR if _memory else RYNKA_COLOR)
	_queue = (entry.lines as Array).duplicate()
	_anchors = anchors
	_voices = entry.get("voices", [])
	if _voices.is_empty() and not _memory:
		_voices = [speaker]
	_line_i = 0
	_next()


func stop() -> void:
	if _tween:
		_tween.kill()
	_queue.clear()
	current_key = ""
	label.modulate.a = 0.0
	_bubble.modulate.a = 0.0
	_anchor = null
	_hide_choices()


func _update_ripple() -> void:
	_text_mat.set_shader_parameter("amount", RIPPLE if _underwater and _is_rynka and not clear else 0.0)


func _process(_dt: float) -> void:
	_update_ripple()
	if _anchor and is_instance_valid(_anchor):
		_place_bubble()
	# the band and the name follow the bottom line (and the answers)
	_band.modulate.a = maxf(label.modulate.a, _choice_box.modulate.a)
	_name.size.x = label.size.x
	_name.position = Vector2(0, -_name.get_combined_minimum_size().y - 2.0)


## Beside the flame: to its right, or to its left near the screen's edge
func _place_bubble() -> void:
	var cam := get_viewport().get_camera_3d()
	var p := _anchor.global_position + Vector3(0, BUBBLE_RISE, 0)
	if not cam or cam.is_position_behind(p):
		return
	var s := cam.unproject_position(p)
	var vp := get_viewport().get_visible_rect().size
	var h := _bubble.get_combined_minimum_size().y
	var right := s.x + BUBBLE_GAP + BUBBLE_WIDTH < vp.x - 24.0
	_bubble.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if right else HORIZONTAL_ALIGNMENT_RIGHT
	var x := s.x + BUBBLE_GAP if right else s.x - BUBBLE_GAP - BUBBLE_WIDTH
	_bubble.position = Vector2(clampf(x, 24.0, vp.x - BUBBLE_WIDTH - 24.0), clampf(s.y - h * 0.5, 24.0, vp.y - h - 24.0))


func _next() -> void:
	if _queue.is_empty():
		var key := current_key
		current_key = ""
		_anchor = null
		finished.emit(key)
		return
	var text: String = _queue.pop_front()
	var asking := _queue.is_empty() and not _asked and (lines[current_key] as Dictionary).has("choices")
	# who says it: beside their flame if there is one (never a question: its answers are below)
	var voice: String = _voices[mini(_line_i, _voices.size() - 1)] if not _voices.is_empty() else ""
	_line_i += 1
	_anchor = _anchors.get(voice) if not asking else null
	_shown = _bubble if _anchor else label
	_shown.text = text
	if not _anchor:  # at the bottom: who says it, small, above (nothing for hints), in their colour
		var col := MEMORY_COLOR if _memory else (RYNKA_COLOR if voice == "rynka" else HENDER_COLOR)
		label.add_theme_color_override("font_color", col)
		label.add_theme_font_size_override("font_size", 26 if _memory else 28)
		_name.text = "" if _memory else NAMES.get(voice, "")  # a memory's voices stay unnamed
		_name.add_theme_color_override("font_color", Color(col, 0.75))
		_is_rynka = voice == "rynka" and not _memory  # only her words ripple from under the water
	if _anchor:
		_bubble.size = Vector2(BUBBLE_WIDTH, 0)
		_place_bubble()
	_tween = create_tween()
	_tween.tween_property(_shown, "modulate:a", 1.0, FADE)
	if asking:  # the question stays on screen until it is answered
		_tween.tween_callback(_show_choices)
		return
	_tween.tween_interval(HOLD_BASE + text.length() * HOLD_PER_CHAR)
	_tween.tween_property(_shown, "modulate:a", 0.0, FADE)
	_tween.tween_interval(LINE_GAP)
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
