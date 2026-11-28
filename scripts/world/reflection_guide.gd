class_name ReflectionGuide
extends Node3D
## In the fog (memory 4), Rynka shows the way in her own way: only her reflection, in the water,
## a little ahead of the boat. Her flame itself is drawn for the mirror camera only, so on
## screen there is just her glow on the water to follow. When the boat lags behind she waits;
## now and then her tail moves, as if she were laughing.
## main.gd calls update() every frame with the way to follow (empty: she fades away).

@export var color := Color("#ff70c8")
@export_range(2.0, 20.0, 0.5, "suffix:m") var lead := 11.0## how far ahead of the boat she stays
@export_range(0.5, 6.0, 0.1, "suffix:m/s") var speed := 2.6

const HEIGHT := 0.7         # m above the water (her reflection shows as deep below it)
const WAIT_DISTANCE := 16.0 # m: the boat is further than this, she waits
const FADE_SPEED := 0.8     # per second
const WAG_EVERY := Vector2(5.0, 11.0)  # s between two wags (random in this range)
const GLOW_ALPHA := 1.0
const NO_REFLECTION_LAYER := 3  # her glow lies on the water: the mirror camera must not see it

var _flame: SpiritFlame
var _glow: MeshInstance3D
var _glow_mat: StandardMaterial3D
var _s := -1.0    # where she is along the way (-1: not placed yet)
var _shown := 0.0
var _next_wag := 3.0


func _ready() -> void:
	_flame = SpiritFlame.new()
	_flame.fox = true
	_flame.color = color
	_flame.size = Vector2(0.9, 1.35)  # a little bigger than on the boat: seen from further
	_flame.energy = 0.0  # no light of her own on the scene: only her reflection
	_flame.light_enabled = false
	_flame.render_layer = Boat.RYNKA_REFLECTION_LAYER
	add_child(_flame)
	_flame.scale = Vector3.ONE * 0.01
	_flame.visible = false
	# her glow on the water, so the reflection reads even through thick fog
	_glow_mat = MeshUtils.glow_material(color, 0.0)
	_glow_mat.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
	_glow = MeshUtils.quad(self, Vector2(3.6, 5.6), _glow_mat)
	_glow.rotation.x = -PI / 2.0
	_glow.layers = 1 << (NO_REFLECTION_LAYER - 1)


func update(dt: float, boat: Vector3, way: PackedVector3Array) -> void:
	var on := way.size() >= 2
	_shown = move_toward(_shown, 1.0 if on else 0.0, dt * FADE_SPEED)
	_flame.visible = _shown > 0.01
	_flame.scale = Vector3.ONE * maxf(_shown, 0.01)
	_glow.visible = _flame.visible
	_glow_mat.albedo_color.a = GLOW_ALPHA * _shown * (0.8 + 0.2 * sin(Time.get_ticks_msec() * 0.003))
	_glow.global_position = Vector3(global_position.x, 0.07, global_position.z)
	if not on:
		_s = -1.0
		return
	var at := _closest_along(way, boat)
	var want := at + lead
	if _s < 0.0:
		_s = want
	var p := _point_at(way, _s)
	var far := Vector2(p.x - boat.x, p.z - boat.z).length() > WAIT_DISTANCE
	var moving := not far and _s < want
	if moving:
		_s = minf(_s + speed * dt, want)
	_flame.motion = 1.0 if moving else 0.2
	p = _point_at(way, _s)
	position = Vector3(p.x, HEIGHT + 0.08 * sin(Time.get_ticks_msec() * 0.002), p.z)
	_next_wag -= dt
	if _next_wag <= 0.0:
		_next_wag = randf_range(WAG_EVERY.x, WAG_EVERY.y)
		_flame.wag()


func _closest_along(pts: PackedVector3Array, p: Vector3) -> float:
	var best := INF
	var best_along := 0.0
	var along := 0.0
	var q := Vector2(p.x, p.z)
	for i in pts.size() - 1:
		var a := Vector2(pts[i].x, pts[i].z)
		var b := Vector2(pts[i + 1].x, pts[i + 1].z)
		var c := Geometry2D.get_closest_point_to_segment(q, a, b)
		if c.distance_to(q) < best:
			best = c.distance_to(q)
			best_along = along + a.distance_to(c)
		along += a.distance_to(b)
	return best_along


func _point_at(pts: PackedVector3Array, s: float) -> Vector3:
	for i in pts.size() - 1:
		var seg := Vector2(pts[i].x - pts[i + 1].x, pts[i].z - pts[i + 1].z).length()
		if s <= seg:
			return pts[i].lerp(pts[i + 1], s / maxf(seg, 0.001))
		s -= seg
	return pts[pts.size() - 1]
