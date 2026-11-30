class_name MemoryPlace
extends Node3D
## One memory of the lake, see DESIGN.md "Game loop":
## 1. its Fragment only exists on one side (the reflection, or the surface if
##    fragment_in_reflection is off); the boat picks it up by sailing close,
## 2. the fragment is carried across a Shift,
## 3. on the other side, sailing close to the DropPoint drops it: the Scene appears
##    and stays (in both worlds), its line plays, the camera settles on SceneCamera.
## Move the Fragment, DropPoint, Scene and SceneCamera children in the editor to set it up.
## main.gd calls update() every frame and reacts to the events it returns.

enum State { WAITING, CARRIED, DONE }

@export var memory_id := "jetty"  ## also the name of its music layer: assets/audio/memory_<id>.ogg
@export_group("Dialogue keys (data/dialogue.json)")
@export var dialogue_found := ""   ## Rynka, when the fragment is found
@export var dialogue_scene := ""   ## the spectral scene's line
@export var dialogue_after := ""   ## Rynka, next time in the reflection
@export_group("Distances")
@export_range(0.5, 10.0, 0.1, "suffix:m") var pick_radius := 2.6
@export_range(0.5, 15.0, 0.1, "suffix:m") var drop_radius := 4.5
@export var fragment_in_reflection := true  ## off: found on the surface, brought to the reflection
@export var hangs_on_boat := true  ## the fragment then hangs on the boat (the lantern); else it floats above it
@export_range(0.0, 60.0, 0.5, "suffix:m") var hint_radius := 22.0  ## from the wrong side, a pillar of light shows where the fragment waits (0: never)
@export_group("Story")
@export var reveals_colors := false  ## after its scene, a travelling shot visits every memory and gives them their colours
@export var final := false           ## after its scene, the lantern goes out and Rynka asks the last question
@export_group("Showing the way")
@export var announce := false  ## when this memory opens, the camera first shows its place, with the line unlock_<id> (off: her fox's leaps show the way)
@export var showcase: Node3D  ## what the camera shows then (default: its DropPoint)
@export_range(0.0, 80.0, 0.5, "suffix:m") var exit_radius := 0.0  ## after its scene, Rynka first leads the boat this far out (by the ReturnRoute, backwards) before showing the next place (0: right away)

const CUE_COLOR := Color("#bff6ff")
const HINT_COLOR := Color("#ffc8ec")
const NEAR_DISTANCE := 26.0  # m: without a fragment, Rynka's dialogue_found plays this close to the place
const CARRY_OFFSET := Vector3(0, 1.8, 0)  # where a carried fragment floats, above the boat
const CARRY_SCALE := 0.55
const SPECTRAL_COLOR := Color("#d6dde8")  # silver: the memories have no colour until the reveal
const TRUE_COLORS := {"hender": Color("#36f0d2"), "rynka": Color("#ff70c8")}  # their colours at the reveal (as on the boat)

var _true_colors := {}  # SpiritFlame -> its colour, given back by reveal_colors()

var state := State.WAITING
var active := true  # set by main.gd: memories open one after the other
var _t := 0.0
var _fragment_home := Vector3.ZERO
var _cue: MeshInstance3D
var _cue_mat: StandardMaterial3D
var _hint: Node3D  # the pillar of light and its ring, seen from the wrong side
var _hint_mat: StandardMaterial3D
var _hinted := false
var _has_fragment := true


func has_fragment() -> bool:
	return _has_fragment

@onready var fragment: Node3D = get_node_or_null("Fragment")  ## none: just reach the DropPoint (the fog, the last day)
@onready var drop_point: Node3D = $DropPoint
@onready var scene: Node3D = $Scene
@onready var scene_camera: Node3D = $SceneCamera


func _ready() -> void:
	add_to_group("memories")
	_has_fragment = fragment != null
	if not fragment:  # no object to bring: the memory plays when the boat reaches its place
		fragment = Node3D.new()
		fragment.name = "Fragment"
		add_child(fragment)
		fragment.global_position = drop_point.global_position
		hint_radius = 0.0
	_fragment_home = fragment.position
	scene.visible = false
	# the spirits in the scene are silver; their colours (set in the editor) come back at the reveal
	for f in scene.find_children("*", "SpiritFlame"):
		var c: Color = f.color
		if c.s < 0.2:  # left silver in the editor: each spirit's own colour, by its name
			c = TRUE_COLORS.get(String(f.name).to_lower(), c)
		_true_colors[f] = c
		f.color = SPECTRAL_COLOR
		f.spark_color = SPECTRAL_COLOR.lightened(0.4)
	# a soft pulsing ring on the water: "bring it back here" (surface, while carrying)
	_cue_mat = MeshUtils.glow_material(CUE_COLOR, 0.4)
	_cue_mat.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
	_cue = MeshUtils.quad(self, Vector2.ONE * drop_radius * 2.0, _cue_mat)
	var p := drop_point.global_position
	_cue.global_position = Vector3(p.x, 0.12, p.z)
	_cue.rotation.x = -PI / 2.0
	_cue.visible = false
	# "it is on the other side": a soft pillar of light where the fragment waits, and a ring
	_hint = Node3D.new()
	add_child(_hint)
	_hint_mat = MeshUtils.glow_material(HINT_COLOR, 0.5)
	_hint_mat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	MeshUtils.quad(_hint, Vector2(1.6, 9.0), _hint_mat, Vector3(0, 3.5, 0))
	var ring_mat := MeshUtils.glow_material(HINT_COLOR, 0.6)
	ring_mat.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
	var ring := MeshUtils.quad(_hint, Vector2.ONE * pick_radius * 2.0, ring_mat, Vector3(0, 0.1, 0))
	ring.rotation.x = -PI / 2.0
	var f := fragment.global_position
	_hint.global_position = Vector3(f.x, 0, f.z)
	_hint.visible = false


## Returns "picked", "delivered", "hint" (the first time its light is seen from the wrong side)
## or "" for this frame.
## `settled`: the last Shift is over (a scene never starts while we are still crossing)
func update(dt: float, boat: Vector3, in_reflection: bool, settled := true) -> String:
	_t += dt
	if not active:  # an earlier memory is not complete yet
		fragment.visible = false
		_cue.visible = false
		_hint.visible = false
		return ""
	var on_fragment_side := in_reflection == fragment_in_reflection
	_hint.visible = state == State.WAITING and not on_fragment_side \
			and _flat_distance(boat, _hint.global_position) < hint_radius
	if _hint.visible:
		_hint_mat.albedo_color.a = 0.35 + 0.2 * sin(_t * 2.6)
		if not _hinted and settled:
			_hinted = true
			return "hint"
	var floating := state == State.CARRIED and not hangs_on_boat
	fragment.visible = (state == State.WAITING and on_fragment_side) or floating
	_cue.visible = state == State.CARRIED and not on_fragment_side
	var bob := Vector3(0, sin(_t * 1.4) * 0.12, 0)
	if state == State.WAITING:
		fragment.position = _fragment_home + bob
	elif floating:  # follows the boat, smaller so it does not hide the way
		var target := boat + CARRY_OFFSET + bob
		fragment.global_position = fragment.global_position.lerp(target, minf(1.0, dt * 4.0))
		fragment.scale = fragment.scale.lerp(Vector3.ONE * CARRY_SCALE, minf(1.0, dt * 2.0))
	if fragment.visible:
		fragment.rotation.y += dt * 0.6
	if _cue.visible:
		_cue_mat.albedo_color.a = 0.35 + 0.25 * sin(_t * 2.2)
	match state:
		State.WAITING when not has_fragment():
			var d := _flat_distance(boat, drop_point.global_position)
			if settled and d < drop_radius:
				state = State.DONE
				return "delivered"
			if not _hinted and d < NEAR_DISTANCE:  # on the way there: Rynka's dialogue_found
				_hinted = true
				return "near"
		State.WAITING:
			if on_fragment_side and _flat_distance(boat, fragment.global_position) < pick_radius:
				state = State.CARRIED
				return "picked"
		State.CARRIED:
			if settled and not on_fragment_side and _flat_distance(boat, drop_point.global_position) < drop_radius:
				state = State.DONE
				fragment.visible = false
				return "delivered"
	return ""


## The spectral scene grows in (called by main.gd when the fragment is delivered)
func show_scene(duration: float) -> void:
	scene.visible = true
	scene.scale = Vector3.ONE * 0.01
	create_tween().tween_property(scene, "scale", Vector3.ONE, duration).set_trans(Tween.TRANS_SINE)


## Where Rynka's guide leads: along the optional child Path3D "Route" (draw it in the editor,
## from the hub to the fragment), then to the fragment, or to the DropPoint once carried
func guide_route(boat: Vector3) -> PackedVector3Array:
	var pts := PackedVector3Array()
	var route := get_node_or_null("Route") as Path3D
	if state == State.CARRIED:  # the optional "ReturnRoute" leads back (out of the cave...)
		route = get_node_or_null("ReturnRoute") as Path3D
		if not route:
			return PackedVector3Array([boat, drop_point.global_position])
	if route and route.curve:
		for i in route.curve.point_count:
			pts.append(route.to_global(route.curve.get_point_position(i)))
	pts.append(drop_point.global_position if state == State.CARRIED else fragment.global_position)
	return pts


## The way out after the scene (exit_radius): the ReturnRoute, backwards
func exit_route() -> PackedVector3Array:
	var pts := PackedVector3Array()
	var route := get_node_or_null("ReturnRoute") as Path3D
	if route and route.curve:
		for i in range(route.curve.point_count - 1, -1, -1):
			pts.append(route.to_global(route.curve.get_point_position(i)))
	return pts


## Inside exit_radius of the place (the boat has not left yet)
func holds(boat: Vector3) -> bool:
	return _flat_distance(boat, global_position) < exit_radius


## Where the camera looks when this memory opens
func showcase_point() -> Vector3:
	return (showcase if showcase else drop_point).global_position


## The reveal (memory 5): the spirits get their true colours back
func reveal_colors() -> void:
	for f: SpiritFlame in _true_colors:
		f.color = _true_colors[f]
		f.spark_color = Color(0.56, 0.98, 1.0) if String(f.name).to_lower() == "rynka" else Color(0, 0, 0, 0)  # her sparks, as on the boat


func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
