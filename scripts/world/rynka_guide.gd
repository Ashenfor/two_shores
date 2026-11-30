class_name RynkaGuide
extends Node3D
## Rynka shows the way: her fox spirit goes ahead of the boat along the route to the next goal
## (a memory's "Route" path, then its fragment or its place), from one spot to the next.
## At each spot she sits and waits, looking back at the boat; when the boat comes close she
## goes on. On long stretches she fades away and appears again further on, like a spirit.
## Where she ran, a path of light stays on the water. She comes when the player has not got
## any closer for a while, and once for each new goal; in dark places ("eager") she comes
## much sooner and her path stays lit like a line to follow.
## Before an obstacle that blocks this side, she leaps and dives into the water: that is
## the sign to Shift. Once the player has crossed, she comes back up and goes on.
## main.gd calls update() every frame and fills `barriers`.

signal ripple(x: float, z: float, amp: float)  ## main.gd draws rings on the water

@export var color := Color("#ff70c8")
@export_range(5.0, 120.0, 1.0, "suffix:s") var lost_after := 25.0  ## no progress for this long: she shows the way
@export_range(4.0, 40.0, 0.5, "suffix:m") var hop := 13.0  ## how far ahead each spot where she waits is
@export_range(0.5, 8.0, 0.1, "suffix:m/s") var run_speed := 4.2
@export_range(1.0, 30.0, 0.5, "suffix:s") var path_life := 9.0  ## how long her path of light stays

const PROGRESS_STEP := 2.0 # m closer to the goal that count as progress
const AGAIN_AFTER := 10.0  # s before she shows the way again, if still lost
const FIRST_DELAY := 6.0   # s after a new goal before she shows the way
const EAGER_LOST := 3.0    # in the dark: s without progress before she shows the way
const EAGER_AGAIN := 4.0
const EAGER_HOP := 10.0
const EAGER_PATH_LIFE := 45.0
const WALK_SPEED := 1.0    # m/s: the last steps before she sits
const WALK_DISTANCE := 2.5 # m walked (not run) before each spot
const VANISH_AFTER := 5.0  # m she runs in sight before fading away (on long stretches)
const GHOST_SPEED := 9.0   # m/s while she is not seen
const COME_CLOSE := 7.0    # m: the boat is this close, she goes on
const GIVE_UP := 45.0      # m: the boat is this far from her, she leaves (and comes back later)
const WANDER := 0.45       # m: she does not run in a perfectly straight line
const DOT_STEP := 0.9      # m between two lights of the path
const DOTS := 120          # lights available (reused)
const WAKE_STEP := 2.4     # m between two wake ripples
const SURFACE_OPACITY := 0.45  # on the surface she is only half there
const FADE_SPEED := 2.5    # opacity per second
const DIVE_TIME := 1.3
const DIVE_LENGTH := 2.6   # m she covers in her dive
const DIVE_HEIGHT := 0.8   # m at the top of it
const DIVE_ENTRY := 0.6    # part of the dive when her nose reaches the water
const EMERGE_TIME := 0.7
const NO_REFLECTION_LAYER := 3

enum Mode { HIDDEN, GOING, GHOST, SITTING, LEAVING, DIVING, WAITING, EMERGING }

var barriers: Array[Barrier] = []  ## one-side obstacles she warns about (set by main.gd)

var _fox: FoxSpirit
var _mode := Mode.HIDDEN
var _dots: Array[MeshInstance3D] = []
var _dot_age: Array[float] = []
var _dot_life: Array[float] = []
var _next_dot := 0
var _last_dot := -INF
var _last_wake := -INF
var _path := PackedVector3Array()
var _path_length := 0.0
var _s := 0.0          # where she is along _path
var _stop := 0.0       # the spot where she will sit
var _leg_start := 0.0  # where she started running toward this spot
var _alpha := 0.0
var _dive_t := 0.0
var _splashed := false
var _waiting_side := false  # the side she dived from
var _best := INF
var _lost := 0.0
var _goal_id := ""
var _goal_changed := false
var _eager := false


func _ready() -> void:
	_fox = FoxSpirit.new()
	_fox.color = color
	add_child(_fox)
	_fox.opacity = 0.0
	var dot_mat := MeshUtils.glow_material(color.lerp(Color.WHITE, 0.45), 1.0)
	dot_mat.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
	dot_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	for i in DOTS:  # lights lying on the water
		var d := MeshUtils.quad(self, Vector2.ONE * 1.0, dot_mat)
		d.rotation.x = -PI / 2.0
		d.layers = 1 << (NO_REFLECTION_LAYER - 1)
		d.visible = false
		_dots.append(d)
		_dot_age.append(INF)
		_dot_life.append(1.0)


## `route`: the way to the goal, ending at the goal. `goal_id` changes when the goal changes.
func update(dt: float, boat: Vector3, route: PackedVector3Array, goal_id: String, eager: bool, in_reflection: bool) -> void:
	_eager = eager
	set_goal(goal_id)
	_update_dots(dt)
	var full := 1.0 if in_reflection else SURFACE_OPACITY
	if route.is_empty() or _goal_changed:  # nothing to show, or a new goal: she leaves first
		if _mode in [Mode.GOING, Mode.GHOST, Mode.SITTING]:
			_mode = Mode.LEAVING
	match _mode:
		Mode.GOING:
			_go(dt, boat, in_reflection)
			_fade(dt, full)
		Mode.GHOST:
			_go(dt, boat, in_reflection)
			_fade(dt, 0.0)
		Mode.SITTING:
			_fade(dt, full)
			_fox.turn_toward(boat, dt, 2.0)  # she turns, unhurried, to watch the boat come
			_fox.set_pitch(0.0)
			_fox.rest(dt)
			var fox := _fox.position
			var d := Vector2(boat.x - fox.x, boat.z - fox.z).length()
			if d < COME_CLOSE and _stop < _path_length - 0.5:
				_next_leg()
			elif d > GIVE_UP:
				_mode = Mode.LEAVING
		Mode.LEAVING:
			_fade(dt, 0.0)
			if _alpha <= 0.0:
				_mode = Mode.HIDDEN
		Mode.DIVING:  # a leap forward in an arc, nose first into the water, a splash, gone
			_dive_t += dt
			var u := minf(_dive_t / DIVE_TIME, 1.0)
			var p := _here(_s + u * DIVE_LENGTH)
			var a := DIVE_HEIGHT * 4.0 / (DIVE_ENTRY * DIVE_ENTRY)  # the arc meets the water at DIVE_ENTRY
			_fox.position = Vector3(p.x, a * u * (DIVE_ENTRY - u), p.z)  # up, then on under the water
			_fox.set_pitch(atan(a * (DIVE_ENTRY - 2.0 * u) / DIVE_LENGTH) * lerpf(0.5, 1.0, minf(u / DIVE_ENTRY, 1.0)))  # the nose follows the arc, more and more
			if u > DIVE_ENTRY and not _splashed:
				_splashed = true
				ripple.emit(p.x, p.z, 1.4)
				_fox.splash(p)
			_alpha = full * (1.0 - smoothstep(DIVE_ENTRY + 0.05, 0.95, u))
			_fox.opacity = _alpha
			if u >= 1.0:
				_s += DIVE_LENGTH * DIVE_ENTRY  # where she went in: she comes out there
				_mode = Mode.WAITING
		Mode.WAITING:  # she waits under the obstacle until the player crosses to the other side
			if in_reflection != _waiting_side:
				_mode = Mode.EMERGING
				_dive_t = 0.0
				_fox.move_at(run_speed)
				_fox.splash(_here(_s), 0.7)
		Mode.EMERGING:  # she springs back up out of the water, then goes on
			_dive_t += dt
			var e := minf(_dive_t / EMERGE_TIME, 1.0)
			var p2 := _here(_s + 1.4 * e)
			_fox.position = Vector3(p2.x, -0.9 * (1.0 - e) * (1.0 - e) + 0.35 * sin(e * PI), p2.z)
			_fox.set_pitch(0.6 * (1.0 - e))
			_alpha = full * smoothstep(0.0, 0.5, e)
			_fox.opacity = _alpha
			if e >= 1.0:
				_s += 1.4
				_leg_start = _s  # in sight again for a while
				_stop = maxf(_stop, _s + WALK_DISTANCE)
				_mode = Mode.GOING
				ripple.emit(p2.x, p2.z, 0.8)
		Mode.HIDDEN:
			_fade(dt, 0.0)
	if not route.is_empty():
		_track_progress(dt, boat, route)
	_goal_changed = false


func _track_progress(dt: float, boat: Vector3, route: PackedVector3Array) -> void:
	var at := _closest_offset(route, boat)
	var remaining := _length(route) - at.y
	var wait := EAGER_LOST if _eager else lost_after
	var again := EAGER_AGAIN if _eager else AGAIN_AFTER
	if _goal_changed:
		_best = remaining
		_lost = wait - FIRST_DELAY
	elif remaining < _best - PROGRESS_STEP:
		_best = remaining
		_lost = 0.0
	else:
		_lost += dt
	if _mode == Mode.HIDDEN and _lost >= wait and remaining > 6.0:
		_start(route, at.y, boat)
		_lost = wait - again


## A new goal (memory and its state): she shows the way once, after a short moment
func set_goal(goal_id: String) -> void:
	if goal_id != _goal_id:
		_goal_id = goal_id
		_goal_changed = true


## She appears a little ahead of the boat and runs to her first spot
func _start(route: PackedVector3Array, from: float, boat: Vector3) -> void:
	_path = PackedVector3Array([Vector3(boat.x, 0, boat.z)])
	_path.append_array(_slice(route, from + 2.0))
	_path_length = _length(_path)
	_s = minf(3.0, _path_length)
	_last_dot = -INF
	_last_wake = -INF
	_fox.position = _here(_s)
	_next_leg()


## On to the next spot where she waits (the goal itself in the end)
func _next_leg() -> void:
	_leg_start = _s
	_stop = minf(_s + (EAGER_HOP if _eager else hop), _path_length)
	_mode = Mode.GOING


func _go(dt: float, boat: Vector3, in_reflection: bool) -> void:
	var ahead := _here(_s + 1.6)
	if _mode == Mode.GHOST:  # an obstacle further on: she shows herself before it
		var far := _here(_s + 6.0)
		for b in barriers:
			if b.is_blocking() and b.blocks(far, 0.3):
				_mode = Mode.GOING
				_leg_start = _s
	if _mode == Mode.GOING:
		for b in barriers:  # an obstacle on this side right ahead: leap and dive
			if b.is_blocking() and b.blocks(ahead, 0.3):
				_mode = Mode.DIVING
				_dive_t = 0.0
				_splashed = false
				_waiting_side = in_reflection
				_alpha = maxf(_alpha, 0.6)
				_fox.jump_phase("", 0.0)
				_fox.jump_phase("air", DIVE_TIME * DIVE_ENTRY)  # her legs stretch out over the arc
				return
	var left := _stop - _s
	var speed := run_speed
	if _mode == Mode.GHOST:
		speed = GHOST_SPEED
		if left <= WALK_DISTANCE + 0.5:  # she appears again for her last steps
			_mode = Mode.GOING
	elif left <= WALK_DISTANCE:  # she slows down to a walk...
		speed = lerpf(WALK_SPEED, run_speed, clampf((left - 0.8) / WALK_DISTANCE, 0.0, 1.0))
	elif _s - _leg_start > VANISH_AFTER and left > WALK_DISTANCE + 6.0:  # long way: she fades away
		_mode = Mode.GHOST
	_s = minf(_s + speed * dt, _stop)
	var here := _here(_s)
	var dir := (ahead - here).normalized()
	var side := Vector3(-dir.z, 0, dir.x)
	_fox.position = here + side * WANDER * sin(_s * 0.55)  # a loose, living line
	_fox.set_pitch(0.0)
	_fox.turn_toward(ahead + side * WANDER * sin((_s + 1.6) * 0.55), dt)
	_fox.move_at(speed)
	if _s - _last_dot >= DOT_STEP:
		_last_dot = _s
		_drop_dot(here)
	if _mode == Mode.GOING and _s - _last_wake >= WAKE_STEP:
		_last_wake = _s
		ripple.emit(here.x, here.z, 0.5)
	if _s >= _stop:  # ...and stops, waiting for the boat
		_mode = Mode.SITTING
		_fox.rest(0.0)


func _here(s: float) -> Vector3:
	return _point_at(_path, s)


func _fade(dt: float, target: float) -> void:
	_alpha = move_toward(_alpha, target, dt * FADE_SPEED)
	_fox.opacity = _alpha


## One light of the path, on the water where she ran
func _drop_dot(p: Vector3) -> void:
	var d := _dots[_next_dot]
	d.position = Vector3(p.x, 0.06, p.z)
	d.visible = true
	_dot_age[_next_dot] = 0.0
	_dot_life[_next_dot] = EAGER_PATH_LIFE if _eager else path_life
	_next_dot = (_next_dot + 1) % DOTS


func _update_dots(dt: float) -> void:
	for i in DOTS:
		if not _dots[i].visible:
			continue
		_dot_age[i] += dt
		var k := _dot_age[i] / _dot_life[i]  # appears quickly, then slowly fades
		_dots[i].transparency = clampf(1.0 - minf(_dot_age[i] * 3.0, 1.0) * (1.0 - k), 0.0, 1.0)
		_dots[i].scale = Vector3.ONE * (0.8 + 0.1 * sin(_dot_age[i] * 2.0 + i))  # a soft pulse
		if k >= 1.0:
			_dots[i].visible = false


# --- polyline helpers (x/z only) ----------------------------------------------
func _length(pts: PackedVector3Array) -> float:
	var l := 0.0
	for i in pts.size() - 1:
		l += _flat(pts[i]).distance_to(_flat(pts[i + 1]))
	return l


## x: distance from `p` to the polyline, y: distance along the polyline to the closest point
func _closest_offset(pts: PackedVector3Array, p: Vector3) -> Vector2:
	var best := Vector2(INF, 0.0)
	var along := 0.0
	var q := _flat(p)
	for i in pts.size() - 1:
		var a := _flat(pts[i])
		var b := _flat(pts[i + 1])
		var c := Geometry2D.get_closest_point_to_segment(q, a, b)
		var d := c.distance_to(q)
		if d < best.x:
			best = Vector2(d, along + a.distance_to(c))
		along += a.distance_to(b)
	return best


func _point_at(pts: PackedVector3Array, s: float) -> Vector3:
	for i in pts.size() - 1:
		var seg := _flat(pts[i]).distance_to(_flat(pts[i + 1]))
		if s <= seg:
			var p := pts[i].lerp(pts[i + 1], s / maxf(seg, 0.001))
			return Vector3(p.x, 0, p.z)
		s -= seg
	var last := pts[pts.size() - 1]
	return Vector3(last.x, 0, last.z)


func _slice(pts: PackedVector3Array, from: float) -> PackedVector3Array:
	var out := PackedVector3Array([_point_at(pts, from)])
	var along := 0.0
	for i in pts.size() - 1:
		along += _flat(pts[i]).distance_to(_flat(pts[i + 1]))
		if along > from:
			out.append(pts[i + 1])
	return out


func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)
