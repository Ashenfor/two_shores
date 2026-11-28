@tool
class_name FogBank
extends Node3D
## A bank of thick fog on the lake (memory 4). Inside it the Shift does not work, and Rynka's
## fox does not run ahead: only her reflection in the water shows the way (ReflectionGuide).
## Its fog lifts once the memory `lifts_after` is complete.

@export_range(4.0, 60.0, 0.5, "suffix:m") var radius := 16.0:
	set(v):
		radius = v
		_rebuild()
@export_range(0.0, 1.0, 0.005) var density := 0.035:  ## how thick the fog is
	set(v):
		density = v
		_rebuild()
@export var color := Color("#c9c4e6"):
	set(v):
		color = v
		_rebuild()
@export var lifts_after := "fog"  ## memory_id: once complete, the fog lifts

const HEIGHT := 9.0     # m: height of the fog
const EDGE := 0.35      # how soft the edge is (0: a hard wall of fog)
const LIFT_TIME := 6.0  # s for the fog to lift
const PUFFS := 30       # soft banks of mist around and inside it
const PUFF_ALPHA := 0.22
const GLOW := 0.06   # how much the fog glows by itself

var lifted := false
var _volume: FogVolume
var _mat: FogMaterial
var _puff_mat: StandardMaterial3D
var _puffs: Array[MeshInstance3D] = []


func _ready() -> void:
	if not Engine.is_editor_hint():
		add_to_group("fog_banks")
	_rebuild()


func _rebuild() -> void:
	if not is_inside_tree():
		return
	if not _volume:
		_volume = FogVolume.new()
		_mat = FogMaterial.new()
		_volume.material = _mat
		add_child(_volume)  # not owned: rebuilt each time, never saved in the scene
	_volume.shape = RenderingServer.FOG_VOLUME_SHAPE_ELLIPSOID
	_volume.size = Vector3(radius * 2.0, HEIGHT, radius * 2.0)
	_volume.position = Vector3(0, HEIGHT * 0.2, 0)
	_mat.density = 0.0 if lifted else density
	_mat.albedo = color
	_mat.emission = color * GLOW  # at night nothing lights it: it glows faintly by itself
	_mat.edge_fade = EDGE
	# soft banks of mist standing on the water, so the fog reads from far away too
	if not _puff_mat:
		_puff_mat = MeshUtils.glow_material(color, PUFF_ALPHA)
		_puff_mat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
		_puff_mat.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	for p in _puffs:
		p.queue_free()
	_puffs.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for i in PUFFS:
		var a := TAU * i / PUFFS + rng.randf() * 0.3
		var r := radius * (0.95 if i % 3 != 0 else rng.randf_range(0.2, 0.8))  # a wall around, a few inside
		var size := Vector2(rng.randf_range(10.0, 16.0), rng.randf_range(4.0, 7.0))
		var q := MeshUtils.quad(self, size, _puff_mat, Vector3(cos(a) * r, size.y * 0.35, sin(a) * r))
		_puffs.append(q)


## How deep in the fog `p` is: 0 outside, 1 well inside (main.gd thickens the whole view with it)
func depth_at(p: Vector3) -> float:
	if not is_visible_in_tree():
		return 0.0
	var d := Vector2(p.x - global_position.x, p.z - global_position.z).length()
	return (1.0 - smoothstep(radius * 0.6, radius * 1.05, d)) * (_mat.density / maxf(density, 0.001) if _mat else 0.0)


## True if the boat is in the fog (and the fog has not lifted)
func holds(p: Vector3) -> bool:
	if lifted or not is_visible_in_tree():
		return false
	return Vector2(p.x - global_position.x, p.z - global_position.z).length() < radius * 0.9


func lift() -> void:
	if lifted:
		return
	lifted = true
	create_tween().tween_property(_mat, "density", 0.0, LIFT_TIME).set_trans(Tween.TRANS_SINE)
	create_tween().tween_property(_puff_mat, "albedo_color:a", 0.0, LIFT_TIME).set_trans(Tween.TRANS_SINE)
