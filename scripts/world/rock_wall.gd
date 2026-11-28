@tool
class_name RockWall
extends Node3D
## Lines the shore of a Waterway with rocks, so a cave reads as rock and not flat walls:
## a row at the water line, a bigger row above it, and a few rocks hanging from the ceiling.
## Set `waterway`, then tweak spacing, sizes and `shape_seed` (a new seed reshuffles the rocks).
## The rocks are rebuilt from these settings (they are not saved in the scene).

@export var waterway: CSGPolygon3D:
	set(v):
		waterway = v
		_queue_rebuild()
@export var rocks: Array[PackedScene] = []:  ## rock models picked at random
	set(v):
		rocks = v
		_queue_rebuild()
@export_range(1.0, 6.0, 0.1, "suffix:m") var spacing := 2.0:  ## between two rocks along the shore
	set(v):
		spacing = v
		_queue_rebuild()
@export_range(0.5, 3.0, 0.05) var low_scale := 1.2:  ## rocks at the water line
	set(v):
		low_scale = v
		_queue_rebuild()
@export_range(0.5, 3.0, 0.05) var high_scale := 1.7:  ## rocks above them
	set(v):
		high_scale = v
		_queue_rebuild()
@export_range(0.0, 1.0, 0.05) var sink := 0.85:  ## how far into the shore the rocks sit (1: fully behind it)
	set(v):
		sink = v
		_queue_rebuild()
@export_range(0.0, 12.0, 0.1, "suffix:m") var ceiling_height := 6.0:  ## 0: no hanging rocks
	set(v):
		ceiling_height = v
		_queue_rebuild()
@export_range(0, 12) var hang_every := 4:  ## one hanging rock every this many shore rocks (0: none)
	set(v):
		hang_every = v
		_queue_rebuild()
@export var shape_seed := 1:
	set(v):
		shape_seed = v
		_queue_rebuild()

const ROCK_RADIUS := 1.6  # m: half the width of the rock models at scale 1

var _pending := false


func _ready() -> void:
	_rebuild()


func _queue_rebuild() -> void:
	if not is_inside_tree() or _pending:
		return
	_pending = true
	_rebuild.call_deferred()


func _rebuild() -> void:
	_pending = false
	for c in get_children():
		c.queue_free()
	if not waterway or rocks.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = shape_seed
	var outline := _outline()
	var n := outline.size()
	var count := 0
	for i in n:
		var a := outline[i]
		var b := outline[(i + 1) % n]
		var edge := b - a
		var length := edge.length()
		if length < 0.01:
			continue
		var dir := edge / length
		var out := Vector2(-dir.y, dir.x)  # away from the water (checked below)
		var mid := (a + b) * 0.5
		if Geometry2D.is_point_in_polygon(mid + out * 0.3, outline):
			out = -out
		var d := rng.randf() * spacing * 0.5
		while d < length:
			var p := a + dir * d
			# the row at the water line
			var s := low_scale * rng.randf_range(0.75, 1.25)
			_rock(rng, p + out * ROCK_RADIUS * s * sink, rng.randf_range(-0.5, -0.2), s, 0.25)
			# the row above, a little further back
			var s2 := high_scale * rng.randf_range(0.75, 1.25)
			_rock(rng, p + out * ROCK_RADIUS * s2 * (sink + 0.15), rng.randf_range(1.3, 2.3), s2, 0.5)
			count += 1
			if ceiling_height > 0.0 and hang_every > 0 and count % hang_every == 0:
				_hanging(rng, p - out * rng.randf_range(1.0, 3.0))
			d += spacing * rng.randf_range(0.8, 1.2)


func _outline() -> PackedVector2Array:
	var out := PackedVector2Array()
	var to_local := global_transform.affine_inverse() * waterway.global_transform
	for p in waterway.polygon:
		var g := to_local * Vector3(p.x, p.y, 0.0)
		out.append(Vector2(g.x, g.z))
	return out


func _rock(rng: RandomNumberGenerator, p: Vector2, y: float, s: float, tilt: float) -> void:
	var r: Node3D = rocks[rng.randi() % rocks.size()].instantiate()
	add_child(r)  # not owned: rebuilt each time, never saved in the scene
	r.position = Vector3(p.x, y, p.y)
	r.rotation = Vector3(rng.randf_range(-tilt, tilt), rng.randf() * TAU, rng.randf_range(-tilt, tilt))
	r.scale = Vector3(s, s * rng.randf_range(0.8, 1.3), s)


## A long, thin rock pointing down from the ceiling
func _hanging(rng: RandomNumberGenerator, p: Vector2) -> void:
	var r: Node3D = rocks[rng.randi() % rocks.size()].instantiate()
	add_child(r)
	var w := rng.randf_range(0.35, 0.6)
	r.position = Vector3(p.x, ceiling_height + 0.3, p.y)
	r.rotation = Vector3(PI + rng.randf_range(-0.15, 0.15), rng.randf() * TAU, 0.0)
	r.scale = Vector3(w, rng.randf_range(0.9, 1.6), w)
