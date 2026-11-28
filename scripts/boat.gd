class_name Boat
extends Node3D
## The player's boat (boat.tscn): steering with physical keys (ZQSD on AZERTY = WASD on
## QWERTY, or the arrows), bumping into blocking LakeProps, bobbing on the water.
## It carries Hender's flame, Rynka's flame (only seen in the reflection), the lantern
## (once found) and Rynka's aura. main.gd calls step() every frame.

signal ripple(x: float, z: float, amp: float)  ## main.gd draws a ring on the water

const RYNKA_LAYER := 4             # render layer the main camera only sees in the reflection
const RYNKA_REFLECTION_LAYER := 5  # render layer only the mirror camera sees (her reflection)
const HULL_RADIUS := 0.55          # m: half the boat's width (BoatModel.HALF_WIDTH)
const HULL_HALF_LENGTH := 1.2      # m: from the middle to the bow and stern circles (tips at 1.75)

@export_range(0.5, 6.0, 0.1) var max_speed := 2.2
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

@onready var rynka_flame: SpiritFlame = $RynkaFlame
@onready var rynka_reflection: SpiritFlame = $RynkaReflection
@onready var lantern: Node3D = $Lantern
@onready var lantern_light: OmniLight3D = $Lantern/Light
@onready var lantern_core: MeshInstance3D = $Lantern/Core
@onready var lantern_glow: MeshInstance3D = $Lantern/Glow
@onready var aura: BoatAura = $Aura


func _ready() -> void:
	set_lantern(false)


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


## The hull, seen from above: three circles from the stern to the bow
func hull_points(p: Vector3, h: float) -> Array[Vector3]:
	var fwd := Vector3(-sin(h), 0, -cos(h)) * HULL_HALF_LENGTH
	return [p - fwd, p, p + fwd]


func _on_water(p: Vector3, h: float) -> bool:
	for q in hull_points(p, h):
		var held := false
		for w in waterways:
			if w.holds(q, HULL_RADIUS):
				held = true
				break
		if not held:
			return false
	return true


func _bump_obstacles() -> void:
	for o in obstacles:
		for q in hull_points(pos, heading):
			if not o.blocks(q, HULL_RADIUS):
				continue
			var out := o.push_out(q, HULL_RADIUS)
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
