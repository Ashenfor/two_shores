extends Node3D
## Two Shores — runs the game in main.tscn.
## The level itself (lake, decor, boat, memories, UI) is laid out in the editor.
## This script handles what ties it together: the Shift between the two worlds,
## the colour palettes, ripples on the water, the camera, the memories and Rynka's lines.

const SHIFT_DURATION := 3.6
const WET_DURATION := 3.0        # seconds for the drops to dry after a Shift
const SETTLE_TIME := 1.5         # seconds after a Shift before a memory scene may start
const DARK_FADE := 2.5           # seconds for the light to fade when entering a dark cove
const CAVE_FADE := 1.0           # seconds to fade to black going in or out of the cave
const LEAP_CAMERA_TIME := 1.2    # s for the camera to turn toward where she will leap (she waits)
const LEAPS := 4                 # leaps in a row; she dives into the water at the end of the last
const LEAP_AIR := 0.75           # s in the air
const LEAP_TOUCH := 0.32         # s her paws are on the water between two leaps (crouch, push)
const LEAP_CROUCH := 0.3         # s she crouches before the first leap
const LEAP_PITCH := 0.5          # how much her nose follows the arc (the animation tilts her too)
const LEAP_LENGTH := 4.5         # m per leap
const QUIET_AFTER := "tree"      # once this memory is complete, Rynka stops her passing comments
const LEAP_HEIGHT := 1.0        # m at the top of a leap (her body rises a little more in the animation)
const LEAP_ZIGZAG := 1.6         # m to each side of her way: she leaps left, right, left...
const LEAP_DIVE := 0.45         # how much deeper than a leap's arc her last one goes (into the water)
const CAVE_LANTERN_BOOST := 2.4# the lantern shines this much brighter in the cave
const EXIT_HINT_GAP := 20.0      # s before the "not without it" hint at the cave's exit shows again
const CAMERA_CLEARANCE := 0.6   # m the camera keeps from shores, walls and obstacles
const MAX_RINGS := 16
const NO_REFLECTION_LAYER := 3   # render layer the mirror camera ignores (things on the water line)
const SCENE_DURATION := 9.0      # seconds a spectral scene holds the camera (at least: it waits for its lines)
const SCENE_TALK_DELAY := 1.5    # s after the scene appears before its line
const REACTION_AFTER := 2.0      # s the scene stays after its lines, before the cut to Rynka reacting
const REACTION_BACK := 2.6       # m from her reflection to the camera, on the surface
const TALK_GAP := 0.8            # s of quiet between two moments of dialogue in a cinematic
const CINE_BLEND := 2.5          # s for the camera to leave the boat for a cinematic, and to come back
const CINE_MOVE := 3.0           # s to glide from one shot to the next
const CINE_PAUSE := 1.0          # s on a shot after its line, before the next one
const RYNKA_CALL := "rynka_calling"  # until the first Shift, she calls from under the water, now and then
const FIRST_SHIFT_HINT := "hint_first_shift"  # ...and from her second call on, this hint follows
const FIRST_SHIFT_DELAY := 8.0   # s before she first calls (the title first)
const FIRST_SHIFT_GAP := 16.0    # s from one call to the next
const INTRO_TALK := ["rynka_first_meeting", "rynka_intro_guide", "rynka_intro_lake"]  # her introduction, one per shot
const HENDER_INTRO := "hender_intro"          # his answer, after her first words
const HENDER_HEARS := "hender_hears_her"      # his reaction to her first call (before the first Shift)
const HENDER_AFTER := "hender_after_"         # + a memory's id: his answer to Rynka, after its scene
const HENDER_FOCUS := 1.4                     # s for the camera to turn to Hender when he answers
const ROD_FOUND := "rod_found"                # the hidden fishing rod is found: her line...
const HENDER_ROD_FOUND := "hender_rod_found"  # ...and his
const FISH_HINT := "   ·   F: fish"           # added to the controls once the rod is found
const FISH_FIRST := "fish_"                   # + a fish's id: her line the first time it is caught
const FISH_ALL := "fish_all"                  # every fish caught
const SHOWCASE_HEIGHT := 14.0    # m: the camera rises this high to show a place that just opened
const SHOWCASE_BACK := 30.0      # m it stays back from that place
const UNLOCK_TALK := "unlock_"   # + the memory's id: Rynka's line when its place opens
const BONUS_VIEW_HEIGHT := 4.5   # m: the camera's height over a bonus place
const SCENE_CAMERA_TIME := 3.0   # seconds for the camera to glide to a scene, and back

## Colours of the two worlds; the Shift blends from one to the other
const PALETTES := {
	"real": {
		"top": Color("#03061a"), "mid": Color("#151245"), "horizon": Color("#5a3270"), "fog": Color("#2a1e4a"),
		"aurora": Color("#2fd49a"), "moon": Color("#ffe2b0"), "water": Color("#060a22"), "silhouette": Color("#020309"),
		"far": Color("#1c1638"), "firefly": Color("#ffc36b"), "lantern": Color("#ffae55"), "moon_light": Color("#9aa6ff"),
		"mist": Color("#5b4a8a"), "stars": 1.0, "aurora_amt": 0.38, "fog_density": 0.011,
	},
	"mirror": {
		"top": Color("#010e14"), "mid": Color("#06354a"), "horizon": Color("#e48ab4"), "fog": Color("#3a4a66"),
		"aurora": Color("#ff5fcf"), "moon": Color("#bdf7ff"), "water": Color("#03161d"), "silhouette": Color("#020a10"),
		"far": Color("#24435a"), "firefly": Color("#7ff6ff"), "lantern": Color("#8ff9ff"), "moon_light": Color("#ff9fd8"),
		"mist": Color("#8a6a9a"), "stars": 2.6, "aurora_amt": 0.7, "fog_density": 0.015,
	},
	"dawn": {  # the "Yes" ending: day rises over the lake, whichever side we are on
		"top": Color("#2b3f73"), "mid": Color("#8c78a8"), "horizon": Color("#ffbf8f"), "fog": Color("#b993a6"),
		"aurora": Color("#ffd9a8"), "moon": Color("#fff2da"), "water": Color("#2b3354"), "silhouette": Color("#1b1828"),
		"far": Color("#5c4d72"), "firefly": Color("#ffe2a8"), "lantern": Color("#ffd08f"), "moon_light": Color("#ffd5ad"),
		"mist": Color("#dcaabb"), "stars": 0.12, "aurora_amt": 0.08, "fog_density": 0.008,
	},
}
const FOG_BANK_COLOR := Color("#3d3854")  # the view's fog colour, deep in a fog bank
const FOG_BANK_DENSITY := 0.09            # extra fog over the whole view, deep in a fog bank
const REVEAL_MOVE := 2.2  # s for the camera to glide from one memory to the next (colour reveal)
const REVEAL_STOP := 4.5   # s it stays on each memory
const REVEAL_INTRO := 7.0  # s on the fog's scene first, for her words (the reveal)
const LANTERN_OUT := 4.0   # s for the lantern to come back ("Not yet")
const FINAL_FADE := 1.4    # s to fade to black at the end of the jetty
const FINAL_HIDE := "Lake/LastDay"  # hidden while they talk on the jetty (and after)
const FINAL_SHOT_TIME := 6.0 # s on each camera shot while they talk
const FINAL_TALK := ["rynka_last_after_scene", "rynka_last_lantern", "rynka_last_talk", "rynka_last_question"]  # in order
const ENDING_PULL := 16.0  # s for the camera to pull back over the lake ("Yes")
const ENDING_RISE := 14.0  # s for the two flames to rise together ("Yes")
const DAWN_TIME := 14.0    # s for the dawn to rise
const CREDITS_AFTER := 9.0 # s after the answer before the credits show
const CREDITS_HOLD := 12.0       # s the credits stay before the teaser
const TEASER_ALARM_FADE := 4.0   # s for the alarm clock to fade in after the credits
const TEASER_LINE := "teaser_alarm"  # Rynka's line in the dark (data/dialogue.json)
const TEASER_QUIT := 2.5         # s of black (the alarm fading out) after her line, then the game closes
const ENDING_IMAGE :="res://assets/images/ending.png"  # optional: their true forms together

@export var silhouette_materials: Array[StandardMaterial3D] = []  ## treelines: coloured by the palette
@export var far_materials: Array[StandardMaterial3D] = []         ## distant mountains

@onready var env: Environment = $WorldEnvironment.environment
@onready var moon: DirectionalLight3D = $Moon
@onready var camera: Camera3D = $Camera
@onready var reflection: PlanarReflection = $Reflection
@onready var water_mat: ShaderMaterial = $Water.material_override
@onready var fireflies: GPUParticles3D = $Fireflies
@onready var boat: Boat = $Boat
@onready var music: Music = $Music
@onready var dialogue: DialogueBox = $Dialogue
@onready var rynka_talk: RynkaTalk = $Dialogue/RynkaTalk
@onready var guide: RynkaGuide = $RynkaGuide
@onready var post_mat: ShaderMaterial = $UI/PostFX.material
@onready var caption: Label = $UI/Caption
@onready var title_box: Control = $UI/Title
@onready var hint: Label = $UI/Hint

var cur := {}
var refl_env: Environment
var sky_mat: ShaderMaterial
var firefly_mat: ShaderMaterial
var firefly_process: ParticleProcessMaterial
var mist_mats: Array[ShaderMaterial] = []
var props: Array[LakeProp] = []
var reeds: Array[ReedClump] = []
var memories: Array[MemoryPlace] = []

var rings := PackedVector4Array()
var ring_idx := 0
# Shift (crossing the reflection)
var world := 0
var transitioning := false
var p := 0.0
var from_w := 0
var to_w := 0
var swapped := false
var w := 0.0
var wet := 0.0  # 1 when we come out of the water, then it dries
var since_shift := 99.0  # seconds since the last Shift ended
var darkness := 0.0      # 1 inside a dark place
var in_cave := false
var cave_busy := false   # fading in or out of the cave
var cave_fade := 0.0
var last_exit_hint := -INF
var leap_pending := false
var leap_t := -1.0       # time into Rynka's leaps (-1: not leaping)
var leap_dir := Vector3.FORWARD
var leap_phase := -1     # which part of which leap she is in (to start each animation once)
var leap_fox: FoxSpirit
var leap_cam_from := Vector3.ZERO  # where the camera was when the leaps began
var leap_look_from := Vector3.ZERO
var leap_cam_to := Vector3.ZERO    # where it watches her leaps from
# The fog, the reveal, the end
var fog_banks: Array[FogBank] = []
var bonus_spots: Array[BonusSpot] = []
var in_fog := false
var fog_depth := 0.0           # 0..1: how deep in a fog bank the boat is
var base_sky_affect := 0.0
var refl_guide: ReflectionGuide
var fog_hinted := false
var reveal_pending := false
var reveal_t := -INF           # time into the colour reveal's travelling shot (-INF: none)
var reveal_stops: Array[MemoryPlace] = []
var reveal_from := Vector3.ZERO
var reveal_look_from := Vector3.ZERO
var reveal_done := -1          # last memory given its colours
var final_mem: MemoryPlace = null
var final_talk: Array = []     # the last moments' dialogue keys, still to play
var final_shots: Array[Marker3D] = []
var final_shot_i := 0
var final_shot_t := 0.0
var final_answer := -1         # 0: "Yes", 1: "Not yet"
var ending := ""               # "", "yes" or "explore"
var alarm: AlarmSound          # the alarm clock after the credits (the teaser)
var cine_running := false      # a cinematic holds the camera
var intro_pending := false     # the first time in the reflection: her introduction
var last_first_hint := 0.0
var fishing: Fishing           # the hidden fishing game (once the rod is found)
var rods: Array[RodPickup] = []
var first_cast := true
var calls := 0                 # how many times she called before the first Shift
var rynka_refl_scale := Vector3.ONE
var leaving: MemoryPlace = null  # its scene is over, Rynka leads the boat out (exit_radius)
var reveal_mem: MemoryPlace = null
var rynka_base_scale := Vector3.ONE
var lantern_dim := 1.0         # the lantern's light (it dies out at the last memory)
var dawn := 0.0
# Memories and dialogue
var test_memory := 0  # screenshot tests: which memory --jetty / --loop use
var rynka_queue: Array[String] = []  # Rynka's moments waiting to be said (in the reflection)
var met_rynka := false
var scene_lock := 0.0  # seconds left in the current spectral scene (boat and Shift wait)
var scene_blend := 0.0
var scene_cam_time := SCENE_CAMERA_TIME  # how fast the camera goes to the scene and back
var scene_cam_pos := Vector3.ZERO
var scene_cam_look := Vector3.ZERO
# Misc
var t := 0.0
var mouse_s := Vector2.ZERO
var look_s := Vector3(0, 1, -10)
var last_ring := 0.0
var last_drop := 0.0
var last_idle := 0.0
var shot_mode := false  # screenshot tests: ignore the real mouse


func _ready() -> void:
	for k in PALETTES.real:
		cur[k] = PALETTES.real[k]
	rings.resize(MAX_RINGS)
	for i in MAX_RINGS:
		rings[i] = Vector4(0, 0, -100, 0)
	sky_mat = env.sky.sky_material
	# the mirror camera: same mood, but no tonemapping or glow (applied only once, on screen)
	refl_env = env.duplicate()
	refl_env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	refl_env.glow_enabled = false
	reflection.set_environment(refl_env)
	reflection.cam.cull_mask &= ~(1 << (NO_REFLECTION_LAYER - 1))
	water_mat.set_shader_parameter("reflection_tex", reflection.get_texture())
	firefly_process = fireflies.process_material
	firefly_mat = (fireflies.draw_pass_1 as QuadMesh).material
	for m in $Mist.get_children():
		mist_mats.append((m as MeshInstance3D).material_override)
	camera.make_current()
	camera.cull_mask &= ~(1 << (Boat.RYNKA_REFLECTION_LAYER - 1))  # only her reflection shows
	# Everything placed on the lake
	for n in get_tree().get_nodes_in_group("lake_props"):
		props.append(n)
		if (n as LakeProp).blocks_boat:
			boat.obstacles.append(n)
		if n is River:
			boat.rivers.append(n)
	for n in get_tree().get_nodes_in_group("reed_clumps"):
		reeds.append(n)
	for n in get_tree().get_nodes_in_group("memories"):
		memories.append(n)
	for n in get_tree().get_nodes_in_group("waterways"):
		boat.waterways.append(n)
	var start: Node3D = $BoatStart
	boat.place(start.global_position, start.global_rotation.y)
	boat.ripple.connect(add_ring)
	guide.ripple.connect(add_ring)
	for prop in props:  # the one-side obstacles her fox warns about
		if prop is Barrier and not prop is Gate and prop.side != LakeProp.WorldSide.BOTH:
			guide.barriers.append(prop)
	_show_cave(false)
	for n in get_tree().get_nodes_in_group("bonus_spots"):
		bonus_spots.append(n)
	for n in get_tree().get_nodes_in_group("shift_toys"):
		n.ripple.connect(add_ring)
	fishing = Fishing.new()
	add_child(fishing)
	fishing.setup(self, boat)
	fishing.ripple.connect(add_ring)
	fishing.caught.connect(_on_fish_caught)
	fishing.landed.connect(_on_float_landed)
	for prop in props:
		if prop is RodPickup:
			rods.append(prop)
	for n in get_tree().get_nodes_in_group("fog_banks"):
		fog_banks.append(n)
	base_sky_affect = env.fog_sky_affect
	refl_guide = ReflectionGuide.new()
	refl_guide.color = guide.color
	add_child(refl_guide)
	dialogue.answered.connect(_on_answered)
	dialogue.finished.connect(_on_dialogue_finished)
	leap_fox = FoxSpirit.new()
	add_child(leap_fox)
	leap_fox.opacity = 0.0
	rynka_base_scale = boat.rynka_flame.scale
	rynka_refl_scale = boat.rynka_reflection.scale
	boat.rynka_flame.visible = false  # she shows herself in her introduction
	_set_world(false)
	_apply_palette()
	# title, then the controls hint
	create_tween().tween_property(title_box, "modulate:a", 0.0, 3.0).set_delay(3.0)
	hint.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(hint, "modulate:a", 0.75, 2.0).set_delay(4.0)
	tw.tween_property(hint, "modulate:a", 0.0, 2.0).set_delay(12.0)
	_check_screenshot_mode()


# =====================================================================
# MAIN LOOP
# =====================================================================
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and not event.pressed and event.physical_keycode == KEY_F:
		fishing.release()  # let go: the cast
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_SHIFT and scene_lock <= 0.0:
			start_shift()
		elif event.physical_keycode == KEY_F and fishing.has_rod:
			_toggle_fishing()
		elif event.physical_keycode == KEY_F11:
			var fs := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if fs else DisplayServer.WINDOW_MODE_FULLSCREEN)
		elif event.physical_keycode == KEY_ESCAPE:
			get_tree().quit()


func _process(dt: float) -> void:
	dt = minf(dt, 0.05)
	t += dt
	boat.roll = roll_at()
	boat.frozen = scene_lock > 0.0 or cave_busy or intro_pending or fishing.line_out()  # her introduction: the boat slows down first
	if fishing.line_out() and (scene_lock > 0.0 or cave_busy):
		fishing.reel_in()
	dialogue.clear = scene_lock > 0.0 or cine_running  # in a cinematic the words are for reading
	boat.step(dt)
	_update_hull_mask()
	_update_mouse()
	_update_memories(dt)
	_update_reeds()
	_update_rings()
	var dip := _update_transition(dt)
	_apply_palette()
	_update_camera(dt, dip)
	Plants.set_boat_pos(boat.pos)
	water_mat.set_shader_parameter("now", t)
	water_mat.set_shader_parameter("rings", rings)
	var vp := get_viewport().get_visible_rect().size
	post_mat.set_shader_parameter("aspect", vp.x / vp.y)


## The water (and Rynka's light on it) stays out of the boat's hull, which dips below the surface.
## Not during the Shift: the boat turns over through the water then.
func _update_hull_mask() -> void:
	var on := boat.waterline_len > 0.0 and boat.visible and not transitioning
	var inv := boat.global_transform.affine_inverse()
	for m: ShaderMaterial in [water_mat, boat.aura.pool_material()]:
		if t < 0.1:  # its shape, once (measured on the model when the boat is ready)
			m.set_shader_parameter("hull_half", boat.waterline_half)
		m.set_shader_parameter("boat_inv", inv)
		m.set_shader_parameter("hull_len", boat.waterline_len if on else 0.0)


func start_shift() -> void:
	if transitioning or ending == "yes":
		return
	if in_fog:  # the fog holds the boat to this side: the water only trembles
		for k in 3:
			add_ring(boat.pos.x + randf_range(-0.8, 0.8), boat.pos.z + randf_range(-0.8, 0.8), 0.7, t + k * 0.15)
		if not fog_hinted:
			fog_hinted = true
			rynka_queue.append("hint_fog_shift")
		return
	fishing.on_shift_start()  # a fish biting now is pulled through the mirror
	transitioning = true
	p = 0.0
	from_w = world
	to_w = 1 - world
	swapped = false
	music.dive(SHIFT_DURATION)


## Flip: one smooth half-turn through the water. 0 → 90° (the boat touches the water),
## the worlds swap, then -90° → 0. The speed never jumps, so the swap is not felt.
func roll_at() -> float:
	if not transitioning:
		return 0.0
	var e := p * p * p * (p * (p * 6.0 - 15.0) + 10.0)  # smootherstep: soft start and end
	var a := PI * e
	return a if a < PI / 2.0 else a - PI


func _update_transition(dt: float) -> float:
	var dip := 0.0
	if transitioning:
		p = minf(1.0, p + dt / SHIFT_DURATION)
		dip = pow(sin(PI * p), 1.4)
		w = lerpf(from_w, to_w, smoothstep(0.38, 0.62, p))
		if not swapped and p >= 0.5:
			swapped = true
			world = to_w
			_set_world(world == 1)
			music.set_mirror(world == 1)
			for k in 4:
				add_ring(boat.pos.x + randf_range(-1, 1), boat.pos.z + randf_range(-1.5, 1.5), 1.4, t + k * 0.12)
			_show_caption("the other side of the reflection" if world == 1 else "the surface")
			wet = 1.0  # we come out of the water: drops on the screen
		post_mat.set_shader_parameter("wave", p * 1.8 - 0.2)
		post_mat.set_shader_parameter("flash", exp(-pow((p - 0.5) * 9.0, 2.0)) * 0.5)
		if p >= 1.0:
			transitioning = false
			fishing.on_shift_end()
			for toy in get_tree().get_nodes_in_group("shift_toys"):  # little plays with the Shift (seen once it is over)
				var key: String = toy.shifted(boat.pos, world == 1)
				if key != "" and met_rynka and dialogue.has_key(key):
					rynka_queue.append(key)
	else:
		post_mat.set_shader_parameter("flash", 0.0)
	wet = maxf(0.0, wet - dt / WET_DURATION)
	post_mat.set_shader_parameter("wet", smoothstep(0.0, 0.6, wet))
	post_mat.set_shader_parameter("shift_amount", dip)
	_mix_palette(w)
	return dip


## What exists in each world: lake objects, Rynka on the boat, her lines
func _set_world(in_reflection: bool) -> void:
	for prop in props:
		prop.set_world(in_reflection)
	boat.set_world(in_reflection)
	var rynka_bit := 1 << (Boat.RYNKA_LAYER - 1)
	camera.cull_mask = (camera.cull_mask | rynka_bit) if in_reflection else (camera.cull_mask & ~rynka_bit)
	dialogue.set_underwater(not in_reflection)
	if in_reflection and not met_rynka and transitioning:
		met_rynka = true
		intro_pending = true  # once the boat is back up: she shows herself


# =====================================================================
# PALETTE
# =====================================================================
func _mix_palette(k: float) -> void:
	for key in cur:
		var a = PALETTES.real[key]
		var b = PALETTES.mirror[key]
		cur[key] = a.lerp(b, k) if a is Color else lerpf(a, b, k)
		if dawn > 0.0:  # the "Yes" ending
			var d = PALETTES.dawn[key]
			cur[key] = cur[key].lerp(d, dawn) if d is Color else lerpf(cur[key], d, dawn)


func _apply_palette() -> void:
	for e in [env, refl_env]:  # in a fog bank, the whole view thickens (the sky too)
		var thick := fog_depth * (1.0 if e == env else 0.25)  # her reflection must stay clear
		e.fog_light_color = cur.fog.lerp(FOG_BANK_COLOR, fog_depth)
		e.fog_density = cur.fog_density + FOG_BANK_DENSITY * thick
		e.fog_sky_affect = lerpf(base_sky_affect, 1.0, fog_depth)
		e.volumetric_fog_albedo = cur.fog.lightened(0.3)
	sky_mat.set_shader_parameter("top_color", cur.top)
	sky_mat.set_shader_parameter("mid_color", cur.mid)
	sky_mat.set_shader_parameter("horizon_color", cur.horizon)
	sky_mat.set_shader_parameter("aurora_color", cur.aurora)
	sky_mat.set_shader_parameter("moon_color", cur.moon)
	sky_mat.set_shader_parameter("stars_amount", cur.stars)
	sky_mat.set_shader_parameter("aurora_amount", cur.aurora_amt)
	water_mat.set_shader_parameter("water_color", cur.water)
	water_mat.set_shader_parameter("moon_color", cur.moon)
	moon.light_color = cur.moon_light
	for m in silhouette_materials:
		m.albedo_color = cur.silhouette
	for m in far_materials:
		m.albedo_color = cur.far
	for m in mist_mats:
		m.set_shader_parameter("mist_color", cur.mist)
	firefly_mat.set_shader_parameter("color", cur.firefly)
	firefly_process.gravity = Vector3(0, 0.12 * w, 0)  # fireflies rise in the reflection
	boat.set_lantern_color(cur.lantern)
	post_mat.set_shader_parameter("flash_color", cur.aurora)
	Plants.apply_palette(cur.silhouette, cur.far, w)


# =====================================================================
# RIPPLES
# =====================================================================
func add_ring(x: float, z: float, amp := 1.0, start := -1.0) -> void:
	rings[ring_idx] = Vector4(x, z, t if start < 0.0 else start, amp)
	ring_idx = (ring_idx + 1) % MAX_RINGS


func _update_rings() -> void:
	if absf(boat.vel) > 0.25 and t - last_ring > 0.45:
		last_ring = t
		add_ring(boat.pos.x + sin(boat.heading) * 1.2, boat.pos.z + cos(boat.heading) * 1.2, minf(1.0, absf(boat.vel)))
	if t - last_idle > 3.2:
		last_idle = t
		add_ring(boat.pos.x, boat.pos.z, 0.35)
	if t - last_drop > 0.9:  # drops falling here and there
		last_drop = t + randf() * 1.2
		var a := randf() * TAU
		var r := 4.0 + randf() * 22.0
		add_ring(boat.pos.x + sin(a) * r, boat.pos.z - cos(a) * r, 0.25 + randf() * 0.3)


## A ripple when the boat pushes through a clump of reeds
func _update_reeds() -> void:
	if absf(boat.vel) < 0.2:
		return
	for r in reeds:
		if not r.is_visible_in_tree() or t - r.last_ripple < 0.7:
			continue
		var c := r.global_position
		var d := Vector2(boat.pos.x - c.x, boat.pos.z - c.z)
		if d.length() < r.reach() + 0.8:
			r.last_ripple = t
			var k := minf(1.0, r.reach() / maxf(d.length(), 0.001))
			add_ring(c.x + d.x * k, c.z + d.y * k, 0.55)


# =====================================================================
# MEMORIES (DESIGN.md "Game loop")
# =====================================================================
func _update_memories(dt: float) -> void:
	scene_lock = maxf(0.0, scene_lock - dt)
	var in_reflection := world == 1 and not transitioning
	since_shift = 0.0 if transitioning else since_shift + dt
	var settled := since_shift > SETTLE_TIME
	var open := true  # memories open one after the other, in the story's order
	for m in memories:
		m.active = open
		open = open and m.state == MemoryPlace.State.DONE
		match m.update(dt, boat.pos, in_reflection, settled):
			"picked":
				if m.hangs_on_boat:
					boat.set_lantern(true)
				add_ring(boat.pos.x, boat.pos.z, 1.2)
				rynka_queue.append(m.dialogue_found)
			"delivered":
				_play_scene(m)
			"hint":  # its light is seen from the wrong side
				rynka_queue.append("hint_other_side")
			"near":  # a memory without a fragment: on the way there
				if m.dialogue_found != "":
					rynka_queue.append(m.dialogue_found)
	if reveal_pending and scene_lock <= 0.0 and not transitioning:
		reveal_pending = false
		_start_reveal()
	_update_reveal(dt)
	_update_final(dt)
	if leap_pending and scene_lock <= 0.0 and not transitioning:  # the camera goes straight on to her
		leap_pending = false
		_start_leaps()
	_update_leaps(dt)
	var free := scene_lock <= 0.0 and not transitioning and not cine_running and not cave_busy
	if intro_pending and free and since_shift > 0.5 and absf(boat.vel) < 0.15:
		intro_pending = false
		_intro()
	for rod in rods:  # the hidden fishing rod
		if free and met_rynka and rod.take_if_near(boat.pos):
			fishing.has_rod = true
			rynka_queue.append(ROD_FOUND)
			rynka_queue.append(HENDER_ROD_FOUND)
			hint.text += FISH_HINT
			var tw := create_tween()  # the controls, with fishing now
			tw.tween_property(hint, "modulate:a", 0.75, 1.5)
			tw.tween_interval(9.0)
			tw.tween_property(hint, "modulate:a", 0.0, 2.0)
	for spot in bonus_spots:  # quiet places found along the way: a short look at them
		if free and met_rynka and leap_t < 0.0 and not leap_pending and spot.discover(boat.pos) and spot.dialogue_key != "":
			_bonus_cinematic(spot)
			free = false
	if not met_rynka and not transitioning and not dialogue.is_playing() and world == 0 \
			and t > FIRST_SHIFT_DELAY and t - last_first_hint > FIRST_SHIFT_GAP:
		last_first_hint = t  # the boat is free, but she calls him to her side of the water
		_rynka_calls()
	_update_cave(dt)
	_update_guide(dt)
	# Rynka's moments, one after the other (from the surface her words ripple in the water)
	var calm := not transitioning and scene_lock <= 0.0 and not dialogue.is_playing()
	if calm and not rynka_queue.is_empty():
		dialogue.play(rynka_queue.pop_front())
	elif met_rynka and not _is_done(QUIET_AFTER):  # now and then, she keeps us company (not near the end)
		rynka_talk.update(dt, calm, in_reflection, dialogue)


## Rynka shows the way to the next memory in the story (the first one not complete)
func _update_guide(dt: float) -> void:
	var route := PackedVector3Array()
	var goal := ""
	# she only starts guiding once the first memory is complete (the leaps introduce her)
	if not transitioning and scene_lock <= 0.0 and not memories.is_empty() \
			and memories[0].state == MemoryPlace.State.DONE:
		if leaving:  # first out of the place we are in (the tree's maze)
			route = leaving.exit_route()
			goal = leaving.memory_id + "_out"
		else:
			for m in memories:
				if m.state != MemoryPlace.State.DONE:
					route = m.guide_route(boat.pos)
					goal = "%s_%d" % [m.memory_id, m.state]
					break
	# in a dark place the screen dims, and Rynka shows the way more often
	var in_dark := in_cave
	for ww in boat.waterways:
		if ww.dark and ww.contains(boat.pos):
			in_dark = true
	darkness = move_toward(darkness, float(in_dark), dt / DARK_FADE)
	post_mat.set_shader_parameter("darkness", smoothstep(0.0, 1.0, darkness))
	post_mat.set_shader_parameter("deep", 1.0 if in_cave else 0.0)
	boat.light_boost = (1.0 + CAVE_LANTERN_BOOST * darkness * float(in_cave)) * lantern_dim  # just enough to see the walls
	# in the fog, only her reflection in the water shows the way (and the Shift does not work)
	in_fog = false
	var depth := 0.0
	for fb in fog_banks:
		if fb.holds(boat.pos):
			in_fog = true
		depth = maxf(depth, fb.depth_at(boat.pos))
	fog_depth = move_toward(fog_depth, depth, dt * 0.5)
	refl_guide.update(dt, boat.pos, route if in_fog else PackedVector3Array())
	guide.update(dt, boat.pos, PackedVector3Array() if in_fog else route, goal, darkness > 0.5, world == 1)


# =====================================================================
# THE CAVE (CaveMouth): fade to black, the boat is taken in or out
# =====================================================================
func _update_cave(dt: float) -> void:
	post_mat.set_shader_parameter("fade", cave_fade)
	if cave_busy or transitioning or scene_lock > 0.0:
		return
	for n in get_tree().get_nodes_in_group("cave_mouths"):
		var mouth := n as CaveMouth
		if mouth.into_cave == in_cave or not mouth.leads_from(boat.pos) or not mouth.exit:
			continue
		if mouth.opens_after != "" and not _is_done(mouth.opens_after):
			continue
		if mouth.needs_fragment != "" and not _has_fragment(mouth.needs_fragment):
			if t - last_exit_hint > EXIT_HINT_GAP:  # not without what we came for
				last_exit_hint = t
				rynka_queue.append("hint_cave_exit")
			continue
		_go_through(mouth)
		return


func _go_through(mouth: CaveMouth) -> void:
	cave_busy = true
	var tw := create_tween()
	tw.tween_property(self, "cave_fade", 1.0, CAVE_FADE)
	tw.tween_callback(func():
		in_cave = mouth.into_cave
		for n in get_tree().get_nodes_in_group("outside"):
			(n as Node3D).visible = not in_cave
		_show_cave(in_cave)
		var e := mouth.exit
		boat.place(e.global_position, e.global_rotation.y)
		camera.position = boat.pos + Vector3(0, 1.75, 0) + e.global_basis.z * 5.2
		look_s = boat.pos - e.global_basis.z * 9.0
		darkness = float(in_cave))
	tw.tween_interval(0.4)
	tw.tween_property(self, "cave_fade", 0.0, CAVE_FADE)
	tw.tween_callback(func(): cave_busy = false)


## The cave is only drawn while we are in it (it is far from the lake, out of sight anyway)
func _show_cave(on: bool) -> void:
	var cave := get_node_or_null("Cave") as Node3D
	if cave:
		cave.visible = on


func _has_fragment(memory_id: String) -> bool:
	for m in memories:
		if m.memory_id == memory_id:
			return m.state != MemoryPlace.State.WAITING
	return true


func _is_done(memory_id: String) -> bool:
	for m in memories:
		if m.memory_id == memory_id:
			return m.state == MemoryPlace.State.DONE
	return false


# =====================================================================
# RYNKA'S LEAPS: after a memory, her fox leaps a few times toward the next place
# =====================================================================
func _start_leaps() -> void:
	var dir := Vector3.ZERO
	for m in memories:
		if m.state != MemoryPlace.State.DONE:
			for p in m.guide_route(boat.pos):  # the first point of its way a little away from us...
				if Vector2(p.x - boat.pos.x, p.z - boat.pos.z).length() > 12.0:
					dir = _free_leap_dir(Vector3(p.x - boat.pos.x, 0, p.z - boat.pos.z).normalized())
					if dir != Vector3.ZERO:  # ...that she can leap toward over open water
						break
			break
	if dir == Vector3.ZERO:  # nowhere clear to leap: her guide shows the way anyway
		return
	leap_dir = dir
	leap_t = 0.0
	scene_lock = _leaps_length()
	scene_cam_time = LEAP_CAMERA_TIME
	# the camera glides from where it is now (behind the boat, or on the memory's scene)
	leap_cam_from = camera.position
	leap_look_from = look_s
	scene_cam_pos = camera.position
	scene_cam_look = look_s
	var side := Vector3(-leap_dir.z, 0, leap_dir.x)
	leap_cam_to = boat.pos - leap_dir * 3.5 + side * 3.0 + Vector3(0, 2.4, 0)
	leap_fox.opacity = 0.0
	leap_fox.position = boat.pos + leap_dir * 2.5
	leap_fox.face(boat.pos + leap_dir * 10.0)
	leap_fox.set_pitch(0.0)
	leap_fox.play("Idle")
	leap_phase = -1


## The way toward `want`, or a little to its side, where her leaps and the camera following
## them stay over open water (no shore, rock or wall in between); ZERO if there is none
func _free_leap_dir(want: Vector3) -> Vector3:
	var reach := 2.5 + LEAPS * LEAP_LENGTH + LEAP_ZIGZAG
	for turn in [0.0, 0.25, -0.25, 0.5, -0.5, 0.8, -0.8]:
		var d := want.rotated(Vector3.UP, turn)
		var side := Vector3(-d.z, 0, d.x)
		var ok := true
		var s := 0.0
		while ok and s <= reach:
			var fox := boat.pos + d * s
			var cam := boat.pos - d * 3.5 + side * 3.0 + d * s * 0.5  # where the camera drifts along
			ok = _camera_free(fox + side * LEAP_ZIGZAG) and _camera_free(fox - side * LEAP_ZIGZAG) and _camera_free(cam)
			s += 1.5
		if ok:
			return d
	return Vector3.ZERO


func _leaps_length() -> float:
	return LEAP_CAMERA_TIME + LEAPS * (LEAP_AIR + LEAP_TOUCH)


## Where leap `k` starts, to the side of her way: in the middle, then right, left, right...
func _zig(k: int) -> float:
	return 0.0 if k <= 0 else LEAP_ZIGZAG * (1.0 if k % 2 == 1 else -1.0)


## First the camera turns toward where she is going (she waits, looking that way).
## Then she bounds: leap after leap in one flowing rhythm, her paws only brushing the water
## between two arcs (a ripple each time), her nose following each arc. Her last leap goes
## down into the water, where she fades away.
func _update_leaps(dt: float) -> void:
	if leap_t < 0.0:
		return
	leap_t += dt
	var c := minf(leap_t / LEAP_CAMERA_TIME, 1.0)
	c = c * c * c * (c * (c * 6.0 - 15.0) + 10.0)  # smootherstep
	scene_cam_pos = leap_cam_from.lerp(leap_cam_to, c)
	var one := LEAP_AIR + LEAP_TOUCH
	var speed := LEAP_LENGTH / one  # she keeps the same pace all along
	var lt := leap_t - LEAP_CAMERA_TIME  # time since the leaps began
	scene_cam_pos += leap_dir * maxf(lt, 0.0) * speed * 0.5  # the camera drifts along with her
	var s := 2.5  # distance from the boat, along leap_dir
	var y := 0.0
	var pitch := 0.0
	var top_pitch := atan(4.0 * LEAP_HEIGHT / (speed * LEAP_AIR)) * LEAP_PITCH  # nose angle at take-off
	var fade := 1.0
	var side := Vector3(-leap_dir.z, 0, leap_dir.x)
	var lat := 0.0  # how far to the side of her way she is
	var heading := leap_dir  # where she looks
	if lt >= -LEAP_CROUCH and lt < 0.0:  # she crouches on the water, ready to spring
		leap_fox.jump_phase("crouch", LEAP_CROUCH)
	if lt >= 0.0:
		# zigzag: leap i goes from one side of her way to the other
		var li := mini(int(lt / one), LEAPS - 1)
		var lu := clampf((lt - li * one) / LEAP_AIR, 0.0, 1.0)
		var e := lu * lu * (3.0 - 2.0 * lu)
		lat = lerpf(_zig(li), _zig(li + 1), e)
		heading = (leap_dir * LEAP_LENGTH + side * (_zig(li + 1) - _zig(li))).normalized()
		if lu >= 1.0 and li < LEAPS - 1:  # paws on the water: she turns toward the next leap
			var k := (lt - li * one - LEAP_AIR) / LEAP_TOUCH
			var nxt := (leap_dir * LEAP_LENGTH + side * (_zig(li + 2) - _zig(li + 1))).normalized()
			heading = heading.slerp(nxt, k * k * (3.0 - 2.0 * k))
		if leap_phase < 0:
			leap_phase = 0
		s += lt * speed
		var i := mini(int(lt / one), LEAPS - 1)
		var tt := lt - i * one
		# her legs follow the arc: stretched out in the air, crouch and push on the water
		if tt < LEAP_AIR or i == LEAPS - 1:
			leap_fox.jump_phase("air", LEAP_AIR)
		else:
			leap_fox.jump_phase("ground", LEAP_TOUCH)
		if i != leap_phase and leap_phase < LEAPS:  # she just touched the water
			leap_phase = i
			add_ring(leap_fox.position.x, leap_fox.position.z, 1.0)
			leap_fox.splash(leap_fox.position, 0.35)
		if tt < LEAP_AIR or i == LEAPS - 1:  # in the air (the last arc goes on under the water)
			var u := tt / LEAP_AIR
			y = 4.0 * LEAP_HEIGHT * u * (1.0 - u)
			pitch = atan(4.0 * LEAP_HEIGHT * (1.0 - 2.0 * u) / (speed * LEAP_AIR)) * LEAP_PITCH
			if i == LEAPS - 1:  # the last one: nose first, down into the water
				y *= 1.0 + LEAP_DIVE * u
				pitch = atan(4.0 * LEAP_HEIGHT * (1.0 + LEAP_DIVE * u) * (1.0 - 2.0 * u) / (speed * LEAP_AIR)) * lerpf(LEAP_PITCH, 1.0, u)
				fade = 1.0 - smoothstep(0.95, 1.2, u)
				if u >= 1.0 and leap_fox.opacity > 0.0 and leap_phase == i:
					leap_phase = LEAPS  # one splash only
					add_ring(leap_fox.position.x, leap_fox.position.z, 1.4)
					leap_fox.splash(leap_fox.position)
		else:  # paws on the water: the nose swings from down to up, a slight dip
			var k := (tt - LEAP_AIR) / LEAP_TOUCH
			pitch = -top_pitch * cos(k * PI)
			y = -0.06 * sin(k * PI)
	leap_fox.position = boat.pos + leap_dir * s + side * lat + Vector3(0, y, 0)
	leap_fox.face(leap_fox.position + heading)
	leap_fox.set_pitch(pitch)
	var full := 1.0 if world == 1 else 0.85
	var total := _leaps_length()
	leap_fox.opacity = minf(leap_t * 1.5, 1.0) * full * fade
	var follow := leap_fox.position + Vector3(0, 0.6, 0)
	scene_cam_look = leap_look_from.lerp(follow, c) if c < 1.0 else scene_cam_look.lerp(follow, minf(1.0, dt * 5.0))
	if leap_t >= total:
		leap_t = -1.0
		leap_fox.opacity = 0.0


## The fragment is back at its place: the camera settles, the scene appears, its line plays
func _play_scene(m: MemoryPlace) -> void:
	if m.final:  # the last memory has its own staging, on the jetty
		music.memory_completed(m.memory_id)
		_start_final(m)
		return
	scene_lock = 9999.0  # held until its lines are said (_scene_talk)
	scene_cam_time = SCENE_CAMERA_TIME
	scene_cam_pos = m.scene_camera.global_position
	scene_cam_look = m.scene.global_position + Vector3(0, 0.9, 0)
	m.show_scene(3.0)
	var d := m.drop_point.global_position
	add_ring(d.x, d.z, 1.5)
	music.memory_completed(m.memory_id)
	for prop in props:  # the next way opens
		if prop is Gate and prop.opens_after == m.memory_id:
			prop.open()
	for n in get_tree().get_nodes_in_group("unlock_areas"):  # the next place appears
		if (n as UnlockArea).appears_after == m.memory_id:
			n.appear()
	for fb in fog_banks:  # the fog lifts
		if fb.lifts_after == m.memory_id:
			fb.lift()
	rynka_queue.erase(m.dialogue_found)  # too late for that one
	_scene_talk(m)


## The scene's line, then Rynka's about it, the camera still on the scene; then the way on
func _scene_talk(m: MemoryPlace) -> void:
	var start := t
	await _wait(SCENE_TALK_DELAY)
	await _say(m.dialogue_scene)  # at the bottom, with who says it
	await _wait(TALK_GAP)
	if m.reveals_colors:  # every memory gets its colours (her words open it), then the way on
		rynka_queue.append(m.dialogue_after)
		await _wait(maxf(0.0, SCENE_DURATION - (t - start)))
		scene_lock = 0.0
		reveal_pending = true
		return
	await _wait(maxf(REACTION_AFTER - TALK_GAP, SCENE_DURATION - (t - start)))  # the scene a little longer, in silence
	await _rynka_reacts(m.dialogue_after, HENDER_AFTER + m.memory_id)
	await _wait(TALK_GAP)
	_show_the_way(m)


## Out of the memory: a cut to Rynka, who reacts to what we saw (her line), then Hender answers
## (`reply`, if written). In the reflection she sits on the boat; on the surface only her
## reflection in the water shows, beside the boat.
func _rynka_reacts(key: String, reply := "") -> void:
	if key == "" or not dialogue.has_key(key):
		return
	var fwd := Vector3(-sin(boat.heading), 0, -cos(boat.heading))
	var right := Vector3(-fwd.z, 0, fwd.x)  # the boat's right side (local +x: her reflection's side)
	var up := Vector3.UP
	var pivot := Vector3(boat.pos.x, 0, boat.pos.z)
	var her: SpiritFlame
	var cam: Vector3
	var look: Vector3
	if world == 1:  # on her bench, seen from the side over the gunwale
		her = boat.rynka_flame
		var at := Vector3(her.global_position.x, 0.55, her.global_position.z)
		var s := right if _camera_free(at + right * 2.6) else -right
		cam = at + s * 2.4 + fwd * 0.9 + up * 0.8
		look = at + up * 0.3
	else:  # her reflection on the water: the camera low over the surface, looking down at it
		her = boat.rynka_reflection
		var at := Vector3(her.global_position.x, 0.0, her.global_position.z)
		look = at - up * 0.55  # her image is under the surface
		cam = at + right * REACTION_BACK + up * 1.6  # (if no side is open: from higher up)
		# from her side of the boat if the water is open there, else from ahead or behind it
		for d: Vector3 in [right, right.rotated(up, 0.6), right.rotated(up, -0.6), fwd, -fwd, right.rotated(up, 1.2), right.rotated(up, -1.2)]:
			var c := at + d * REACTION_BACK + up * 1.1
			if _camera_free(c) and _camera_free(at + d * REACTION_BACK * 0.5):
				cam = c
				break
	cam = _clear_view(pivot, cam)
	scene_cam_pos = cam
	scene_cam_look = look
	camera.position = cam  # a cut, not a glide: out of the memory at once
	look_s = look
	var push := create_tween().set_trans(Tween.TRANS_SINE)  # then the camera slowly comes closer
	push.tween_property(self, "scene_cam_pos", cam.lerp(look, 0.2), REACTION_AFTER + 4.0)
	await _wait(0.5)
	her.wag()
	add_ring(her.global_position.x, her.global_position.z, 0.8)
	await _say(key)
	push.kill()
	if dialogue.has_key(reply):
		await _wait(TALK_GAP * 0.5)
		await _focus_hender()  # he answers: the camera turns to him
		await _say(reply)


## The camera glides to Hender's flame on the boat (seen from the side, over the gunwale)
func _focus_hender() -> void:
	var him := boat.get_node("PlayerFlame") as Node3D
	var fwd := Vector3(-sin(boat.heading), 0, -cos(boat.heading))
	var right := Vector3(-fwd.z, 0, fwd.x)
	var at := Vector3(him.global_position.x, 0.5, him.global_position.z)
	var s := right if _camera_free(at + right * 2.6) else -right  # the same side as on her: no crossing over the boat
	var cam := _clear_view(Vector3(boat.pos.x, 0, boat.pos.z), at + s * 2.3 - fwd * 0.6 + Vector3.UP * 0.8)
	var look := at + Vector3.UP * 0.3
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(self, "scene_cam_pos", cam, HENDER_FOCUS)
	tw.tween_property(self, "scene_cam_look", look, HENDER_FOCUS)
	await tw.finished


## After memory `m`: out of its place first if it is closed in (exit_radius), then the camera
## shows the place that just opened, with her line, then her fox leaps that way
func _show_the_way(m: MemoryPlace) -> void:
	var nxt: MemoryPlace = null
	for n in memories:
		if n.state != MemoryPlace.State.DONE:
			nxt = n
			break
	if m.exit_radius > 0.0 and m.holds(boat.pos):
		scene_lock = 0.0  # back on the boat: she leads us out
		leaving = m
		while m.holds(boat.pos):
			await get_tree().process_frame
		leaving = null
		while not (scene_lock <= 0.0 and not transitioning and not cine_running and not cave_busy):
			await get_tree().process_frame
	if nxt and nxt.announce:
		await _showcase(nxt)
	scene_lock = 0.0
	if nxt:
		leap_pending = true


## The camera rises over the boat and looks at the place that just opened, while she speaks
func _showcase(nxt: MemoryPlace) -> void:
	var target := nxt.showcase_point()
	var flat := Vector3(target.x - boat.pos.x, 0, target.z - boat.pos.z)
	var dir := flat.normalized()
	var side := Vector3(-dir.z, 0, dir.x)
	var up := Vector3.UP
	var back := minf(SHOWCASE_BACK, flat.length() * 0.6)
	var above := boat.pos - dir * 6.0 + up * SHOWCASE_HEIGHT * 0.7
	var view := target - dir * back + up * SHOWCASE_HEIGHT
	await _cinematic([
		{cam = above, look = target + up * 2.0, move = 2.5, hold = 0.2},
		{cam = view, look = target + up * 2.0, pan = view + side * 6.0, key = UNLOCK_TALK + nxt.memory_id},
		{cam = above, look = target + up * 2.0, move = 3.0, hold = 0.0},
	])


# =====================================================================
# THE COLOUR REVEAL: after the fog, the camera visits every memory and the spirits
# in their scenes get their true colours back (teal and pink), each with its line
# =====================================================================
func _start_reveal() -> void:
	reveal_stops.clear()
	var revealer: MemoryPlace = null
	for m in memories:
		if m.state == MemoryPlace.State.DONE:
			reveal_stops.append(m)
			if m.reveals_colors:
				revealer = m
	reveal_mem = revealer
	if reveal_stops.is_empty():
		leap_pending = true
		return
	# first her words, still on the scene that was just found (the reveal)
	if revealer and rynka_queue.has(revealer.dialogue_after):
		rynka_queue.erase(revealer.dialogue_after)
		dialogue.play(revealer.dialogue_after)
	reveal_t = -REVEAL_INTRO
	reveal_done = -1
	reveal_from = scene_cam_pos
	reveal_look_from = scene_cam_look
	scene_cam_time = REVEAL_MOVE
	scene_lock = REVEAL_INTRO + reveal_stops.size() * (REVEAL_MOVE + REVEAL_STOP) + 0.5


func _update_reveal(dt: float) -> void:
	if reveal_t < -REVEAL_INTRO:
		return
	reveal_t += dt
	if reveal_t < 0.0:
		return
	var one := REVEAL_MOVE + REVEAL_STOP
	var i := int(reveal_t / one)
	if i >= reveal_stops.size():  # on to the last place: the camera shows it, she shows the way
		reveal_t = -INF
		if reveal_mem:
			_show_the_way(reveal_mem)
		else:
			scene_lock = 0.0
			leap_pending = true
		return
	var m := reveal_stops[i]
	var from := reveal_from if i == 0 else reveal_stops[i - 1].scene_camera.global_position
	var look_from := reveal_look_from if i == 0 else reveal_stops[i - 1].scene.global_position + Vector3(0, 0.9, 0)
	var k := clampf((reveal_t - i * one) / REVEAL_MOVE, 0.0, 1.0)
	k = k * k * k * (k * (k * 6.0 - 15.0) + 10.0)  # smootherstep
	scene_cam_pos = from.lerp(m.scene_camera.global_position, k)
	scene_cam_look = look_from.lerp(m.scene.global_position + Vector3(0, 0.9, 0), k)
	if k >= 1.0 and reveal_done < i:  # arrived: the colours come back
		reveal_done = i
		m.scene.visible = true
		m.reveal_colors()
		var d := m.scene.global_position
		add_ring(d.x, d.z, 1.6)
		var key := "reveal_" + m.memory_id
		if dialogue.has_key(key):
			dialogue.play(key)


# =====================================================================
# THE LAST MEMORY AND THE TWO ENDINGS
# =====================================================================
## At the end of the jetty: a fade to black, and we are on the jetty itself (no more boat),
## in the reflection, the two flames sitting side by side (the last memory's "Scene").
## They talk while the camera moves between the memory's "Shot" markers, then the question.
func _start_final(m: MemoryPlace) -> void:
	final_mem = m
	scene_lock = INF  # the boat and the Shift wait; the camera is ours
	final_shots.clear()
	for c in m.get_children():
		if c is Marker3D and c.name.begins_with("Shot"):
			final_shots.append(c)
	var tw := create_tween()
	tw.tween_property(self, "cave_fade", 1.0, FINAL_FADE)
	tw.tween_callback(func():
		if world == 0:  # straight into the reflection, without the flip
			world = 1
			w = 1.0
			_set_world(true)
			music.set_mirror(true)
		boat.visible = false
		hint.visible = false
		var passages := get_node_or_null(FINAL_HIDE) as Node3D  # the last passages: not in the picture
		if passages:
			passages.visible = false
		for other in memories:  # the first memory's silhouettes sit on this jetty too: not now
			if other != m and other.scene.global_position.distance_to(m.scene.global_position) < 5.0:
				other.scene.visible = false
		lantern_dim = 0.0
		boat.set_lantern(false)
		m.scene.visible = true
		m.scene.scale = Vector3.ONE
		m.reveal_colors()
		_cut_to_shot(0))
	tw.tween_interval(0.8)
	tw.tween_property(self, "cave_fade", 0.0, FINAL_FADE * 1.5)
	tw.tween_callback(func():
		final_talk = FINAL_TALK.duplicate()
		dialogue.play(final_talk[0]))


## A new camera shot (a cut, not a glide), from one of the last memory's Shot markers
func _cut_to_shot(i: int) -> void:
	final_shot_t = 0.0
	if final_shots.is_empty():
		scene_cam_pos = final_mem.scene_camera.global_position
		scene_cam_look = final_mem.scene.global_position + Vector3(0, 0.9, 0)
	else:
		final_shot_i = i % final_shots.size()
		var s := final_shots[final_shot_i]
		scene_cam_pos = s.global_position
		scene_cam_look = s.global_position - s.global_basis.z * 5.0
	scene_blend = 1.0
	camera.position = scene_cam_pos
	look_s = scene_cam_look


func _update_final(dt: float) -> void:
	if final_talk.is_empty():
		return
	final_shot_t += dt
	if final_shot_t >= FINAL_SHOT_TIME:
		_cut_to_shot(final_shot_i + 1)


func _on_answered(key: String, index: int) -> void:
	if key == "rynka_last_question":
		final_answer = index


func _on_dialogue_finished(key: String) -> void:
	if key == TEASER_LINE:  # the very end: the alarm fades, then the game closes
		if alarm:
			alarm.stop_ringing(TEASER_QUIT)
		get_tree().create_timer(TEASER_QUIT + 0.5).timeout.connect(get_tree().quit)
		return
	if final_talk.is_empty() or key != final_talk[0]:
		return
	final_talk.pop_front()
	if not final_talk.is_empty():
		dialogue.play(final_talk[0])
	elif final_answer == 0:
		_ending_yes()
	else:
		_ending_explore()


## "Yes": the camera pulls back, higher and higher over the whole lake; the two flames rise
## together; dawn comes up; the credits
func _ending_yes() -> void:
	ending = "yes"
	scene_cam_time = SCENE_CAMERA_TIME
	var spot := final_mem.scene.global_position
	var to_lake := Vector3(-spot.x, 0, -spot.z).normalized()  # toward the middle of the lake
	var cam := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	cam.tween_property(self, "scene_cam_pos", spot - to_lake * 6.0 + Vector3(0, 3.0, 0), 3.0)
	cam.tween_property(self, "scene_cam_pos", spot - to_lake * 40.0 + Vector3(0, 45.0, 0), ENDING_PULL)
	var look := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	look.tween_property(self, "scene_cam_look", spot + Vector3(0, 1.0, 0), 3.0)
	look.tween_property(self, "scene_cam_look", spot + to_lake * 25.0 + Vector3(0, 4.0, 0), ENDING_PULL)
	var k := 0
	for f in final_mem.scene.get_children():
		if f is Node3D:
			var rise := create_tween()
			rise.tween_interval(2.5 + k * 0.7)  # she goes first, he follows
			rise.tween_property(f, "global_position", spot + to_lake * 14.0 + Vector3((k - 0.5) * 0.8, 9.0, 0), ENDING_RISE).set_trans(Tween.TRANS_SINE)
			k += 1
	create_tween().tween_property(self, "dawn", 1.0, DAWN_TIME).set_trans(Tween.TRANS_SINE)
	get_tree().create_timer(CREDITS_AFTER).timeout.connect(_show_credits)


## "Not yet" (exploration): back on the boat, she is with us, the night goes on and the lake is ours
func _ending_explore() -> void:
	ending = "explore"
	var tw := create_tween()
	tw.tween_property(self, "cave_fade", 1.0, FINAL_FADE)
	tw.tween_callback(func():
		final_mem.scene.visible = false
		boat.visible = true
		hint.visible = true
		boat.set_lantern(true)
		lantern_dim = 1.0
		scene_lock = 0.0
		scene_blend = 0.0
		camera.position = boat.pos + Vector3(0, 1.75, 0) + Vector3(sin(boat.heading), 0, cos(boat.heading)) * 5.2
		_show_caption("exploration"))
	tw.tween_interval(0.5)
	tw.tween_property(self, "cave_fade", 0.0, FINAL_FADE * 1.5)


func _show_credits() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.55)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(shade)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 14)
	layer.add_child(box)
	if ResourceLoader.exists(ENDING_IMAGE):
		var img := TextureRect.new()
		img.texture = load(ENDING_IMAGE)
		img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		img.custom_minimum_size = Vector2(0, 360)
		box.add_child(img)
	var text: Array = dialogue.lines.get("credits", {}).get("lines", ["Two Shores"])
	for i in text.size():
		var l := Label.new()
		l.text = text[i]
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", 40 if i == 0 else 22)
		l.add_theme_color_override("font_color", Color("#f3e9f2"))
		box.add_child(l)
	box.modulate.a = 0.0
	shade.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(shade, "modulate:a", 1.0, 3.0)
	tw.parallel().tween_property(box, "modulate:a", 1.0, 4.0)
	# after the credits: all goes black... an alarm clock rings, and Rynka speaks (a teaser)
	tw.tween_interval(CREDITS_HOLD)
	tw.tween_property(box, "modulate:a", 0.0, 3.0)
	tw.parallel().tween_property(shade, "color", Color.BLACK, 3.0)
	tw.tween_interval(1.5)
	tw.tween_callback(func():
		alarm = AlarmSound.new()
		add_child(alarm)
		alarm.ring(TEASER_ALARM_FADE)
		var talk := func():
			dialogue.layer = layer.layer + 1  # above the black
			dialogue.set_underwater(false)
			dialogue.play(TEASER_LINE)
		get_tree().create_timer(TEASER_ALARM_FADE + 1.0).timeout.connect(talk))


# =====================================================================
# CINEMATICS: the camera leaves the boat, goes from shot to shot while Rynka speaks
# =====================================================================
## Each shot: {cam, look} where the camera goes, and optionally: key (a line, waited for),
## pan (where the camera drifts to while the line plays), move (s to get there),
## hold (s after the line), call (a Callable, once there). The boat waits meanwhile.
func _cinematic(shots: Array) -> void:
	cine_running = true
	scene_lock = 9999.0
	scene_cam_time = CINE_BLEND
	for i in shots.size():
		var s: Dictionary = shots[i]
		if i == 0 and scene_blend < 0.01:  # from the boat: the camera blends over
			scene_cam_pos = s.cam
			scene_cam_look = s.look
			await _wait(CINE_BLEND)
		else:  # from wherever the camera is: it glides
			var move: float = s.get("move", CINE_MOVE)
			var tw := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			tw.tween_property(self, "scene_cam_pos", s.cam, move)
			tw.tween_property(self, "scene_cam_look", s.look, move)
			await tw.finished
		if s.has("call"):
			(s.call as Callable).call()
		var pan: Tween = null
		if s.has("pan"):
			pan = create_tween().set_trans(Tween.TRANS_SINE)
			pan.tween_property(self, "scene_cam_pos", s.pan, s.get("pan_time", 9.0))
		var keys: Array = s.key if s.get("key") is Array else [s.get("key", "")]
		for i_key in keys.size():  # several moments on one shot (a reply...), a short gap between
			if i_key > 0 and dialogue.has_key(keys[i_key]):
				await _wait(TALK_GAP)
			await _say(keys[i_key])
		await _wait(s.get("hold", CINE_PAUSE))
		if pan:
			pan.kill()
	scene_cam_time = CINE_BLEND
	scene_lock = 0.0
	cine_running = false


## Plays a moment of dialogue and waits until it is over (nothing if the key is missing).
## `voices`: who can speak beside their flame (see DialogueBox.play)
func _say(key: String, voices := {}) -> void:
	if key == "" or not dialogue.has_key(key):
		return
	dialogue.play(key, voices)
	while dialogue.current_key == key:
		await get_tree().process_frame



func _wait(seconds: float) -> void:
	if seconds > 0.0:
		await get_tree().create_timer(seconds).timeout


## The first time in the reflection: the camera turns to the boat, Rynka's flame appears
## on it, she introduces herself, then shows the lake and the way to the first memory
func _intro() -> void:
	var fwd := Vector3(-sin(boat.heading), 0, -cos(boat.heading))
	var side := Vector3(-fwd.z, 0, fwd.x)
	var up := Vector3.UP
	var her := boat.rynka_flame
	var at := Vector3(her.global_position.x, 0.6, her.global_position.z)
	var him := boat.get_node("PlayerFlame") as Node3D
	var me := Vector3(him.global_position.x, 0.55, him.global_position.z)
	var goal := memories[0].fragment.global_position if not memories.is_empty() else boat.pos + fwd * 30.0
	var to_goal := Vector3(goal.x - boat.pos.x, 0, goal.z - boat.pos.z).normalized()
	var appear := func():
		her.visible = true
		her.scale = rynka_base_scale * 0.02
		create_tween().tween_property(her, "scale", rynka_base_scale, 2.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		add_ring(at.x, at.z, 1.3)
		her.wag()
	var shots: Array = [
		{cam = boat.pos + fwd * 5.0 + side * 1.6 + up * 1.4, look = boat.pos + up * 0.7, call = appear, hold = 0.6},
		# from the side, over the gunwale (the prow would hide her from the front)
		{cam = at + side * 2.6 + fwd * 0.8 + up * 1.1, look = at + up * 0.3, move = 2.5, key = INTRO_TALK[0], hold = TALK_GAP * 0.5},
		# he answers: the camera turns to him
		{cam = me + side * 2.4 - fwd * 0.5 + up * 1.0, look = me + up * 0.3, move = 1.6, key = HENDER_INTRO, hold = TALK_GAP * 0.5},
		{cam = at - side * 2.3 + fwd * 0.4 + up * 1.0, look = at + up * 0.3, move = 3.0, key = INTRO_TALK[1], hold = TALK_GAP},
		# behind the boat, the lake ahead and the way to the first memory
		{cam = boat.pos - to_goal * 7.0 + Vector3(-to_goal.z, 0, to_goal.x) * 1.5 + up * 3.2, look = goal + up * 1.0, move = 3.5,
				pan = boat.pos - to_goal * 5.0 + up * 3.6, key = INTRO_TALK[2]},
	]
	var pivot := Vector3(boat.pos.x, 0, boat.pos.z)
	for s in shots:  # wherever the boat is, the camera stays over open water
		s.cam = _clear_view(pivot, s.cam)
		if s.has("pan"):
			s.pan = _clear_view(pivot, s.pan)
	await _cinematic(shots)


## F held: aim the cast (only when nothing else is going on); F with the line out: reel in
func _toggle_fishing() -> void:
	if not fishing.line_out() and (transitioning or scene_lock > 0.0 or cave_busy or in_fog or cine_running or leap_t >= 0.0):
		return
	if not fishing.line_out() and first_cast:
		_show_caption("let go of F to cast")  # how it works, once
	fishing.press(world == 1, in_cave)


## The float landed: the first time, how a fish is caught
func _on_float_landed() -> void:
	if first_cast:
		first_cast = false
		_show_caption("when it bites: Shift")


## The mouse turns the view: its pointer is hidden while playing, shown to pick an answer
func _update_mouse() -> void:
	if shot_mode:
		return
	var want := Input.MOUSE_MODE_VISIBLE if dialogue.is_asking() else Input.MOUSE_MODE_CONFINED_HIDDEN
	if Input.mouse_mode != want:
		Input.mouse_mode = want


## A fish came through the mirror: its name and how many are found; her line the first time
func _on_fish_caught(fish: Dictionary, first: bool, count: int, total: int) -> void:
	_show_caption("%s      %d / %d" % [fish.get("name", "?"), count, total])
	if first and dialogue.has_key(FISH_FIRST + fish.id):
		rynka_queue.append(FISH_FIRST + fish.id)
	if first and count == total:
		rynka_queue.append(FISH_ALL)


## Before the first Shift: her reflection stirs in the water beside the boat and she calls him.
## From her second call on, the hint (press Shift) follows. The boat stays free meanwhile.
func _rynka_calls() -> void:
	calls += 1
	var r := boat.rynka_reflection
	r.wag()
	add_ring(r.global_position.x, r.global_position.z, 1.0)
	var stir := create_tween().set_trans(Tween.TRANS_SINE)
	stir.tween_property(r, "scale", rynka_refl_scale * 1.35, 0.6)
	stir.tween_property(r, "scale", rynka_refl_scale, 1.4)
	await _say(RYNKA_CALL)
	if calls == 1:  # the first time, he answers (or wonders)
		await _wait(TALK_GAP)
		if not met_rynka and not transitioning:
			await _say(HENDER_HEARS)
	if calls < 2:
		return
	await _wait(0.6)
	if not met_rynka and not transitioning and not dialogue.is_playing():
		dialogue.play(FIRST_SHIFT_HINT)


## A quiet place found: a short look at it from above the water, her line, back to the boat.
## A child Marker3D "View" on the BonusSpot sets where the camera looks from.
func _bonus_cinematic(spot: BonusSpot) -> void:
	var c := spot.global_position
	var view := spot.get_node_or_null("View") as Node3D
	var cam: Vector3
	if view:
		cam = view.global_position
	else:  # between the boat and the place, a little up and to the side
		var to := Vector3(c.x - boat.pos.x, 0, c.z - boat.pos.z)
		var side := Vector3(-to.z, 0, to.x).normalized()
		cam = boat.pos.lerp(c, 0.3) + side * 3.0 + Vector3.UP * BONUS_VIEW_HEIGHT
	var drift := c + (cam - c).rotated(Vector3.UP, 0.35)  # the camera turns slowly around it
	drift.y = cam.y - 1.0
	await _cinematic([{cam = cam, look = c + Vector3.UP, pan = drift, key = spot.dialogue_key, hold = 1.5}])


# =====================================================================
# CAMERA AND TEXT
# =====================================================================
func _update_camera(dt: float, dip: float) -> void:
	var vp := get_viewport().get_visible_rect().size
	var mp := get_viewport().get_mouse_position()
	var mouse := Vector2(mp.x / vp.x * 2.0 - 1.0, mp.y / vp.y * 2.0 - 1.0).clamp(Vector2(-1, -1), Vector2(1, 1))
	if shot_mode:
		mouse = Vector2.ZERO
	if transitioning or scene_lock > 0.0:
		mouse = mouse_s  # the view holds still while we cross or watch a memory
	mouse_s += (mouse - mouse_s) * minf(1.0, dt * 2.0)
	# boat frame, tilted by the flip
	var boat_basis := Basis.from_euler(Vector3(0, boat.heading, roll_at()))
	var pivot := Vector3(boat.pos.x, 0, boat.pos.z)
	var target := pivot + boat_basis * Vector3(mouse_s.x * 0.8, 1.75 + sin(t * 0.8) * 0.03 + mouse_s.y * 0.25, 5.2 - dip * 1.2)
	target.y = maxf(target.y, 0.06)
	target = _clear_view(pivot, target)
	var look := pivot + boat_basis * Vector3(mouse_s.x * 4.0, 1.6 - mouse_s.y * 1.6 - dip * 1.5, -9.0)
	var up := boat_basis * Vector3.UP
	# during a spectral scene, the camera settles on the scene, then comes back
	scene_blend = move_toward(scene_blend, float(scene_lock > 0.0), dt / scene_cam_time)
	if scene_blend > 0.001:
		var b := scene_blend
		var k := b * b * b * (b * (b * 6.0 - 15.0) + 10.0)  # smootherstep: no jolt at either end
		target = target.lerp(scene_cam_pos, k)
		look = look.lerp(scene_cam_look, k)
		up = up.lerp(Vector3.UP, k)
	if transitioning:
		camera.position = target
		look_s = look
	else:
		camera.position = camera.position.lerp(target, minf(1.0, dt * 2.2))
		if scene_blend < 0.001:  # the lag must not cut through a corner either
			camera.position = _clear_view(pivot + Vector3(0, camera.position.y, 0), camera.position)
		look_s = look_s.lerp(look, minf(1.0, dt * 3.0))
	camera.look_at(look_s, up)
	camera.fov = 55.0 + dip * 10.0


## The camera stays over open water: if a shore, a cave wall or an obstacle stands between
## the boat and the camera, the camera comes closer to the boat (never inside things)
func _clear_view(pivot: Vector3, target: Vector3) -> Vector3:
	if _camera_free(target):
		return target
	var lo := 0.0  # the boat's own spot is free
	var hi := 1.0
	for i in 7:  # halve the gap until the last free point is found
		var mid := (lo + hi) * 0.5
		if _camera_free(pivot.lerp(target, mid)):
			lo = mid
		else:
			hi = mid
	var p := pivot.lerp(target, lo)
	return Vector3(p.x, target.y, p.z)


func _camera_free(p: Vector3) -> bool:
	if boat.waterways.is_empty():
		return true
	for o in [Vector2.ZERO, Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		var q := p + Vector3(o.x, 0, o.y) * CAMERA_CLEARANCE
		var on_water := false
		for ww in boat.waterways:
			if ww.is_visible_in_tree() and ww.contains(q):
				on_water = true
				break
		if not on_water:
			return false
	for ob in boat.obstacles:
		if ob.blocks(p, CAMERA_CLEARANCE * 0.5):
			return false
	return true


func _show_caption(text: String) -> void:
	caption.text = text
	var tw := create_tween()
	tw.tween_property(caption, "modulate:a", 0.9, 1.2)
	tw.tween_interval(2.2)
	tw.tween_property(caption, "modulate:a", 0.0, 1.6)


# =====================================================================
# SCREENSHOT MODE (tests): godot -- --shot=/path/to/folder
# =====================================================================
## --move: the boat sails forward on its own; --noshift: timed captures without a Shift;
## --jetty: start near a memory (the first, or --memory=N); --loop: play that memory by itself;
## --at=x,z,look_x,look_z: start anywhere; --open: all gates open
func _check_screenshot_mode() -> void:
	var args := OS.get_cmdline_user_args()
	if Array(args).any(func(a: String): return a not in ["--intro", "--title", "--start", "--move"] and not a.begins_with("--shot=")):
		met_rynka = true  # tests of a place: she is already there, no introduction
		boat.rynka_flame.visible = true
	boat.test_forward = "--move" in args
	if "--talk" in args:  # Rynka speaks every 2 s
		met_rynka = true
		rynka_talk.min_gap = 2.0
		rynka_talk.max_gap = 2.0
		rynka_talk._gap = 2.0
	if "--open" in args:
		for g in get_tree().get_nodes_in_group("lake_props"):
			if g is Gate:
				g.open()
	for a in args:
		if a.begins_with("--memory="):
			test_memory = clampi(int(a.substr(9)), 0, memories.size() - 1)
		if a.begins_with("--at="):
			var v := a.substr(5).split_floats(",")
			_place_boat(Vector3(v[0], 0, v[1]), Vector3(v[2], 0, v[3]))
	if "--open" in args:  # the memories before the tested one count as done
		for i in test_memory:
			memories[i].state = MemoryPlace.State.DONE
			if memories[i].hangs_on_boat:
				boat.set_lantern(true)
			for n in get_tree().get_nodes_in_group("unlock_areas"):
				if n.appears_after == memories[i].memory_id:
					n.appear()
	if "--cave" in args:  # straight into the cave
		for n in get_tree().get_nodes_in_group("cave_mouths"):
			if n.into_cave:
				_go_through(n)
	if "--jetty" in args and not memories.is_empty():
		var m := memories[test_memory]
		var f := m.fragment.global_position
		var d := m.drop_point.global_position
		var side := Vector3(-(d - f).z, 0, (d - f).x).normalized()
		_place_boat(f + side * 7.0, f.lerp(d, 0.7))
	for a in args:
		if a.begins_with("--shot="):
			shot_mode = true
			_run_shots(a.substr(7))


func _place_boat(pos: Vector3, target: Vector3) -> void:
	var to_target := Vector3(target.x - pos.x, 0, target.z - pos.z).normalized()
	boat.place(pos, atan2(-to_target.x, -to_target.z))
	camera.position = boat.pos + Vector3(0, 1.75, 0) - to_target * 5.2


func _run_shots(dir: String) -> void:
	var args := OS.get_cmdline_user_args()
	if "--title" in args:  # the title, before it fades
		await get_tree().create_timer(2.0).timeout
		await _save_shot(dir + "/title.png")
		get_tree().quit()
		return
	await get_tree().create_timer(4.0).timeout
	await _save_shot(dir + "/g1.png")
	if "--loop" in args:
		await _run_loop_shots(dir)
		return
	if "--intro" in args:  # the first Shift and her introduction
		await get_tree().create_timer(5.0).timeout
		await _save_shot(dir + "/i0_prompt.png")
		start_shift()
		for k in 16:
			await get_tree().create_timer(3.5).timeout
			await _save_shot(dir + "/i%d.png" % (k + 1))
		get_tree().quit()
		return
	if "--fish" in args:  # the fishing game: cast, wait for the bite, Shift, the catch
		fishing.has_rod = true
		await get_tree().create_timer(1.0).timeout
		_toggle_fishing()  # F held: aiming
		await get_tree().create_timer(1.1).timeout
		await _save_shot(dir + "/f0_aim.png")
		fishing.release()  # let go
		await get_tree().create_timer(0.35).timeout
		await _save_shot(dir + "/f0_cast_air.png")
		await get_tree().create_timer(1.0).timeout
		await _save_shot(dir + "/f0_landed.png")
		var waited := 0.0
		var approach_shot := false
		while fishing.state != Fishing.State.BITE and waited < 25.0:
			await get_tree().process_frame
			waited += get_process_delta_time()
			if not approach_shot and fishing.state == Fishing.State.WAIT and fishing._timer < 1.0:
				approach_shot = true
				await _save_shot(dir + "/f1_approach.png")
		print("fishing: ", fishing._fish.get("id", "none"), " bites after ", waited)
		await _save_shot(dir + "/f2_bite.png")
		await get_tree().create_timer(0.3).timeout
		start_shift()
		while transitioning:
			await get_tree().process_frame
		for k in 4:
			await get_tree().create_timer(0.25).timeout
			await _save_shot(dir + "/f3_catch%d.png" % k)
		await get_tree().create_timer(1.5).timeout
		await _save_shot(dir + "/f4_card.png")
		print("fishing: caught ", fishing.caught_ids)
		# once more, then reel in before a bite
		_toggle_fishing()
		await get_tree().create_timer(0.6).timeout
		fishing.release()
		await get_tree().create_timer(1.5).timeout
		_toggle_fishing()  # F with the line out: reel in
		await get_tree().create_timer(0.4).timeout
		await _save_shot(dir + "/f5_reel.png")
		get_tree().quit()
		return
	if "--start" in args:  # the start, no Shift: she calls from under the water
		for k in 18:
			await get_tree().create_timer(1.5).timeout
			await _save_shot(dir + "/s%d.png" % k)
		get_tree().quit()
		return
	if "--noshift" in args:
		for k in (14 if "--long" in args else 5):
			await get_tree().create_timer(1.0).timeout
			await _save_shot(dir + "/g_n%d.png" % k)
		get_tree().quit()
		return
	start_shift()
	for k in [0.25, 0.45, 0.62, 0.8]:
		while p < k and transitioning:
			await get_tree().process_frame
		await _save_shot(dir + "/g_t%d.png" % int(k * 100))
	while transitioning:
		await get_tree().process_frame
	await get_tree().create_timer(0.7).timeout
	await _save_shot(dir + "/g_after.png")
	await get_tree().create_timer(1.3).timeout
	await _save_shot(dir + "/g2.png")
	if "--talk" in args:  # wait for a question, answer it
		for k in 3:
			await get_tree().create_timer(3.0).timeout
			await _save_shot(dir + "/g3_%d.png" % k)
		dialogue._answer(0) if not dialogue._choices.is_empty() else null
		await get_tree().create_timer(1.5).timeout
		await _save_shot(dir + "/g4_answered.png")
	get_tree().quit()


## Plays one memory by itself: go to the fragment's side, pick it up, Shift, drop it
func _run_loop_shots(dir: String) -> void:
	var m := memories[test_memory]
	if not m.has_fragment():  # the fog, the last day: just go there
		await get_tree().create_timer(2.0).timeout
		await _save_shot(dir + "/l1_before.png")
		boat.place(m.drop_point.global_position + Vector3(0, 0, 2.0), boat.heading)
		await _loop_after_scene(dir, m)
		return
	if m.fragment_in_reflection:
		start_shift()
	while transitioning:
		await get_tree().process_frame
	await get_tree().create_timer(2.5).timeout
	await _save_shot(dir + "/l1_fragment_side.png")
	boat.place(m.fragment.global_position, boat.heading)
	await get_tree().create_timer(2.0).timeout
	await _save_shot(dir + "/l2_picked.png")
	start_shift()
	while transitioning:
		await get_tree().process_frame
	await get_tree().create_timer(1.0).timeout
	await _save_shot(dir + "/l3_drop_cue.png")
	boat.place(m.drop_point.global_position, boat.heading)
	await _loop_after_scene(dir, m)


func _loop_after_scene(dir: String, m: MemoryPlace) -> void:
	await get_tree().create_timer(3.0).timeout
	await _save_shot(dir + "/l4_scene.png")
	await get_tree().create_timer(3.0).timeout
	await _save_shot(dir + "/l5_scene.png")
	await get_tree().create_timer(6.0).timeout
	await _save_shot(dir + "/l6_after.png")
	if m.final:  # the last question: answer "Yes", watch the ending
		var waited := 0.0
		while dialogue._choices.is_empty() and waited < 150.0:
			await get_tree().create_timer(0.5).timeout
			waited += 0.5
		await _save_shot(dir + "/l7_question.png")
		dialogue._answer(1 if "--explore" in OS.get_cmdline_user_args() else 0)
		for k in 3:
			await get_tree().create_timer(5.0).timeout
			await _save_shot(dir + "/l%d_ending.png" % (8 + k))
		if ending == "yes":  # the teaser after the credits
			await get_tree().create_timer(22.0).timeout
			await _save_shot(dir + "/l11_teaser.png")
			await get_tree().create_timer(20.0).timeout  # the game closes itself after her line
			print("teaser: the game did not close by itself")
		get_tree().quit()
		return
	var k := 0
	var exit_done := false
	while leap_t < 0.0 and k < 40:  # the colour reveal, if any, the new place, then Rynka's leaps
		await get_tree().create_timer(3.0).timeout
		if reveal_t > -INF:
			await _save_shot(dir + "/l_reveal%d.png" % k)
		elif cine_running:
			await _save_shot(dir + "/l_show%d.png" % k)
		elif scene_lock > 0.0:  # the scene, then Rynka reacting
			print("shot l_react%d: world %d, line %s" % [k, world, dialogue.current_key])
			await _save_shot(dir + "/l_react%d.png" % k)
		if leaving and not exit_done:  # closed in (the maze): sail out along her way
			exit_done = true
			await _save_shot(dir + "/l_leaving.png")
			var out := leaving.exit_route()
			boat.place(out[out.size() - 1], boat.heading)
		k += 1
	if leap_t >= 0.0:
		for j in 4:
			await get_tree().create_timer(0.8 if j == 0 else 0.9).timeout
			await _save_shot(dir + "/l%d_leaps.png" % (7 + j))
	get_tree().quit()


func _save_shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("screenshot: ", path)
