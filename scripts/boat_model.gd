@tool
class_name BoatModel
extends Node3D
## Placeholder boat shape, built in code (also visible in the editor): bow and stern sweep
## upward and end in small curls, a light trim along the rim, two benches, and a crooked pole
## at the bow from which the lantern hangs. The bow points toward -z. The water is at y = 0.
## To use a real model instead: hide this node and put your model next to it in boat.tscn.
## All sizes are in metres.

const LENGTH := 3.5            # from bow tip to stern tip
const HALF_WIDTH := 0.55       # half the width at the middle
const DEPTH := 0.28            # how far the keel goes under the water at the middle
const RIM_HEIGHT := 0.32       # height of the rim above the water at the middle
const BOW_RISE := 0.6          # how much the rim sweeps up at the bow
const STERN_RISE := 0.16       # ... and at the stern (kept low: the camera looks over it)
const FLOOR_Y := 0.14          # height of the floorboards (above the aura's light on the water)
const SEGMENTS_ALONG := 40
const SEGMENTS_ACROSS := 16

const OUTER_COLOR := Color("#2a1f33")   # dark painted wood
const INNER_COLOR := Color("#523a4b")
const STRIPE_COLOR := Color("#8a4a72")  # painted band under the rim
const TRIM_COLOR := Color("#ecd8ae")    # pale gold trim, curls and pole details
const POLE_COLOR := Color("#3a2c3a")

## Where the lantern hangs (under the tip of the crooked pole)
const LANTERN_POS := Vector3(0, 1.3, -1.62)
## Top of the bench, where the player's flame sits
const SEAT_TOP := Vector3(0, 0.28, 0.45)
## Top of the front bench, where Rynka's flame sits
const FRONT_SEAT_TOP := Vector3(0, 0.25, -0.6)

var hull_mat: ShaderMaterial


func _ready() -> void:
	_build_hull()
	_build_trim()
	_build_curls()
	_build_floor()
	_build_bench()
	_build_pole()


# ---------------------------------------------------------------------------
# Shape of the hull
# ---------------------------------------------------------------------------

## s goes from -1 (bow) to 1 (stern)
func _half_width(s: float) -> float:
	return HALF_WIDTH * pow(maxf(0.0, 1.0 - s * s), 0.55)


func _keel(s: float) -> float:
	return -DEPTH * pow(maxf(0.0, 1.0 - s * s), 0.7)


func _rim(s: float) -> float:
	var rise := BOW_RISE if s < 0.0 else STERN_RISE
	return RIM_HEIGHT + rise * pow(absf(s), 4.0)


## A point on the hull: s along the boat, u across it (0 left rim, 0.5 keel, 1 right rim)
func _hull_point(s: float, u: float) -> Vector3:
	var phi := u * PI
	var x := -cos(phi) * _half_width(s)
	var y := lerpf(_rim(s), _keel(s), pow(sin(phi), 1.4))
	return Vector3(x, y, s * LENGTH / 2.0)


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

## Pale gold trim running along both rims
func _build_trim() -> void:
	for side in [0.0, 1.0]:
		var pts: Array[Vector3] = []
		for i in SEGMENTS_ALONG + 1:
			var s := -0.985 + 1.97 * i / SEGMENTS_ALONG
			pts.append(_hull_point(s, side) + Vector3(0, 0.012, 0))
		_add_mesh("Trim", MeshUtils.tube(pts, 0.022), _trim_material())


## Small curls at the tips of the bow and the stern
func _build_curls() -> void:
	for cfg in [[-1.0, 0.13, 1.0], [1.0, 0.09, -1.0]]:
		var s: float = cfg[0]
		var radius: float = cfg[1]
		var dir: float = cfg[2]  # +1 at the bow, -1 at the stern: the curl leans outward
		var tip := Vector3(0, _rim(s * 0.985), s * LENGTH / 2.0 * 0.985)
		var pts: Array[Vector3] = []
		for k in 28:
			var a := float(k) / 27.0 * 1.6 * TAU - PI / 2.0  # a bit more than one and a half turns
			var r := radius * (1.0 - float(k) / 27.0 * 0.75)  # spiral inward
			# starts at the tip, rises toward the middle of the boat, then rolls over outward
			pts.append(tip + Vector3(0, radius + sin(a) * r, cos(a) * r * dir))
		_add_mesh("Curl", MeshUtils.tube(pts, 0.02), _trim_material())


## Flat floorboards inside the hull, a little above the water
## (they also hide the aura's light on the water from inside the boat)
func _build_floor() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var edge := func(s: float) -> float:
		# half-width of the hull at the floor's height
		var rim := _rim(s)
		var keel := _keel(s)
		if keel >= FLOOR_Y:
			return 0.0
		var k := pow(clampf((rim - FLOOR_Y) / (rim - keel), 0.0, 1.0), 1.0 / 1.4)
		return sqrt(1.0 - k * k) * _half_width(s) - 0.01
	for i in SEGMENTS_ALONG:
		var s0 := -1.0 + 2.0 * i / SEGMENTS_ALONG
		var s1 := -1.0 + 2.0 * (i + 1) / SEGMENTS_ALONG
		var w0: float = edge.call(s0)
		var w1: float = edge.call(s1)
		var z0 := s0 * LENGTH / 2.0
		var z1 := s1 * LENGTH / 2.0
		var quad := [Vector3(-w0, FLOOR_Y, z0), Vector3(w0, FLOOR_Y, z0), Vector3(-w1, FLOOR_Y, z1), Vector3(w1, FLOOR_Y, z1)]
		for idx in [0, 2, 1, 1, 2, 3]:
			st.set_normal(Vector3.UP)
			st.add_vertex(quad[idx])
	var mat := StandardMaterial3D.new()
	mat.albedo_color = INNER_COLOR.darkened(0.15)
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_add_mesh("Floor", st.commit(), mat)


## Two benches: the player's flame at the back, Rynka's at the front
func _build_bench() -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = INNER_COLOR.lightened(0.1)
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	for seat in [SEAT_TOP, FRONT_SEAT_TOP]:
		var box := BoxMesh.new()
		box.size = Vector3(HALF_WIDTH * 1.7, 0.05, 0.3)
		var bench := _add_mesh("Bench", box, mat)
		bench.position = seat - Vector3(0, 0.025, 0)


## A crooked pole at the bow, like a shepherd's crook, holding the lantern
func _build_pole() -> void:
	var base := Vector3(0, 0.05, -1.2)
	var top := Vector3(0, LANTERN_POS.y + 0.25, -1.2)
	var pts: Array[Vector3] = [base, top]
	# hook: a half circle forward and down
	var center := Vector3(0, top.y, (top.z + LANTERN_POS.z) / 2.0)
	var r := absf(top.z - LANTERN_POS.z) / 2.0
	for k in range(1, 13):
		var a := float(k) / 12.0 * PI
		pts.append(center + Vector3(0, sin(a) * r, cos(a) * r))
	var mat := StandardMaterial3D.new()
	mat.albedo_color = POLE_COLOR
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	_add_mesh("Pole", MeshUtils.tube(pts, 0.025), mat)
	# gold ring where the hook starts, and a short cord down to the lantern
	var ring := TorusMesh.new()
	ring.inner_radius = 0.022
	ring.outer_radius = 0.04
	_add_mesh("PoleRing", ring, _trim_material()).position = top
	var cord_top := center + Vector3(0, 0, -r)
	_add_mesh("Cord", MeshUtils.tube([cord_top, LANTERN_POS + Vector3(0, 0.08, 0)], 0.006), _trim_material())


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

func _trim_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = TRIM_COLOR
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	m.emission_enabled = true  # a faint glow so the trim reads at night
	m.emission = TRIM_COLOR
	m.emission_energy_multiplier = 0.12
	return m


func _add_mesh(node_name: String, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	add_child(mi)
	return mi

