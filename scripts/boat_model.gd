@tool
class_name BoatModel
extends Node3D
## Placeholder boat shape, built in code (also visible in the editor): a slender wooden skiff,
## pointed at both ends. A solid pale rail along the rim, a stem post at each end, thin ribs
## inside, floorboards, two benches resting on the hull, and a slim crook at the bow from
## which the lantern hangs. The bow points toward -z. The water is at y = 0.
## To use a real model instead: hide this node and put your model next to it in boat.tscn.
## All sizes are in metres.

const LENGTH := 3.5            # from bow tip to stern tip
const HALF_WIDTH := 0.55       # half the width at the middle
const DEPTH := 0.26            # how far the keel goes under the water at the middle
const RIM_HEIGHT := 0.33       # height of the rim above the water at the middle
const BOW_RISE := 0.38         # how much the rim sweeps up at the bow
const STERN_RISE := 0.14       # ... and at the stern (kept low: the camera looks over it)
const FLOOR_Y := 0.12          # height of the floorboards (above the aura's light on the water)
const SEGMENTS_ALONG := 48
const SEGMENTS_ACROSS := 18

const RAIL_WIDTH := 0.05       # the rail along the rim (a flat strip of pale wood)
const RAIL_HEIGHT := 0.03
const RIBS := [-0.72, -0.52, -0.12, 0.08, 0.62, 0.8]  # where the ribs are (s: -1 bow .. 1 stern)
const RIB_RADIUS := 0.012
const BOARDS := 3              # floorboards side by side
const BOARD_WIDTH := 0.13
const BOARD_GAP := 0.025

const OUTER_COLOR := Color("#2c2138")   # dark painted wood
const INNER_COLOR := Color("#5b4352")   # bare wood inside, warmer
const STRIPE_COLOR := Color("#94507d")  # painted band under the rim
const RAIL_COLOR := Color("#e6d2a8")    # pale wood: rail, stem posts, crook's cap
const WOOD_COLOR := Color("#6e5160")    # benches, ribs, floorboards
const POLE_COLOR := Color("#3a2c3a")

## Where the lantern hangs (under the tip of the crook)
const LANTERN_POS := Vector3(0, 1.3, -1.62)
## Top of the bench, where the player's flame sits
const SEAT_TOP := Vector3(0, 0.28, 0.45)
## Top of the front bench, where Rynka's flame sits
const FRONT_SEAT_TOP := Vector3(0, 0.25, -0.6)

@export var hull := true  ## off: only the crook holding the lantern (with a model boat)

var hull_mat: ShaderMaterial
var _cord: MeshInstance3D


func _ready() -> void:
	if hull:
		_build_hull()
		_build_rails()
		_build_stems()
		_build_ribs()
		_build_floor()
		_build_benches()
	_build_pole()


## The cord under the crook only shows once the lantern hangs from it (Boat.set_lantern)
func set_lantern(on: bool) -> void:
	if _cord:
		_cord.visible = on


# ---------------------------------------------------------------------------
# Shape of the hull
# ---------------------------------------------------------------------------

## s goes from -1 (bow) to 1 (stern)
func _half_width(s: float) -> float:
	return HALF_WIDTH * pow(maxf(0.0, 1.0 - s * s), 0.6)


func _keel(s: float) -> float:
	return -DEPTH * pow(maxf(0.0, 1.0 - s * s), 0.7)


func _rim(s: float) -> float:
	var rise := BOW_RISE if s < 0.0 else STERN_RISE
	return RIM_HEIGHT + rise * pow(absf(s), 3.0)


## How quickly the side falls from the rim to the keel (u across: 0 left rim, 0.5 keel)
func _fall(u: float) -> float:
	return pow(sin(u * PI), 1.25)


## A point on the hull: s along the boat, u across it (0 left rim, 0.5 keel, 1 right rim)
func _hull_point(s: float, u: float) -> Vector3:
	var x := -cos(u * PI) * _half_width(s)
	var y := lerpf(_rim(s), _keel(s), _fall(u))
	return Vector3(x, y, s * LENGTH / 2.0)


## Half the width of the hull at height y, at s (0 under the keel or over the rim)
func _width_at(s: float, y: float) -> float:
	var rim := _rim(s)
	var keel := _keel(s)
	if y <= keel or y >= rim:
		return 0.0 if y <= keel else _half_width(s)
	# find u (0..0.5) where the side is at height y: the fall goes from 0 to 1
	var k := clampf((rim - y) / (rim - keel), 0.0, 1.0)
	var u := asin(pow(k, 1.0 / 1.25)) / PI
	return cos(u * PI) * _half_width(s)


func _build_hull() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in SEGMENTS_ALONG:
		for j in SEGMENTS_ACROSS:
			var s0 := -1.0 + 2.0 * i / SEGMENTS_ALONG
			var s1 := -1.0 + 2.0 * (i + 1) / SEGMENTS_ALONG
			var u0 := float(j) / SEGMENTS_ACROSS
			var u1 := float(j + 1) / SEGMENTS_ACROSS
			var corners := [[s0, u0], [s1, u0], [s0, u1], [s1, u1]]
			for idx in [0, 2, 1, 1, 2, 3]:
				var c: Array = corners[idx]
				st.set_uv(Vector2((c[0] + 1.0) / 2.0, c[1]))
				st.add_vertex(_hull_point(c[0], c[1]))
	st.generate_normals()
	hull_mat = ShaderMaterial.new()
	hull_mat.shader = load("res://shaders/boat_hull.gdshader")
	hull_mat.set_shader_parameter("outer_color", OUTER_COLOR)
	hull_mat.set_shader_parameter("inner_color", INNER_COLOR)
	hull_mat.set_shader_parameter("stripe_color", STRIPE_COLOR)
	_add_mesh("Hull", st.commit(), hull_mat)


# ---------------------------------------------------------------------------
# Details
# ---------------------------------------------------------------------------

## A flat rail of pale wood capping each rim: it gives the thin hull a solid edge
func _build_rails() -> void:
	for side in [0.0, 1.0]:
		var pts: Array[Vector3] = []
		for i in SEGMENTS_ALONG + 1:
			var s := -0.99 + 1.98 * i / SEGMENTS_ALONG
			pts.append(_hull_point(s, side))
		_add_mesh("Rail", _strip(pts, RAIL_WIDTH / 2.0, RAIL_HEIGHT / 2.0), _wood(RAIL_COLOR, 0.06))


## The stem posts: where the two rails meet at each end, a short pale post rising a little
## above them and leaning outward, with a small rounded cap
func _build_stems() -> void:
	for cfg in [[-1.0, 0.16], [1.0, 0.07]]:
		var s: float = cfg[0] * 0.99  # where the rails end
		var above: float = cfg[1]  # how far the post rises over the rim
		var z := s * LENGTH / 2.0
		var pts: Array[Vector3] = []
		for k in 9:  # from just under the rails, up and slightly out in a soft curve
			var u := float(k) / 8.0
			var y := lerpf(_rim(s) - 0.05, _rim(s) + above, u)
			var lean := pow(u, 2.0) * above * 0.35 * signf(s)  # outward, more and more
			pts.append(Vector3(0, y, z + lean))
		_add_mesh("Stem", MeshUtils.tube(pts, 0.03, 8, 0.024), _wood(RAIL_COLOR, 0.06))
		var cap := SphereMesh.new()
		cap.radius = 0.034
		cap.height = 0.068
		_add_mesh("StemCap", cap, _wood(RAIL_COLOR, 0.06)).position = pts[-1]


## Thin ribs across the inside, from rail to rail
func _build_ribs() -> void:
	for s: float in RIBS:
		var pts: Array[Vector3] = []
		for j in 15:
			var u := 0.04 + 0.92 * j / 14.0
			var p := _hull_point(s, u)
			pts.append(Vector3(p.x * 0.97, p.y + 0.012, p.z))  # just inside the hull
		_add_mesh("Rib", MeshUtils.tube(pts, RIB_RADIUS, 6), _wood(INNER_COLOR.darkened(0.12)))  # close to the inside: a quiet detail


## Floorboards along the bottom, a little above the water, cut to the hull's shape
## (they also hide the aura's light on the water from inside the boat)
func _build_floor() -> void:
	var y := FLOOR_Y
	for b in BOARDS:
		var x := (b - (BOARDS - 1) / 2.0) * (BOARD_WIDTH + BOARD_GAP)
		var need := absf(x) + BOARD_WIDTH / 2.0  # the hull must be at least this wide there
		var s0 := 0.0
		var s1 := 0.0
		while s0 > -1.0 and _width_at(s0 - 0.01, y) > need:
			s0 -= 0.01
		while s1 < 1.0 and _width_at(s1 + 0.01, y) > need:
			s1 += 0.01
		if s1 - s0 < 0.1:
			continue
		var box := BoxMesh.new()
		box.size = Vector3(BOARD_WIDTH, 0.025, (s1 - s0) * LENGTH / 2.0)
		_add_mesh("Floorboard", box, _wood(WOOD_COLOR.darkened(0.12))).position = Vector3(x, y, (s0 + s1) / 2.0 * LENGTH / 2.0)


## Two benches resting on the hull's sides: the player's flame at the back, Rynka's at the front
func _build_benches() -> void:
	for seat in [SEAT_TOP, FRONT_SEAT_TOP]:
		var s: float = seat.z / (LENGTH / 2.0)
		var top: float = seat.y
		var half := _width_at(s, top - 0.03) - 0.005  # from one side of the hull to the other
		var box := BoxMesh.new()
		box.size = Vector3(half * 2.0, 0.045, 0.26)
		_add_mesh("Bench", box, _wood(WOOD_COLOR.lightened(0.08))).position = Vector3(0, top - 0.0225, seat.z)
		# a short post under its middle, down to the floorboards
		var post := CylinderMesh.new()
		post.top_radius = 0.025
		post.bottom_radius = 0.025
		post.height = top - 0.045 - FLOOR_Y
		_add_mesh("BenchPost", post, _wood(WOOD_COLOR)).position = Vector3(0, FLOOR_Y + post.height / 2.0, seat.z)


## A slim crook at the bow, holding the lantern: straight up, then a smooth hook forward
func _build_pole() -> void:
	var base := Vector3(0, FLOOR_Y, -1.2)
	var top := Vector3(0, LANTERN_POS.y + 0.22, -1.2)
	var pts: Array[Vector3] = []
	for k in 9:  # the straight part (several points, so the tube stays even)
		pts.append(base.lerp(top, float(k) / 8.0))
	var center := Vector3(0, top.y, (top.z + LANTERN_POS.z) / 2.0)
	var r := absf(top.z - LANTERN_POS.z) / 2.0
	for k in range(1, 21):  # the hook: a half circle forward and down
		var a := float(k) / 20.0 * PI
		pts.append(center + Vector3(0, sin(a) * r, cos(a) * r))
	_add_mesh("Pole", MeshUtils.tube(pts, 0.022, 8, 0.016), _wood(POLE_COLOR))
	var tip: Vector3 = pts[-1]
	var cap := SphereMesh.new()
	cap.radius = 0.024
	cap.height = 0.048
	_add_mesh("PoleCap", cap, _wood(RAIL_COLOR, 0.06)).position = tip
	_cord = _add_mesh("Cord", MeshUtils.tube([tip, LANTERN_POS + Vector3(0, 0.08, 0)], 0.005, 5), _wood(RAIL_COLOR))
	_cord.visible = false


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

## A flat strip (rectangular section) following a path: the rails
func _strip(pts: Array[Vector3], half_w: float, half_h: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)  # crisp edges
	var rings: Array = []
	for i in pts.size():
		var tangent := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var side := tangent.cross(Vector3.UP).normalized()
		var up := side.cross(tangent).normalized()
		var p := pts[i]
		rings.append([p - side * half_w - up * half_h, p + side * half_w - up * half_h,
				p + side * half_w + up * half_h, p - side * half_w + up * half_h])
	for i in pts.size() - 1:
		for k in 4:
			var k2 := (k + 1) % 4
			var quad := [rings[i][k], rings[i + 1][k], rings[i][k2], rings[i + 1][k2]]
			for idx in [0, 2, 1, 1, 2, 3]:
				st.add_vertex(quad[idx])
	st.generate_normals()
	return st.commit()


## Painted wood: flat colour, two-tone light; `glow` lets pale parts read at night
func _wood(col: Color, glow := 0.0) -> StandardMaterial3D:
	var m := MeshUtils.toon(col)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = glow
	return m


func _add_mesh(node_name: String, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	add_child(mi)
	return mi
