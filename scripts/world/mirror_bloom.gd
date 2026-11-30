@tool
class_name MirrorBloom
extends Node3D
## A little play with the Shift, off the story: a few closed buds floating on the water.
## Shift near them (within `reach`) and they open, glowing, and stay open on both sides.
## The first bloom opened in the game, and the last one, each give Rynka a line
## (keys in data/dialogue.json). Built in code: place it on open water in the editor.

signal ripple(x: float, z: float, amp: float)  ## main.gd draws rings on the water

@export_range(1, 12) var count := 5:  ## flowers in this patch
	set(v):
		count = v
		_rebuild()
@export_range(0.3, 6.0, 0.1, "suffix:m") var spread := 1.6:  ## how far apart they float
	set(v):
		spread = v
		_rebuild()
@export_range(2.0, 30.0, 0.5, "suffix:m") var reach := 10.0  ## a Shift this close opens them
@export var color := Color("#ff8fd6"):
	set(v):
		color = v
		_rebuild()
@export var pattern_seed := 1:  ## a different value scatters them differently
	set(v):
		pattern_seed = v
		_rebuild()

const PETALS := 6
const CLOSED := -1.25          # petal angle when closed (rad): standing up, folded over the heart
const OPEN := -0.15            # ...when open: lying almost flat
const OPEN_TIME := 1.6         # s for a flower to open
const STAGGER := 0.18          # s between two flowers of the patch opening
const FIRST_KEY := "wonder_bloom"       # Rynka, the first time a patch opens
const ALL_KEY := "wonder_all_blooms"    # ...and when every patch on the lake is open

static var opened_patches := 0

var is_open := false
var _built: Node3D
var _flowers: Array[Node3D] = []
var _petals: Array = []        # per flower: its petal pivots
var _glows: Array[MeshInstance3D] = []
var _t := 0.0


func _ready() -> void:
	if not Engine.is_editor_hint():
		add_to_group("shift_toys")
	_rebuild()


func _process(dt: float) -> void:
	if Engine.is_editor_hint():
		return
	_t += dt
	for i in _flowers.size():  # they bob a little on the water
		_flowers[i].position.y = 0.03 + sin(_t * 1.3 + i * 1.7) * 0.015
		_flowers[i].rotation.y += dt * (0.05 + 0.03 * (i % 3))  # and turn slowly


## The Shift just happened (main.gd). Returns a line for Rynka, or ""
func shifted(boat: Vector3, _in_reflection: bool) -> String:
	if is_open or not is_visible_in_tree():
		return ""
	if Vector2(boat.x - global_position.x, boat.z - global_position.z).length() > reach:
		return ""
	is_open = true
	for i in _flowers.size():
		var delay := i * STAGGER
		for p in _petals[i]:
			var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_interval(delay)
			tw.tween_property(p, "rotation:x", OPEN, OPEN_TIME)
		var g := _glows[i]
		var gt := create_tween()
		gt.tween_interval(delay)
		gt.tween_property(g, "transparency", 0.0, OPEN_TIME)
		var f := _flowers[i].global_position
		get_tree().create_timer(delay + 0.3).timeout.connect(func(): ripple.emit(f.x, f.z, 0.5))
	opened_patches += 1
	if opened_patches == 1:
		return FIRST_KEY
	if opened_patches == get_tree().get_nodes_in_group("shift_toys").filter(func(n): return n is MirrorBloom).size():
		return ALL_KEY
	return ""


func _rebuild() -> void:
	if not is_inside_tree():
		return
	if _built:
		_built.queue_free()
	_built = Node3D.new()
	add_child(_built)
	_flowers.clear()
	_petals.clear()
	_glows.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = pattern_seed
	var petal_mat := MeshUtils.toon(color)
	petal_mat.emission_enabled = true  # they light up softly from within
	petal_mat.emission = color
	petal_mat.emission_energy_multiplier = 0.6
	var heart_mat := MeshUtils.toon(Color("#fff1c4"))
	heart_mat.emission_enabled = true
	heart_mat.emission = Color("#fff1c4")
	heart_mat.emission_energy_multiplier = 1.5
	var pad_mat := MeshUtils.toon(Color("#2f4a45"))
	for i in count:
		var f := Node3D.new()
		var a := rng.randf() * TAU
		var r := spread * sqrt(rng.randf())
		f.position = Vector3(cos(a) * r, 0.03, sin(a) * r)
		f.rotation.y = rng.randf() * TAU
		f.scale = Vector3.ONE * rng.randf_range(1.3, 1.7)  # big enough to read from the boat
		_built.add_child(f)
		# a round leaf under it
		var pad := MeshInstance3D.new()
		var pm := CylinderMesh.new()
		pm.top_radius = 0.32
		pm.bottom_radius = 0.32
		pm.height = 0.02
		pm.radial_segments = 14
		pad.mesh = pm
		pad.material_override = pad_mat
		pad.position.y = -0.02
		f.add_child(pad)
		# the petals, each on a pivot at the heart: closed, they stand and fold over it
		var pivots: Array[Node3D] = []
		for k in PETALS:
			var pivot := Node3D.new()
			pivot.rotation.y = k * TAU / PETALS
			pivot.rotation.x = OPEN if is_open else CLOSED
			f.add_child(pivot)
			var petal := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.09
			sm.height = 0.18
			sm.radial_segments = 8
			sm.rings = 4
			petal.mesh = sm
			petal.material_override = petal_mat
			petal.scale = Vector3(0.8, 0.18, 1.6)  # long and thin
			petal.position = Vector3(0, 0, 0.13)
			pivot.add_child(petal)
			pivots.append(pivot)
		_petals.append(pivots)
		var heart := MeshInstance3D.new()
		var hm := SphereMesh.new()
		hm.radius = 0.045
		hm.height = 0.09
		heart.mesh = hm
		heart.material_override = heart_mat
		heart.position.y = 0.03
		f.add_child(heart)
		# its glow, only once open
		var glow := MeshUtils.quad(f, Vector2.ONE * 0.9, MeshUtils.glow_material(color, 0.55), Vector3(0, 0.08, 0))
		glow.transparency = 0.0 if is_open else 1.0
		_glows.append(glow)
		_flowers.append(f)
