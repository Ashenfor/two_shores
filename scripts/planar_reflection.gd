class_name PlanarReflection
extends Node
## Planar reflection: a mirror camera (below the water) renders the scene into a texture,
## which the water shader reads with some distortion. The water plane is at y = 0.

@export var main_camera: Camera3D
@export var resolution_scale := 0.6
## Render layer of the water (excluded from the mirror camera so it does not reflect itself)
@export var water_layer := 2

var viewport: SubViewport
var cam: Camera3D

func _ready() -> void:
	process_priority = 100  # after the main camera has been updated
	viewport = SubViewport.new()
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.use_hdr_2d = true  # keeps values > 1 so the bloom also works on reflections
	viewport.msaa_3d = Viewport.MSAA_DISABLED
	add_child(viewport)
	viewport.world_3d = get_viewport().world_3d
	cam = Camera3D.new()
	cam.cull_mask = 0xFFFFF & ~(1 << (water_layer - 1))
	viewport.add_child(cam)

func get_texture() -> ViewportTexture:
	return viewport.get_texture()

## Environment for the mirror camera only: no tonemapping or glow (applied once, on screen)
func set_environment(env: Environment) -> void:
	cam.environment = env

func _process(_dt: float) -> void:
	if main_camera == null:
		return
	var vp := get_viewport().get_visible_rect().size
	var s := Vector2i(maxi(int(vp.x * resolution_scale), 16), maxi(int(vp.y * resolution_scale), 16))
	if viewport.size != s:
		viewport.size = s
	cam.fov = main_camera.fov
	cam.near = main_camera.near
	cam.far = main_camera.far
	var t := main_camera.global_transform
	var m := func(v: Vector3) -> Vector3: return Vector3(v.x, -v.y, v.z)
	# Mirror across the y=0 plane. The X axis is flipped to keep a right-handed basis:
	# the image is therefore flipped horizontally, which the water shader compensates for.
	var b := Basis(-m.call(t.basis.x), m.call(t.basis.y), m.call(t.basis.z))
	cam.global_transform = Transform3D(b, m.call(t.origin))
