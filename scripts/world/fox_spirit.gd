@tool
class_name FoxSpirit
extends Node3D
## Rynka as a fox spirit (model: Quaternius "Fox", CC0): a see-through body of pink light.
## Others drive it: RynkaGuide makes it run ahead of the boat, main.gd makes it leap
## toward the next place after a memory. Animations: "Idle", "Gallop", "Gallop_Jump",
## "Jump_ToIdle", "Walk" (from the model).

@export var color := Color("#ff70c8"):
	set(v):
		color = v
		if _mat:
			_mat.set_shader_parameter("color", color)
@export_range(0.3, 3.0, 0.05, "suffix:m") var body_length := 1.9  ## nose to tail tip

const MODEL := "res://assets/characters/fox/fox.glb"
const LOOPING := ["Idle", "Idle_2", "Gallop", "Walk"]
const TAIL_STIFFNESS := 0.9   # low: the tail swings widely
const TAIL_DRAG := 0.25
const TAIL_GRAVITY := 0.4     # the tail droops a little when it lags behind
const EAR_STIFFNESS := 2.5    # ears are firmer: they only flick
const EAR_DRAG := 0.45
## m/s her paws travel over the ground at speed 1, for a 1 m long fox (measured on the model's
## feet): the animations are sped up or slowed down to match how fast she really goes
const GALLOP_PACE := 1.6
const WALK_PACE := 0.42
const TURN_RATE := 5.0        # how quickly she turns toward where she goes (higher: sharper)
const LEAN := 0.12            # how much she leans into a turn
const RESTS := ["Idle", "Idle_2", "Idle_2_HeadLow"]  # while she waits, she changes now and then
const REST_CHANGE := Vector2(4.0, 8.0)  # s between two changes (random in this range)
const SPLASH_COUNT := 26      # droplets of light when she goes in or out of the water
## Moments of the model's "Gallop_Jump" (s), measured on its paws: a leap is driven phase by
## phase so the legs match the arc (crouch and push on the water, stretch out in the air)
const JUMP := "Gallop_Jump"
const JUMP_CROUCH := 0.2      # she starts to crouch
const JUMP_TAKEOFF := 0.53    # the hind paws leave the water
const JUMP_LANDING := 0.9     # the front paws touch it again

var opacity := 1.0:
	set(v):
		opacity = clampf(v, 0.0, 1.0)
		if _mat:
			_mat.set_shader_parameter("opacity", opacity)
		visible = opacity > 0.01

var _anim: AnimationPlayer
var _mat: ShaderMaterial
var _current := ""
var _rest_left := 0.0
var _jump_phase := ""


func _ready() -> void:
	var model: Node3D = load(MODEL).instantiate()
	add_child(model)  # not owned: rebuilt each time, never saved in the scene
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/fox_spirit.gdshader")
	_mat.set_shader_parameter("color", color)
	var size := Vector3.ZERO
	for m in model.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).material_override = _mat
		(m as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		size = size.max((m as MeshInstance3D).get_aabb().size * (m as Node3D).global_transform.basis.get_scale())
	var longest := maxf(size.x, size.z)
	if longest > 0.0:
		model.scale = Vector3.ONE * body_length / longest
	_anim = model.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if _anim:
		for a in LOOPING:
			if _anim.has_animation(a):
				_anim.get_animation(a).loop_mode = Animation.LOOP_LINEAR
	var skeleton := model.find_children("*", "Skeleton3D", true, false)
	if not skeleton.is_empty() and not Engine.is_editor_hint():
		_add_springs(skeleton[0] as Skeleton3D)
	play("Idle")


## The tail and the ears follow the body with a little delay, like real fur:
## they swing behind her when she leaps and bounce when she lands
func _add_springs(skeleton: Skeleton3D) -> void:
	var springs := SpringBoneSimulator3D.new()
	skeleton.add_child(springs)
	springs.mutable_bone_axes = true  # they follow the animation, and add their swing to it
	springs.setting_count = 3
	var chains := [["Tail1", "Tail8"], ["Ear1.L", "Ear4.L"], ["Ear1.R", "Ear4.R"]]
	for i in chains.size():
		springs.set_root_bone_name(i, chains[i][0])
		springs.set_end_bone_name(i, chains[i][1])
		springs.set_extend_end_bone(i, true)
		springs.set_end_bone_length(i, 0.2)
		var tail: bool = i == 0
		springs.set_stiffness(i, TAIL_STIFFNESS if tail else EAR_STIFFNESS)  # how fast it comes back
		springs.set_drag(i, TAIL_DRAG if tail else EAR_DRAG)  # how fast the swing calms down
		springs.set_gravity(i, TAIL_GRAVITY if tail else 0.0)


func play(anim: String, speed := 1.0) -> void:
	if not _anim or not _anim.has_animation(anim):
		return
	_jump_phase = ""
	_anim.speed_scale = speed
	if anim != _current or not _anim.is_playing():
		_current = anim
		_anim.play(anim, 0.25)


## Plays an animation from its start, sped up or slowed down to last `duration` seconds
func play_over(anim: String, duration: float) -> void:
	if not _anim or not _anim.has_animation(anim):
		return
	_current = anim
	_anim.speed_scale = _anim.get_animation(anim).length / maxf(duration, 0.05)
	_anim.play(anim, 0.1)
	_anim.seek(0.0, true)


## Plays an animation over and over, each round lasting `duration` seconds (one leap after another)
func play_loop_over(anim: String, duration: float) -> void:
	if not _anim or not _anim.has_animation(anim):
		return
	var a := _anim.get_animation(anim)
	a.loop_mode = Animation.LOOP_LINEAR
	_anim.speed_scale = a.length / maxf(duration, 0.05)
	if _current != anim:
		_current = anim
		_anim.play(anim, 0.2)
		_anim.seek(0.0, true)


## A leap, phase by phase: "crouch" (before the first one), "air" (takeoff to landing),
## "ground" (paws on the water, to the next takeoff), each lasting `duration` seconds.
## Call it every frame; it acts when the phase changes. "" forgets the last phase.
func jump_phase(phase: String, duration: float) -> void:
	if phase == _jump_phase or not _anim or not _anim.has_animation(JUMP):
		return
	_jump_phase = phase
	if phase == "":
		return
	var a := _anim.get_animation(JUMP)
	a.loop_mode = Animation.LOOP_LINEAR  # "ground" goes on through the end into the next round
	var span := 0.0
	match phase:
		"crouch":
			span = JUMP_TAKEOFF - JUMP_CROUCH
			_start_at(JUMP_CROUCH)
		"air":
			span = JUMP_LANDING - JUMP_TAKEOFF
			if _current != JUMP:
				_start_at(JUMP_TAKEOFF)
		"ground":
			span = a.length - JUMP_LANDING + JUMP_TAKEOFF
	_anim.speed_scale = span / maxf(duration, 0.05)


func _start_at(time: float) -> void:
	_current = JUMP
	_anim.play(JUMP, 0.15)
	_anim.seek(time, true)


## Runs (or walks) at `speed` m/s: the gait is chosen and its pace matched to the ground,
## so her paws do not slide on the water
func move_at(speed: float, walk_below := 2.2) -> void:
	if speed > walk_below:
		play("Gallop", speed / (GALLOP_PACE * body_length))
	else:
		play("Walk", maxf(speed, 0.2) / (WALK_PACE * body_length))


## Waiting: she stands, looks around, lowers her head... changing now and then
func rest(dt: float) -> void:
	_rest_left -= dt
	if _rest_left <= 0.0 or not _current in RESTS:
		_rest_left = randf_range(REST_CHANGE.x, REST_CHANGE.y)
		var pick: String = RESTS[randi() % RESTS.size()] if _current in RESTS else "Idle"
		if _anim and _anim.has_animation(pick):
			_current = pick
			_jump_phase = ""
			_anim.speed_scale = 1.0
			_anim.play(pick, 0.6)  # a slow blend: no jolt


## Faces a point on the water at once (turns around its up axis only)
func face(p: Vector3) -> void:
	var d := Vector3(p.x - global_position.x, 0, p.z - global_position.z)
	if d.length() > 0.01:
		rotation.y = atan2(d.x, d.z)  # the model looks along +Z
		rotation.z = 0.0


## Turns toward a point smoothly, leaning into the turn like a running animal
func turn_toward(p: Vector3, dt: float, rate := TURN_RATE) -> void:
	var d := Vector3(p.x - global_position.x, 0, p.z - global_position.z)
	if d.length() < 0.01:
		return
	var want := atan2(d.x, d.z)
	var diff := wrapf(want - rotation.y, -PI, PI)
	var step := diff * minf(1.0, dt * rate)
	rotation.y += step
	var lean_to := clampf(-step / maxf(dt, 0.001) * LEAN, -0.35, 0.35)
	rotation.z = lerpf(rotation.z, lean_to, minf(1.0, dt * 4.0))


## Droplets of light bursting from the water where she goes in or comes out
func splash(at: Vector3, strength := 1.0) -> void:
	var p := GPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.9
	p.amount = int(SPLASH_COUNT * strength)
	p.lifetime = 0.9
	p.visibility_aabb = AABB(Vector3(-3, -1, -3), Vector3(6, 5, 6))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_axis = Vector3.UP
	pm.emission_ring_radius = 0.35
	pm.emission_ring_inner_radius = 0.1
	pm.emission_ring_height = 0.02
	pm.direction = Vector3.UP
	pm.spread = 35.0
	pm.initial_velocity_min = 1.2 * strength
	pm.initial_velocity_max = 2.6 * strength
	pm.gravity = Vector3(0, -6.0, 0)
	pm.scale_min = 0.6
	pm.scale_max = 1.3
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 1))
	grad.set_color(1, Color(1, 1, 1, 0))
	var gt := GradientTexture1D.new()
	gt.gradient = grad
	pm.color_ramp = gt
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 0.09
	q.material = MeshUtils.glow_material(color.lerp(Color.WHITE, 0.4), 1.0)
	p.draw_pass_1 = q
	get_parent().add_child(p)
	p.global_position = Vector3(at.x, 0.05, at.z)
	p.emitting = true
	p.finished.connect(p.queue_free)


## Tilts the nose up (> 0) or down (< 0), to follow a jump's arc
func set_pitch(angle: float) -> void:
	rotation.x = -angle
