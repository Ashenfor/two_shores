@tool
class_name Plants
## Shared meshes and materials for the lake plants (ReedClump, LilyPatch).
## All plants use plant.gdshader: painted look, sway, bending away from the boat.
## main.gd calls set_boat_pos() every frame and apply_palette() when the world changes.

const PAD_COLOR := Color("#1d4434")
const PAD_TIP := Color("#5f9a78")       # the raised rim, lighter
const PAD_GLOW := Color("#0f2a1f")      # faint, so pads read at night
const PAD_RIM_HEIGHT := 0.035           # m: how much the rim curls up
const BUD_COLOR := Color("#5a4a5e")     # surface: closed, faded
const BUD_TIP := Color("#8a7a8e")
const FLOWER_COLOR := Color("#ffc6ea")  # reflection: open, glowing
const FLOWER_TIP := Color("#ffffff")
const FLOWER_GLOW := Color("#ff70c8")
const HEAD_GLOW_MIRROR := Color("#7ff6ff")  # cattail heads glow in the reflection
const REED_BASE := Color("#020309")     # surface palette, until main.gd sets the real one
const REED_TIP := Color("#0f0c1e")

static var _meshes := {}
static var _mats := {}


static func mesh(id: String) -> Mesh:
	if not _meshes.has(id):
		match id:
			"stem": _meshes[id] = _stem_mesh(false)
			"cattail": _meshes[id] = _stem_mesh(true)
			"leaf": _meshes[id] = _leaf_mesh()
			"pad": _meshes[id] = _pad_mesh()
			"bud": _meshes[id] = _flower_mesh(false)
			"flower": _meshes[id] = _flower_mesh(true)
	return _meshes[id]


static func material(id: String) -> ShaderMaterial:
	if not _mats.has(id):
		match id:
			"reed": _mats[id] = _make(REED_BASE, REED_TIP, 1.0)
			"head": _mats[id] = _make(Color("#1a1210"), Color("#2a1c18"), 1.0)
			"pad":
				var m := _make(PAD_COLOR, PAD_TIP, 0.0)
				m.set_shader_parameter("push_amount", 0.4)  # they drift aside a little
				m.set_shader_parameter("height_scale", 1.0 / PAD_RIM_HEIGHT)  # rim = "top" colour
				m.set_shader_parameter("glow_color", PAD_GLOW)
				_mats[id] = m
			"bud":
				var m := _make(BUD_COLOR, BUD_TIP, 0.0)
				m.set_shader_parameter("push_amount", 0.4)
				_mats[id] = m
			"flower":
				var m := _make(FLOWER_COLOR, FLOWER_TIP, 0.0)
				m.set_shader_parameter("push_amount", 0.4)
				m.set_shader_parameter("glow_color", FLOWER_GLOW * 1.4)
				_mats[id] = m
	return _mats[id]


static func set_boat_pos(p: Vector3) -> void:
	for id in ["reed", "head", "pad", "bud", "flower"]:
		material(id).set_shader_parameter("boat_pos", p)


static func apply_palette(silhouette: Color, far: Color, mirror_amount: float) -> void:
	material("reed").set_shader_parameter("base_color", silhouette)
	material("reed").set_shader_parameter("tip_color", silhouette.lerp(far, 0.55))
	material("head").set_shader_parameter("glow_color", HEAD_GLOW_MIRROR * 0.6 * mirror_amount)


## Adds a MultiMesh of `mesh_id` copies to `parent`
static func add_copies(parent: Node3D, mesh_id: String, transforms: Array, mat_id: String) -> void:
	if transforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh(mesh_id)
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if mesh_id == "cattail":  # two surfaces: the stem, and the head with its own (glowing) material
		var am := mm.mesh as ArrayMesh
		am.surface_set_material(0, material("reed"))
		am.surface_set_material(1, material("head"))
	else:
		mmi.material_override = material(mat_id)
	parent.add_child(mmi)


# ---------------------------------------------------------------------------
# Meshes (all one unit tall: each copy is scaled to its own size)
# ---------------------------------------------------------------------------

static func _make(base: Color, tip: Color, flexible: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/plant.gdshader")
	m.set_shader_parameter("base_color", base)
	m.set_shader_parameter("tip_color", tip)
	m.set_shader_parameter("flexible", flexible)
	return m


## A thin, slightly curved, tapered stem; with a cattail head near the top if asked
static func _stem_mesh(cattail: bool) -> ArrayMesh:
	var curve := func(h: float) -> Vector3: return Vector3(0.05 * h * h, h, 0)
	var radius := func(h: float) -> float: return lerpf(0.03, 0.005, h)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_tube_along(st, curve, radius, 0.0, 1.0, 8)
	var m := st.commit()
	if cattail:
		var st2 := SurfaceTool.new()
		st2.begin(Mesh.PRIMITIVE_TRIANGLES)
		var head := func(h: float) -> float:
			var k := (h - 0.66) / 0.2  # 0..1 along the head
			return 0.045 * sqrt(clampf(k * (1.0 - k) * 4.0, 0.0, 1.0)) + 0.006
		_tube_along(st2, curve, head, 0.66, 0.86, 6)
		st2.commit(m)  # second surface: the head, with its own material
	return m


## A long flat leaf, curving outward
static func _leaf_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const STEPS := 8
	for i in STEPS:
		var pts: Array[Vector3] = []
		for h: float in [float(i) / STEPS, float(i + 1) / STEPS]:
			var w := 0.045 * (1.0 - h)
			var x := 0.28 * pow(h, 1.6)  # bows outward
			pts.append(Vector3(x, h * 0.85, -w))
			pts.append(Vector3(x, h * 0.85, w))
		for idx: int in [0, 2, 1, 1, 2, 3]:
			st.add_vertex(pts[idx])
	st.generate_normals()
	return st.commit()


## A lily pad with the classic notch and a slightly raised rim that catches the light
static func _pad_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SEGS := 20
	const NOTCH := 0.5  # radians cut out
	var ring := func(a: float, r: float, y: float) -> Vector3: return Vector3(cos(a) * r, y, sin(a) * r)
	for i in SEGS:
		var a0 := NOTCH / 2.0 + (TAU - NOTCH) * i / SEGS
		var a1 := NOTCH / 2.0 + (TAU - NOTCH) * (i + 1) / SEGS
		var inner0: Vector3 = ring.call(a0, 0.82, PAD_RIM_HEIGHT * 0.1)
		var inner1: Vector3 = ring.call(a1, 0.82, PAD_RIM_HEIGHT * 0.1)
		var outer0: Vector3 = ring.call(a0, 1.0, PAD_RIM_HEIGHT)
		var outer1: Vector3 = ring.call(a1, 1.0, PAD_RIM_HEIGHT)
		for v: Vector3 in [Vector3.ZERO, inner1, inner0, inner0, inner1, outer0, outer0, inner1, outer1]:
			st.set_normal(Vector3.UP)  # almost flat: light it as a flat leaf
			st.add_vertex(v)
	return st.commit()


## A water-lily flower: 8 pointed petals. Open: spread out. Closed: a tight bud.
static func _flower_mesh(open: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const PETALS := 8
	var tilt := 0.55 if open else 1.35  # angle of the petals from flat (radians)
	var length := 1.0 if open else 0.7
	for row in 2:  # two rows of petals, the inner one more upright
		for i in PETALS:
			var a := TAU * (i + row * 0.5) / PETALS
			var dir := Vector3(cos(a), 0, sin(a))
			var side := Vector3(-sin(a), 0, cos(a)) * 0.22
			var t := tilt + row * 0.35
			var tip := (dir * cos(t) + Vector3.UP * sin(t)) * length * (1.0 - row * 0.25)
			var mid := tip * 0.45
			for v: Vector3 in [Vector3.ZERO, mid + side, tip, Vector3.ZERO, tip, mid - side]:
				st.add_vertex(v)
	st.generate_normals()
	return st.commit()


static func _tube_along(st: SurfaceTool, curve: Callable, radius: Callable, h0: float, h1: float, steps: int) -> void:
	const SIDES := 5
	for i in steps:
		var ha := lerpf(h0, h1, float(i) / steps)
		var hb := lerpf(h0, h1, float(i + 1) / steps)
		var pa: Vector3 = curve.call(ha)
		var pb: Vector3 = curve.call(hb)
		var ra: float = radius.call(ha)
		var rb: float = radius.call(hb)
		for k in SIDES:
			var a0 := TAU * k / SIDES
			var a1 := TAU * (k + 1) / SIDES
			var quad := [pa + Vector3(cos(a0), 0, sin(a0)) * ra, pb + Vector3(cos(a0), 0, sin(a0)) * rb,
				pa + Vector3(cos(a1), 0, sin(a1)) * ra, pb + Vector3(cos(a1), 0, sin(a1)) * rb]
			for idx: int in [0, 1, 2, 1, 3, 2]:
				st.add_vertex(quad[idx])
	st.generate_normals()
