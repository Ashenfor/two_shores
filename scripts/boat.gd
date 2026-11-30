class_name Boat
extends Node3D
## The player's boat (boat.tscn): steering with physical keys (ZQSD on AZERTY = WASD on
## QWERTY, or the arrows), bumping into blocking LakeProps, bobbing on the water.
## It carries Hender's flame, Rynka's flame (only seen in the reflection), the lantern
## (once found) and Rynka's aura. main.gd calls step() every frame.

signal ripple(x: float, z: float, amp: float)  ## main.gd draws a ring on the water

const RYNKA_LAYER := 4             # render layer the main camera only sees in the reflection
const RYNKA_REFLECTION_LAYER := 5  # render layer only the mirror camera sees (her reflection)
const HULL_CIRCLES := 5            # the hitbox: circles in a row along the boat
const WATER_Y := 0.02              # the water line in the boat's own space (it floats a little low)
const STATIONS := 17               # points along the boat where the water line's width is measured
const WATERLINE_MARGIN := 0.02     # m kept inside the hull, so no gap opens between water and hull

@export_range(0.5, 6.0, 0.1) var max_speed := 2.2
@export var fit_hitbox := true  ## at start, the hitbox is measured on the model (under "Model"); off: the two values below
@export_range(0.2, 2.0, 0.01, "suffix:m") var hull_radius := 0.55  ## the hitbox circles' radius
@export_range(0.0, 3.0, 0.01, "suffix:m") var hull_half_length := 1.2  ## from the middle to the first and last circle
@export_range(0.1, 5.0, 0.1) var acceleration := 1.1
@export_range(0.1, 3.0, 0.05) var turn_speed := 0.55

static var current := Vector3.ZERO  ## where the boat is (read by other objects)

var pos := Vector3.ZERO
var heading := 0.0
var vel := 0.0
var turn := 0.0
var roll := 0.0                # set by main.gd during a Shift
var frozen := false            # true while a spectral scene plays
var test_forward := false      # screenshot tests: hold "forward"
var light_boost := 1.0         # the lantern shines brighter and further in the dark (set by main.gd)
var waterways: Array[Waterway] = []  # where the boat may sail (see Waterway)
var obstacles: Array[LakeProp] = []
var rivers: Array[River] = []
var _t := 0.0
var _last_shore_ripple := -10.0
var _hull_offset := 0.0            # where the middle of the circles is (the hull is not symmetric)
var waterline_half := PackedFloat32Array()  ## the hull's half width at the water line, bow to stern
var waterline_len := 0.0           ## half its length there (0: unknown)

@onready var rynka_flame: SpiritFlame = $RynkaFlame
@onready var rynka_reflection: SpiritFlame = $RynkaReflection
@onready var lantern: Node3D = $Lantern
@onready var lantern_light: OmniLight3D = $Lantern/Light
@onready var lantern_core: MeshInstance3D = $Lantern/Core
@onready var lantern_glow: MeshInstance3D = $Lantern/Glow
@onready var aura: BoatAura = $Aura


func _ready() -> void:
	set_lantern(false)
	_measure_hull()


## The hull's triangles in the boat's own space (the model under "Model", paddles left out)
func _hull_triangles() -> PackedVector3Array:
	var tris := PackedVector3Array()
	var model := get_node_or_null("Model")
	if not model:
		return tris
	var to_boat := global_transform.affine_inverse()
	for m in model.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if not mi.visible or String(mi.name).to_lower().contains("paddle") or mi.mesh == null:
			continue
		var xf := to_boat * mi.global_transform
		for s in mi.mesh.get_surface_count():
			var arr := mi.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			if idx.is_empty():
				for i in v.size():
					tris.append(xf * v[i])
			else:
				for i in idx:
					tris.append(xf * v[i])
	return tris


## Fits the hitbox to the model (circles covering the hull seen from above), and finds the
## water line's shape, so the water can be kept out of the hull (main.gd, hull_mask.gdshaderinc)
func _measure_hull() -> void:
	var tris := _hull_triangles()
	if tris.is_empty():
		return
	# the outline seen from above: the widest point every few centimetres along the boat
	var zmin := INF
	var zmax := -INF
	for p in tris:
		zmin = minf(zmin, p.z)
		zmax = maxf(zmax, p.z)
	const SLICES := 32
	var widest := PackedFloat32Array()
	widest.resize(SLICES + 1)
	for p in tris:
		var k := roundi((p.z - zmin) / (zmax - zmin) * SLICES)
		widest[k] = maxf(widest[k], absf(p.x))
	if fit_hitbox:
		_fit_circles(zmin, zmax, widest)
	# the water line: where the hull's triangles cross the water
	var cross: Array[Vector2] = []
	for i in range(0, tris.size() - 2, 3):
		for e in [[0, 1], [1, 2], [2, 0]]:
			var a := tris[i + e[0]]
			var b := tris[i + e[1]]
			if (a.y - WATER_Y) * (b.y - WATER_Y) < 0.0:
				var q := a.lerp(b, (WATER_Y - a.y) / (b.y - a.y))
				cross.append(Vector2(q.x, q.z))
	if cross.is_empty():
		return
	for c in cross:
		waterline_len = maxf(waterline_len, absf(c.y))
	waterline_half.resize(STATIONS)
	waterline_half.fill(-1.0)
	for c in cross:
		var k := roundi((c.y / waterline_len * 0.5 + 0.5) * (STATIONS - 1))
		waterline_half[k] = maxf(waterline_half[k], absf(c.x))
	# stations with no crossing: in between, from their neighbours; at the ends, nothing
	for k in STATIONS:
		if waterline_half[k] >= 0.0:
			continue
		var lo := k - 1
		while lo >= 0 and waterline_half[lo] < 0.0:
			lo -= 1
		var hi := k + 1
		while hi < STATIONS and waterline_half[hi] < 0.0:
			hi += 1
		if lo < 0 or hi >= STATIONS:
			waterline_half[k] = 0.0
		else:
			waterline_half[k] = lerpf(waterline_half[lo], waterline_half[hi], float(k - lo) / (hi - lo))
	for k in STATIONS:
		waterline_half[k] = maxf(0.0, waterline_half[k] - WATERLINE_MARGIN)


## The fewest-overlap row of circles covering the outline: tries a few end positions and keeps
## the one needing the smallest radius
func _fit_circles(zmin: float, zmax: float, widest: PackedFloat32Array) -> void:
	var outline: Array[Vector2] = []
	for k in widest.size():
		outline.append(Vector2(widest[k], lerpf(zmin, zmax, float(k) / (widest.size() - 1))))
	var half_width := 0.0
	for o in outline:
		half_width = maxf(half_width, o.x)
	var best := INF
	for i in 8:
		for j in 8:
			var a := zmin + half_width * (0.3 + 0.1 * i)  # first circle's centre (bow)
			var b := zmax - half_width * (0.3 + 0.1 * j)  # last one's (stern)
			var r := 0.0
			for o in outline:
				var near := INF
				for c in HULL_CIRCLES:
					var cz := lerpf(a, b, float(c) / (HULL_CIRCLES - 1))
					near = minf(near, Vector2(o.x, o.y - cz).length())
				r = maxf(r, near)
			if r < best:
				best = r
				hull_radius = r
				hull_half_length = (b - a) / 2.0
				_hull_offset = (a + b) / 2.0


func place(p: Vector3, h: float) -> void:
	pos = Vector3(p.x, 0, p.z)
	heading = h
	vel = 0.0


## Rynka is on the boat only in the reflection; on the surface only her reflection shows
func set_world(in_reflection: bool) -> void:
	rynka_flame.light_enabled = in_reflection
	rynka_reflection.visible = not in_reflection


## The lantern hangs on the pole once found (it is the jetty's fragment)
func set_lantern(on: bool) -> void:
	lantern.visible = on
	for c in get_children():  # the crook's cord shows with the lantern
		if c.has_method("set_lantern"):
			c.set_lantern(on)


func set_lantern_color(c: Color) -> void:
	var flick := 0.85 + 0.15 * sin(_t * 13.0) * sin(_t * 7.3)
	lantern_light.light_color = c
	lantern_light.light_energy = 1.2 * flick * light_boost
	lantern_light.omni_attenuation = 1.6 / light_boost  # the light reaches further, softly
	(lantern_core.material_override as StandardMaterial3D).albedo_color = c * (1.0 + flick)
	(lantern_glow.material_override as StandardMaterial3D).albedo_color = Color(c.r, c.g, c.b, 0.55)


func step(dt: float) -> void:
	_t += dt
	var before := pos
	var heading_before := heading
	var fwd := float(_key(KEY_W, KEY_UP)) - float(_key(KEY_S, KEY_DOWN))
	var steer := float(_key(KEY_A, KEY_LEFT)) - float(_key(KEY_D, KEY_RIGHT))
	if test_forward:
		fwd = 1.0
	if frozen:
		fwd = 0.0
		steer = 0.0
	vel = clampf((vel + fwd * dt * acceleration) * pow(0.55, dt), -0.8, max_speed)
	turn += (steer - turn) * minf(1.0, dt * 2.5)
	heading += turn * dt * turn_speed * (0.35 + absf(vel) * 0.5)
	pos.x += -sin(heading) * vel * dt
	pos.z += -cos(heading) * vel * dt
	_drift(dt)
	_bump_obstacles()
	_keep_on_water(before, heading_before)
	current = pos
	position = Vector3(pos.x, sin(_t * 1.1) * 0.045 - 0.02, pos.z)
	rotation = Vector3(sin(_t * 0.7) * 0.025, heading, roll + sin(_t * 0.9) * 0.03 - turn * 0.05 * absf(vel))
	aura.update(dt, absf(vel) / max_speed)
	rynka_flame.motion = absf(vel) / max_speed  # her tail shows while we move
	rynka_reflection.motion = rynka_flame.motion


## Stays on the water: if the move ends on land, slide along the shore (or stay put)
func _keep_on_water(before: Vector3, heading_before: float) -> void:
	if waterways.is_empty() or _on_water(pos, heading):
		return
	var hit := pos
	if _on_water(Vector3(pos.x, 0, before.z), heading):
		pos.z = before.z
	elif _on_water(Vector3(before.x, 0, pos.z), heading):
		pos.x = before.x
	elif _on_water(before, heading):
		pos = before
	else:  # turning pushed the bow or the stern onto the shore: undo the turn too
		pos = before
		heading = heading_before
		turn = 0.0
	vel *= 0.9
	if _t - _last_shore_ripple > 0.8:  # the shore answers with a ripple
		_last_shore_ripple = _t
		ripple.emit(hit.x, hit.z, 0.7)


## The hull, seen from above: circles in a row from the bow to the stern
func hull_points(p: Vector3, h: float) -> Array[Vector3]:
	var back := Vector3(sin(h), 0, cos(h))  # the boat's +z (toward the stern)
	var pts: Array[Vector3] = []
	for c in HULL_CIRCLES:
		var z := _hull_offset + lerpf(-hull_half_length, hull_half_length, float(c) / (HULL_CIRCLES - 1))
		pts.append(p + back * z)
	return pts


func _on_water(p: Vector3, h: float) -> bool:
	for q in hull_points(p, h):
		var held := false
		for w in waterways:
			if w.holds(q, hull_radius):
				held = true
				break
		if not held:
			return false
	return true


func _bump_obstacles() -> void:
	for o in obstacles:
		for q in hull_points(pos, heading):
			if not o.blocks(q, hull_radius):
				continue
			var out := o.push_out(q, hull_radius)
			pos += Vector3(out.x - q.x, 0, out.z - q.z)  # move the whole boat by what that part needed
			if absf(vel) > 0.3:  # a ripple where the hull touched
				ripple.emit(q.x, q.z, 0.6)
			vel *= 0.85
			break


## Rivers carry the boat along (see River)
func _drift(dt: float) -> void:
	for r in rivers:
		var flow := r.flow_at(pos)
		if flow != Vector3.ZERO:
			pos += flow * dt
			if randf() < dt * 1.5:  # small ripples in the current
				ripple.emit(pos.x + flow.x * 0.6, pos.z + flow.z * 0.6, 0.35)


func _key(a: Key, b: Key) -> bool:
	return Input.is_physical_key_pressed(a) or Input.is_physical_key_pressed(b)
