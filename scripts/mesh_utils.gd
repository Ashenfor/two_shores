@tool
class_name MeshUtils
## Small helpers to build meshes and materials in code (shared by the boat and the lake objects).

static var _glow_tex: GradientTexture2D


## A soft round light texture (white in the middle, transparent at the edge)
static func glow_texture() -> GradientTexture2D:
	if _glow_tex == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.25, Color(1, 1, 1, 0.45))
		_glow_tex = GradientTexture2D.new()
		_glow_tex.gradient = g
		_glow_tex.fill = GradientTexture2D.FILL_RADIAL
		_glow_tex.fill_from = Vector2(0.5, 0.5)
		_glow_tex.fill_to = Vector2(1.0, 0.5)
		_glow_tex.width = 128
		_glow_tex.height = 128
	return _glow_tex


## A soft glow that always faces the camera (for halos around lights)
static func glow_material(col: Color, alpha: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.disable_fog = true
	m.albedo_texture = glow_texture()
	m.albedo_color = Color(col.r, col.g, col.b, alpha)
	return m


## Painted look: flat colour, two-tone light
static func toon(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	m.roughness = 1.0
	return m


## A quad, optionally lying flat on the water
static func quad(parent: Node, size: Vector2, mat: Material, pos := Vector3.ZERO) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	parent.add_child(mi)
	return mi


## A faceted rock shape (20 faces)
static func icosahedron(radius: float) -> ArrayMesh:
	var ph := (1.0 + sqrt(5.0)) / 2.0
	var v := [Vector3(-1, ph, 0), Vector3(1, ph, 0), Vector3(-1, -ph, 0), Vector3(1, -ph, 0),
		Vector3(0, -1, ph), Vector3(0, 1, ph), Vector3(0, -1, -ph), Vector3(0, 1, -ph),
		Vector3(ph, 0, -1), Vector3(ph, 0, 1), Vector3(-ph, 0, -1), Vector3(-ph, 0, 1)]
	var f := [[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8],
		[3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)  # sharp facets
	for tri: Array in f:
		for k: int in [0, 2, 1]:
			var vv: Vector3 = v[tri[k]]
			st.add_vertex(vv.normalized() * radius * (0.85 + 0.3 * fmod(absf(vv.x * 3.1 + vv.y * 1.7), 1.0)))
	st.generate_normals()
	return st.commit()


## A round tube following a path of points. The radius can taper toward the end.
static func tube(pts: Array, radius: float, sides := 8, end_radius := -1.0) -> ArrayMesh:
	if end_radius < 0.0:
		end_radius = radius
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array = []
	for i in pts.size():
		var p: Vector3 = pts[i]
		var prev: Vector3 = pts[maxi(i - 1, 0)]
		var next: Vector3 = pts[mini(i + 1, pts.size() - 1)]
		var tangent := (next - prev).normalized()
		var side := tangent.cross(Vector3.RIGHT)
		if side.length() < 0.01:
			side = tangent.cross(Vector3.UP)
		side = side.normalized()
		var up := side.cross(tangent).normalized()
		var r := lerpf(radius, end_radius, float(i) / maxf(pts.size() - 1, 1))
		var ring: Array[Vector3] = []
		for k in sides:
			var a := float(k) / sides * TAU
			ring.append(p + (side * cos(a) + up * sin(a)) * r)
		rings.append(ring)
	for i in pts.size() - 1:
		for k in sides:
			var k2 := (k + 1) % sides
			var quad := [rings[i][k], rings[i + 1][k], rings[i][k2], rings[i + 1][k2]]
			for idx in [0, 1, 2, 1, 3, 2]:
				st.add_vertex(quad[idx])
	st.generate_normals()
	return st.commit()


## A lumpy, faceted ball (rocks, islets, tree foliage). `squash` flattens it vertically.
## Faceted on purpose: flat faces catch the light like a painted low-poly shape.
static func blob(radius: float, squash: float, lumpiness: float, shape_seed: int, detail := 2) -> ArrayMesh:
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 6 + detail * 4
	sphere.rings = 3 + detail * 2
	var arrays := sphere.get_mesh_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var noise := FastNoiseLite.new()
	noise.seed = shape_seed
	noise.frequency = 1.4
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)  # sharp facets
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for i in idx:
		var v: Vector3 = verts[i]
		var bump := 1.0 + noise.get_noise_3dv(v) * lumpiness
		st.add_vertex(Vector3(v.x, v.y * squash, v.z) * radius * bump)
	st.generate_normals()
	return st.commit()
