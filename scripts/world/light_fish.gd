@tool
class_name LightFish
extends Node3D
## A little play with the Shift, off the story: a small school of fish of light roaming just
## under the surface (only their glow shows through the water): it wanders, darts, shies away
## from the boat. Shift near them (within `reach`) and
## they leap out of the water together, one after the other, then circle again.
## The first time, Rynka has a line (data/dialogue.json). Place it on open water.

signal ripple(x: float, z: float, amp: float)  ## main.gd draws rings on the water

@export_range(1, 12) var count := 6:  ## fish in this school
	set(v):
		count = v
		_rebuild()
@export_range(0.5, 8.0, 0.1, "suffix:m") var swim_radius := 3.5:  ## how far from here they roam
	set(v):
		swim_radius = v
		_rebuild()
@export_range(2.0, 30.0, 0.5, "suffix:m") var reach := 11.0  ## a Shift this close makes them leap
@export var color := Color("#7ff5e0"):
	set(v):
		color = v
		_rebuild()

const SWIM_SPEED := 0.9        # how fast the school goes along its wandering way
const FOLLOW_LAG := 1.6        # each fish follows the one before, this much later
const DART_EVERY := Vector2(5.0, 11.0)  # s between two quick darts (random)
const DART_TIME := 1.2         # s a dart lasts
const DART_SPEED := 2.5
const SHY_DISTANCE := 6.0      # m: the boat this close, they shy away
const SHY_PUSH := 3.5          # m they move away
const LEAP_TIME := 1.1         # s in the air
const LEAP_HEIGHT := 1.5       # m
const LEAP_OUT := 2.2          # m outward, from the circle
const STAGGER := 0.2           # s between two fish leaping
const NO_REFLECTION_LAYER := 3
const FIRST_KEY := "wonder_fish"   # Rynka, the first time a school leaps

static var leapt_once := false

var _built: Node3D
var _fish: Array[Node3D] = []     # the leaping bodies
var _glints: Array[MeshInstance3D] = []  # their glow under the surface
var _leap_t: Array[float] = []    # time into each fish's leap (< 0: waiting, INF: swimming)
var _leap_from: Array[Vector3] = []
var _leap_dir: Array[Vector3] = []
var _school_t := 0.0
var _phase := Vector3.ZERO       # each school wanders its own way
var _dart := 0.0
var _dart_left := 3.0
var _flee := Vector3.ZERO


func _ready() -> void:
	if not Engine.is_editor_hint():
		add_to_group("shift_toys")
	_rebuild()


## The Shift just happened (main.gd). Returns a line for Rynka, or ""
func shifted(boat: Vector3, _in_reflection: bool) -> String:
	if not is_visible_in_tree() or Vector2(boat.x - global_position.x, boat.z - global_position.z).length() > reach:
		return ""
	for i in _leap_t.size():
		if _leap_t[i] == INF:  # (one already in the air finishes its leap)
			_leap_t[i] = -i * STAGGER
			_leap_from[i] = _swim_pos(i)
			_leap_dir[i] = _heading(i)
	if leapt_once:
		return ""
	leapt_once = true
	return FIRST_KEY


## Where the school's leader is at school time `t`: a wandering line (a few slow waves mixed),
## never further than `swim_radius` from home, so it seems to roam rather than turn in circles
func _path(t: float) -> Vector3:
	var x := sin(t * 0.23 + _phase.x) * 0.6 + sin(t * 0.51 + _phase.y) * 0.3 + sin(t * 1.13 + _phase.z) * 0.1
	var z := cos(t * 0.19 + _phase.y) * 0.6 + sin(t * 0.47 + _phase.z) * 0.3 + cos(t * 0.97 + _phase.x) * 0.1
	return Vector3(x, 0, z) * swim_radius


## Fish `i` follows the leader's way a little later, a bit to one side (a loose, moving school)
func _swim_pos(i: int) -> Vector3:
	var lag := _school_t - i * FOLLOW_LAG
	var p := _path(lag)
	var h := _path(lag + 0.05) - p
	var side := Vector3(-h.z, 0, h.x).normalized()
	var spread := sin(_school_t * 0.6 + i * 1.9) * 0.35 + (float(i % 3) - 1.0) * 0.45
	return p + side * spread + _flee


func _heading(i: int) -> Vector3:
	var lag := _school_t - i * FOLLOW_LAG
	var h := _path(lag + 0.05) - _path(lag)
	return h.normalized() if h.length() > 0.0001 else Vector3.FORWARD


func _process(dt: float) -> void:
	if Engine.is_editor_hint() or _fish.is_empty():
		return
	# the school's pace: cruising, slowing to a drift, now and then a quick dart
	_dart_left -= dt
	if _dart_left <= 0.0:
		_dart_left = randf_range(DART_EVERY.x, DART_EVERY.y)
		_dart = 1.0
	_dart = maxf(0.0, _dart - dt / DART_TIME)
	var pace := (0.55 + 0.45 * sin(_school_t * 0.31 + _phase.z)) * SWIM_SPEED + _dart * DART_SPEED
	_school_t += dt * pace
	# the boat comes close: they shy away from it, and come back slowly once it has gone
	var boat := Boat.current - global_position
	boat.y = 0.0
	var away := Vector3.ZERO
	var mid := _path(_school_t)
	if (mid - boat).length() < SHY_DISTANCE:
		away = (mid - boat).normalized() * SHY_PUSH
	_flee = _flee.lerp(away, minf(1.0, dt * (1.5 if away != Vector3.ZERO else 0.3)))
	for i in _fish.size():
		var f := _fish[i]
		var g := _glints[i]
		if _leap_t[i] == INF:  # swimming: a glow under the water, stretched along its way
			var at := _swim_pos(i)
			var h := _heading(i)
			g.position = Vector3(at.x, 0.04, at.z)
			g.basis = Basis(Vector3.UP, atan2(-h.x, -h.z)) * Basis(Vector3.RIGHT, -PI / 2.0)
			g.transparency = 0.2 + 0.25 * (1.0 - _dart) * (0.5 + 0.5 * sin(_school_t * 4.0 + i * 2.0))
			f.visible = false
			continue
		_leap_t[i] += dt
		var u := _leap_t[i] / LEAP_TIME
		if u < 0.0:  # waiting its turn
			continue
		if u >= 1.0:  # back in the water
			_leap_t[i] = INF
			var e := global_transform * f.position
			ripple.emit(e.x, e.z, 0.7)
			continue
		var from := _leap_from[i]
		var dir := _leap_dir[i]
		if not f.visible:  # out of the water
			f.visible = true
			var s := global_transform * from
			ripple.emit(s.x, s.z, 0.6)
		var y := 4.0 * LEAP_HEIGHT * u * (1.0 - u)
		f.position = from + dir * LEAP_OUT * u + Vector3(0, y, 0)
		f.look_at(global_transform * (f.position + dir), Vector3.UP)  # facing where it leaps
		f.rotation.x = atan(4.0 * LEAP_HEIGHT * (1.0 - 2.0 * u) / (LEAP_OUT + 1.0)) * 0.8  # nose follows the arc
		g.transparency = 1.0


func _rebuild() -> void:
	if not is_inside_tree():
		return
	if _built:
		_built.queue_free()
	_built = Node3D.new()
	add_child(_built)
	_fish.clear()
	_glints.clear()
	_leap_t.clear()
	_leap_from.clear()
	_leap_dir.clear()
	var h := absf(global_position.x * 12.9898 + global_position.z * 78.233)
	_phase = Vector3(fmod(h, TAU), fmod(h * 1.7, TAU), fmod(h * 2.3, TAU))
	_school_t = fmod(h, 50.0)
	var body_mat := MeshUtils.toon(color)
	body_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED  # a body of light
	body_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	body_mat.albedo_color = Color(color.r, color.g, color.b, 0.85)
	var glint_mat := MeshUtils.glow_material(color, 1.0)
	glint_mat.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
	for i in count:
		var f := Node3D.new()
		f.visible = Engine.is_editor_hint()
		f.scale = Vector3.ONE * 1.6  # big enough to be seen from the boat
		_built.add_child(f)
		var body := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.1
		sm.height = 0.2
		body.mesh = sm
		body.material_override = body_mat
		body.scale = Vector3(0.7, 0.9, 2.2)  # long along its nose (-z, it looks along -z)
		f.add_child(body)
		var tail := MeshInstance3D.new()
		var pm := PrismMesh.new()
		pm.size = Vector3(0.22, 0.16, 0.03)
		tail.mesh = pm
		tail.material_override = body_mat
		tail.rotation = Vector3(PI / 2.0, 0, PI / 2.0)
		tail.position = Vector3(0, 0, 0.26)
		f.add_child(tail)
		MeshUtils.quad(f, Vector2.ONE * 0.7, MeshUtils.glow_material(color, 0.5))  # a halo
		var a := i * TAU / count
		f.position = Vector3(cos(a), 0.3, sin(a)) * swim_radius
		var g := MeshUtils.quad(_built, Vector2(0.55, 1.2), glint_mat, Vector3(cos(a) * swim_radius, 0.04, sin(a) * swim_radius))
		g.rotation.x = -PI / 2.0  # lying on the water
		g.layers = 1 << (NO_REFLECTION_LAYER - 1)
		_fish.append(f)
		_glints.append(g)
		_leap_t.append(INF)
		_leap_from.append(Vector3.ZERO)
		_leap_dir.append(Vector3.FORWARD)
