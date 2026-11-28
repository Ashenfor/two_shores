class_name Waterway
extends CSGPolygon3D
## A stretch of water (basin, channel, pond) carved into the Terrain.
## It is a CSGPolygon3D set to Subtraction under the Terrain's CSGCombiner3D:
## move its points in the editor to reshape the shore. The boat can only sail inside
## waterways (the union of all of them), so channels must overlap the basins they join.

@export var dark := false  ## a dark place (a cove): the screen darkens, Rynka guides more often

var _poly := PackedVector2Array()  # the outline seen from above, world x/z


func _ready() -> void:
	add_to_group("waterways")
	# the node lies flat (rotated -90 deg on X): its polygon's (x, y) is the world's (x, -z)
	for p in polygon:
		var g := global_transform * Vector3(p.x, p.y, 0.0)
		_poly.append(Vector2(g.x, g.z))


func contains(p: Vector3) -> bool:
	return Geometry2D.is_point_in_polygon(Vector2(p.x, p.z), _poly)


## True if a circle of `radius` around `p` is fully on this water
func holds(p: Vector3, radius: float) -> bool:
	var q := Vector2(p.x, p.z)
	if not Geometry2D.is_point_in_polygon(q, _poly):
		return false
	var n := _poly.size()
	for i in n:
		var c := Geometry2D.get_closest_point_to_segment(q, _poly[i], _poly[(i + 1) % n])
		if c.distance_squared_to(q) < radius * radius:
			return false
	return true
