class_name Fishing
extends Node3D
## The hidden fishing game, once the rod is found (RodPickup):
## - hold F: Hender draws the rod back, the float hanging from its tip; a ring on the water
##   shows where it will land, going out and back while F is held (the mouse turns the view:
##   the ring follows where the camera looks);
## - let go: the rod whips forward, the float flies in an arc and lands, the line unrolls;
## - the fish live on the other side of the reflection: a glow comes, circles the float...
##   and bites: the float is pulled under, the rod's tip dips, a bell;
## - Shift at that moment: the fish is pulled through the mirror, up the line, into the boat.
##   Too late, it swims away (another may come); a Shift too early brings the line back empty.
##   Some fish are wary (a nibble first), some only bite from the reflection, some only live
##   in one place: data/fish.json;
## - F again (or sailing away): the line is reeled in, the float skipping back on the water.
## main.gd creates it and calls press() / release() (F), on_shift_start() / on_shift_end().

signal caught(fish: Dictionary, first: bool, count: int, total: int)
signal ripple(x: float, z: float, amp: float)
signal landed  ## the float just landed on the water

const FISH_FILE := "res://data/fish.json"
const AIM_MIN := 3.0             # m from the boat: the shortest cast
const AIM_MAX := 11.0            # ...and the longest
const AIM_PERIOD := 1.8          # s for the ring to go out and come back while F is held
const CAST_TIME := 0.75          # s the float flies
const CAST_HEIGHT := 2.2         # m at the top of its arc
const REEL_TIME := 0.9           # s for the float to come back
const WAIT := Vector2(3.5, 7.0)  # s before a fish bites (random)
const APPROACH := 3.0            # s the glow circles closer before it bites
const BITE_WINDOW := 1.0         # s to Shift once it bites
const NIBBLE := 0.35             # s of the wary fish's false bite
const AFTER_NIBBLE := Vector2(1.2, 2.5)
const FLEE := 1.2                # s for a missed fish to swim away
const CATCH_LEAP := 1.1          # s for a caught fish to come up the line into the boat
const UNCAUGHT_BOOST := 2.0      # fish not caught yet come this much more often
const ROD_BASE := Vector3(0.22, 0.3, 0.85)   # boat space: where Hender holds the rod
const ROD_TIP := Vector3(0, 1.25, -1.3)      # rod space: its tip (the rod leans forward and up)
const POSE_REST := 0.0           # rod pitch (rad): held out over the water
const POSE_BACK := 1.0           # drawn back, ready to cast
const POSE_UP := 0.45            # lifted (reeling in, a catch)
const POSE_BITE := -0.32         # pulled down by a fish
const LINE_SEGMENTS := 16
const NO_REFLECTION_LAYER := 3
const COLOR := Color("#bff7ec")
const FLOAT_COLOR := Color("#ffe9c2")

enum State { IDLE, AIM, CAST, WAIT, NIBBLE, BITE, FLEE, REEL }

var has_rod := false
var state := State.IDLE
var species: Array = []
var caught_ids: Array[String] = []

var _main: Node
var _boat: Boat
var _timer := 0.0
var _t := 0.0
var _fish := {}                 # the one coming to the float
var _nibbled := false
var _hooked := {}               # caught at the Shift, lands when it is over
var _target := Vector3.ZERO     # where the float lands (or has landed)
var _target_ok := false
var _aim_t := 0.0
var _reel_from := Vector3.ZERO
var _glint_angle := 0.0
var _flee_to := Vector3.ZERO
var _pose := 0.0                # the rod's pitch, eased toward what the moment asks
var _pivot: Node3D              # the rod, on the boat
var _float: Node3D
var _float_glow: MeshInstance3D
var _marker: MeshInstance3D
var _marker_mat: StandardMaterial3D
var _glint: MeshInstance3D
var _line: MeshInstance3D
var _line_mesh: ImmediateMesh
var _line_to: Node3D            # what the line is tied to (the float, or a caught fish)
var _in_reflection := false
var _in_cave := false


func _ready() -> void:
	var f := FileAccess.open(FISH_FILE, FileAccess.READ)
	if f:
		species = (JSON.parse_string(f.get_as_text()) as Dictionary).get("species", [])


func setup(main: Node, boat: Boat) -> void:
	_main = main
	_boat = boat
	# the rod: a slim pole of pale wood, a reel near the hand
	var wood := MeshUtils.toon(Color("#d9c49a"))
	wood.emission_enabled = true
	wood.emission = COLOR
	wood.emission_energy_multiplier = 0.4
	_pivot = Node3D.new()
	_pivot.position = ROD_BASE
	_pivot.visible = false
	_boat.add_child(_pivot)
	var rod := MeshInstance3D.new()
	rod.mesh = MeshUtils.tube([Vector3(0, -0.15, 0.12), Vector3.ZERO, ROD_TIP * 0.5 + Vector3(0, 0.08, 0), ROD_TIP], 0.024, 6, 0.007)
	rod.material_override = wood
	_pivot.add_child(rod)
	var reel := MeshInstance3D.new()
	var rm := CylinderMesh.new()
	rm.top_radius = 0.06
	rm.bottom_radius = 0.06
	rm.height = 0.04
	reel.mesh = rm
	reel.material_override = wood
	reel.rotation.z = PI / 2.0
	reel.position = Vector3(0.05, -0.05, 0.05)
	_pivot.add_child(reel)
	# the float: a pale bead with a soft glow
	_float = Node3D.new()
	add_child(_float)
	var ball := MeshInstance3D.new()
	var bm := SphereMesh.new()
	bm.radius = 0.07
	bm.height = 0.14
	ball.mesh = bm
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.albedo_color = FLOAT_COLOR
	ball.material_override = fm
	_float.add_child(ball)
	_float_glow = MeshUtils.quad(_float, Vector2.ONE * 0.6, MeshUtils.glow_material(FLOAT_COLOR, 0.45))
	_float.visible = false
	# where the cast will land: a ring on the water
	var ring := TorusMesh.new()
	ring.inner_radius = 0.5
	ring.outer_radius = 0.75
	ring.rings = 32
	_marker_mat = StandardMaterial3D.new()
	_marker_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_marker_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_marker_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_marker = MeshInstance3D.new()
	_marker.mesh = ring
	_marker.material_override = _marker_mat
	_marker.scale = Vector3(1, 0.08, 1)
	var dot := MeshUtils.glow_material(COLOR, 0.5)  # and a soft light in its middle
	dot.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
	MeshUtils.quad(_marker, Vector2.ONE * 1.6, dot).rotation.x = -PI / 2.0
	_marker.layers = 1 << (NO_REFLECTION_LAYER - 1)
	_marker.visible = false
	add_child(_marker)
	# the fish's glow under the water, stretched along its way
	var gm := MeshUtils.glow_material(COLOR, 0.9)
	gm.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
	_glint = MeshUtils.quad(self, Vector2(0.5, 1.0), gm)
	_glint.layers = 1 << (NO_REFLECTION_LAYER - 1)
	_glint.visible = false
	# the line
	_line_mesh = ImmediateMesh.new()
	_line = MeshInstance3D.new()
	_line.mesh = _line_mesh
	var lm := StandardMaterial3D.new()
	lm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lm.albedo_color = Color(COLOR, 0.75)
	lm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_line.material_override = lm
	_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_line)
	_line_to = _float


## The rod is out (the boat waits)
func line_out() -> bool:
	return state != State.IDLE or not _hooked.is_empty()


# ---------------------------------------------------------------------------
# F, pressed and let go
# ---------------------------------------------------------------------------

func press(in_reflection: bool, in_cave: bool) -> void:
	if not has_rod:
		return
	match state:
		State.IDLE:  # draw the rod back, the ring shows where it will land
			_in_reflection = in_reflection
			_in_cave = in_cave
			state = State.AIM
			_aim_t = 0.0
			_pivot.visible = true
			_float.visible = true
			_marker.visible = true
			_line_to = _float
		State.WAIT, State.NIBBLE, State.BITE, State.FLEE:
			_start_reel()


func release() -> void:
	if state != State.AIM:
		return
	_marker.visible = false
	if not _target_ok:  # no water there: the rod comes down, nothing cast
		_hide_all()
		return
	state = State.CAST
	_timer = CAST_TIME
	_reel_from = _tip()


## The ring's distance while F is held: out and back, out and back (choose when to let go)
func _aim_distance() -> float:
	var k := fmod(_aim_t / AIM_PERIOD, 1.0)
	k = 1.0 - absf(1.0 - 2.0 * k)  # 0 → 1 → 0
	return lerpf(AIM_MIN, AIM_MAX, k * k * (3.0 - 2.0 * k))


func _aim_direction() -> Vector3:
	var cam := get_viewport().get_camera_3d()
	var d := -cam.global_basis.z if cam else Vector3(-sin(_boat.heading), 0, -cos(_boat.heading))
	d.y = 0.0
	return d.normalized()


func _on_water(p: Vector3) -> bool:
	for w in _boat.waterways:
		if w.is_visible_in_tree() and w.holds(p, 0.5):
			for o in _boat.obstacles:
				if o.blocks(p, 0.5):
					return false
			return true
	return false


# ---------------------------------------------------------------------------
# Who comes to the float
# ---------------------------------------------------------------------------

## Among the fish that can bite here, from this side (weights in fish.json)
func _next_fish() -> void:
	var pool: Array = []
	var total := 0.0
	for s: Dictionary in species:
		var from: String = s.get("cast_from", "")
		if from == "reflection" and not _in_reflection or from == "surface" and _in_reflection:
			continue
		var where: String = s.get("where", "")
		if where == "cave" and not _in_cave or where != "cave" and where != "" and _in_cave:
			continue
		if where != "" and where != "cave":
			var n := _main.get_node_or_null(where) as Node3D
			if n == null or Vector2(n.global_position.x - _target.x, n.global_position.z - _target.z).length() > float(s.get("near", 25.0)):
				continue
		var w := float(s.get("weight", 1.0)) * (UNCAUGHT_BOOST if not caught_ids.has(s.id) else 1.0)
		pool.append([s, w])
		total += w
	_fish = {}
	_nibbled = false
	state = State.WAIT
	if pool.is_empty():
		_timer = INF  # nothing bites here: the float just floats
		return
	var r := randf() * total
	for e in pool:
		r -= e[1]
		if r <= 0.0:
			_fish = e[0]
			break
	if _fish.is_empty():
		_fish = pool[-1][0]
	_timer = randf_range(WAIT.x, WAIT.y)
	_glint_angle = randf() * TAU


# ---------------------------------------------------------------------------
# The Shift
# ---------------------------------------------------------------------------

## A Shift begins: if a fish is biting, it is hooked and comes through with us
func on_shift_start() -> void:
	if state == State.BITE:
		_hooked = _fish
	_hide_all()


## The Shift is over: the hooked fish comes up the line, from where the float was, into the boat
func on_shift_end() -> void:
	if _hooked.is_empty():
		return
	var fish := _hooked
	var body := _fish_body()
	add_child(body)
	_pivot.visible = true
	_pose = POSE_UP  # the rod jerks up
	_line_to = body
	var from := _target
	ripple.emit(from.x, from.z, 1.2)
	_main.music.play_bell(79, -12.0)
	var tw := create_tween()
	tw.tween_method(func(u: float):
		var to := _boat.pos + Vector3(0, 0.45, 0)
		var e := u * u * (3.0 - 2.0 * u)
		var p := from.lerp(to, e) + Vector3(0, 4.0 * 1.8 * u * (1.0 - u), 0)
		var ahead := from.lerp(to, minf(e + 0.05, 1.0)) + Vector3(0, 4.0 * 1.8 * (u + 0.05) * (0.95 - u), 0)
		body.global_position = p
		var way := ahead - p
		if way.length() > 0.001 and absf(way.normalized().y) < 0.98:  # (straight up: keep the last heading)
			body.look_at(ahead, Vector3.UP)
		body.rotation.z = sin(u * 30.0) * 0.4, 0.0, 1.0, CATCH_LEAP)  # it wriggles
	tw.tween_callback(func():
		_main.music.play_bell(84, -12.0)
		ripple.emit(_boat.pos.x, _boat.pos.z, 0.5)
		body.queue_free()
		_hooked = {}
		_hide_all()
		var first := not caught_ids.has(fish.id)
		if first:
			caught_ids.append(fish.id)
		caught.emit(fish, first, caught_ids.size(), species.size()))


# ---------------------------------------------------------------------------
# Each frame
# ---------------------------------------------------------------------------

func _process(dt: float) -> void:
	if state == State.IDLE and _hooked.is_empty():
		return
	_t += dt
	if state in [State.AIM, State.WAIT, State.NIBBLE, State.BITE, State.FLEE] and _moving():
		if state == State.AIM:
			_marker.visible = false
			_hide_all()
		else:
			_start_reel()  # sailing away: the line comes back
		return
	_timer -= dt
	var want := POSE_REST + sin(_t * 1.3) * 0.03  # held out, swaying a little
	var sag := 0.35
	match state:
		State.AIM:
			_aim_t += dt
			want = POSE_BACK
			_target = _boat.pos + _aim_direction() * _aim_distance()
			_target.y = 0.0
			_target_ok = _on_water(_target)
			_marker.position = _target + Vector3(0, 0.05, 0)
			var pulse := 0.85 + 0.15 * sin(_t * 8.0)
			_marker_mat.albedo_color = Color(COLOR, 0.8 * pulse) if _target_ok else Color(1.0, 0.35, 0.3, 0.6 * pulse)
			_float.global_position = _tip() - Vector3(0, 0.45, 0)  # hanging from the tip
			_aim_rod(_target)
			sag = 0.0
		State.CAST:  # the rod whips forward, the float flies, the line unrolls
			want = POSE_REST
			var u := clampf(1.0 - _timer / CAST_TIME, 0.0, 1.0)
			_float.global_position = _reel_from.lerp(_target, u) + Vector3(0, CAST_HEIGHT * 4.0 * u * (1.0 - u), 0)
			sag = 0.0
			if _timer <= 0.0:
				ripple.emit(_target.x, _target.z, 0.7)
				_main.music.play_bell(72, -18.0)
				_next_fish()
				landed.emit()
		State.WAIT:
			if not _fish.is_empty() and _timer < APPROACH:  # a glow circles closer and closer
				var k := clampf(1.0 - _timer / APPROACH, 0.0, 1.0)
				_glint_angle += dt * (1.2 + 2.0 * k)
				_place_glint(_target + Vector3(cos(_glint_angle), 0, sin(_glint_angle)) * lerpf(2.6, 0.35, k), 1.0 - k * 0.85)
			if _timer <= 0.0:
				if _fish.get("wary", false) and not _nibbled:
					state = State.NIBBLE
					_timer = NIBBLE
					ripple.emit(_target.x, _target.z, 0.35)
				else:
					state = State.BITE
					_timer = BITE_WINDOW
					ripple.emit(_target.x, _target.z, 0.9)
					_main.music.play_bell(76, -11.0)
		State.NIBBLE:  # a false bite: a Shift now brings the line back empty
			want = POSE_BITE * 0.35
			sag = 0.15
			if _timer <= 0.0:
				_nibbled = true
				state = State.WAIT
				_timer = randf_range(AFTER_NIBBLE.x, AFTER_NIBBLE.y) + APPROACH * 0.5
		State.BITE:  # it pulls: the float goes under again and again, the rod bends
			want = POSE_BITE + sin(_t * 22.0) * 0.08
			sag = 0.0
			_place_glint(_target, 0.1)
			if _timer <= 0.0:  # too late: it lets go and swims away
				state = State.FLEE
				_timer = FLEE
				_flee_to = _target + (_target - _boat.pos).normalized().rotated(Vector3.UP, randf_range(-1.0, 1.0)) * 5.0
		State.FLEE:
			var k := 1.0 - _timer / FLEE
			_place_glint(_target.lerp(_flee_to, k), 0.2 + 0.8 * k)
			if _timer <= 0.0:
				_glint.visible = false
				_next_fish()  # another one may come
		State.REEL:  # the float skips back on the water, the rod lifted
			want = POSE_UP
			sag = 0.08
			var u := clampf(1.0 - _timer / REEL_TIME, 0.0, 1.0)
			var to := _boat.pos.lerp(_reel_from, 0.15)
			var hop := absf(sin(u * PI * 3.0)) * 0.18 * (1.0 - u)
			_float.global_position = _reel_from.lerp(to, u * u) + Vector3(0, 0.02 + hop, 0)
			if fmod(u * 3.0, 1.0) < 0.06 and u < 0.9:
				ripple.emit(_float.global_position.x, _float.global_position.z, 0.3)
			if _timer <= 0.0:
				_hide_all()
				return
	if state in [State.WAIT, State.NIBBLE, State.BITE, State.FLEE]:
		var dip := 0.0
		if state == State.NIBBLE:
			dip = 0.05 * sin((1.0 - _timer / NIBBLE) * PI)
		elif state == State.BITE:
			dip = 0.14 * (0.6 + 0.4 * sin(_t * 30.0))
		_float.global_position = _target + Vector3(0, 0.02 + sin(_t * 2.0) * 0.012 - dip, 0)
		_aim_rod(_target)
	var flare := 2.4 if state == State.BITE else (1.5 if state == State.NIBBLE else 1.0)  # it bites: the float flares up
	_float_glow.scale = _float_glow.scale.lerp(Vector3.ONE * flare, minf(1.0, dt * 10.0))
	var whip := 14.0 if state == State.CAST else 6.0  # the cast is a quick whip, the rest eases
	_pose = lerpf(_pose, want if _hooked.is_empty() else POSE_UP, minf(1.0, dt * whip))
	_pivot.rotation.x = _pose
	if _pivot.visible:
		_draw_line(sag)
	else:
		_line_mesh.clear_surfaces()


func _start_reel() -> void:
	state = State.REEL
	_timer = REEL_TIME
	_reel_from = _float.global_position
	_glint.visible = false


func _hide_all() -> void:
	state = State.IDLE
	_pivot.visible = false
	_float.visible = false
	_marker.visible = false
	_glint.visible = false
	_line_mesh.clear_surfaces()
	_line_to = _float


func _place_glint(p: Vector3, transparency: float) -> void:
	var prev := _glint.position
	_glint.visible = true
	_glint.position = Vector3(p.x, 0.03, p.z)
	var h := _glint.position - prev
	if h.length() > 0.001:  # stretched along its way
		_glint.basis = Basis(Vector3.UP, atan2(-h.x, -h.z)) * Basis(Vector3.RIGHT, -PI / 2.0)
	_glint.transparency = transparency


## The rod turns toward where the float is going (a little, the boat does not turn)
func _aim_rod(target: Vector3) -> void:
	var local := _boat.global_transform.affine_inverse() * target
	var yaw := clampf(atan2(-(local.x - ROD_BASE.x), -(local.z - ROD_BASE.z)), -1.1, 1.1)
	_pivot.rotation.y = lerp_angle(_pivot.rotation.y, yaw, 0.2)


func _tip() -> Vector3:
	return _pivot.global_transform * ROD_TIP


func _moving() -> bool:
	for k in [KEY_W, KEY_S, KEY_A, KEY_D, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]:
		if Input.is_physical_key_pressed(k):
			return true
	return false


## The line from the rod's tip to the float (or the fish), hanging by `sag` metres
func _draw_line(sag: float) -> void:
	var tip := _tip()
	var end := _line_to.global_position + (Vector3(0, 0.05, 0) if _line_to == _float else Vector3.ZERO)
	_line_mesh.clear_surfaces()
	_line_mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	for i in LINE_SEGMENTS + 1:
		var u := float(i) / LINE_SEGMENTS
		_line_mesh.surface_add_vertex(tip.lerp(end, u) - Vector3(0, 4.0 * sag * u * (1.0 - u), 0))
	_line_mesh.surface_end()


## A fish of light (the same look as the LightFish), nose toward -z
func _fish_body() -> Node3D:
	var f := Node3D.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(COLOR, 0.9)
	var body := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.1
	sm.height = 0.2
	body.mesh = sm
	body.material_override = mat
	body.scale = Vector3(1.1, 1.4, 3.2)
	f.add_child(body)
	var tail := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(0.34, 0.24, 0.04)
	tail.mesh = pm
	tail.material_override = mat
	tail.rotation = Vector3(PI / 2.0, 0, PI / 2.0)
	tail.position = Vector3(0, 0, 0.4)
	f.add_child(tail)
	MeshUtils.quad(f, Vector2.ONE * 1.1, MeshUtils.glow_material(COLOR, 0.5))
	return f
