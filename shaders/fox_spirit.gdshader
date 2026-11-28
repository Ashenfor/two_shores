shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled, fog_disabled;
// Rynka's fox spirit: a see-through body of light, brighter on its outline,
// with a slow shimmer running up through it.

uniform vec3 color : source_color = vec3(1.0, 0.44, 0.78);
uniform float opacity = 1.0;
uniform float rim_power = 2.0;

void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), rim_power);
	float shimmer = 0.8 + 0.2 * sin(TIME * 2.6 + VERTEX.y * 5.0 + VERTEX.x * 3.0);
	ALBEDO = color * (0.6 + rim * 3.0) * shimmer * opacity;  // bright: she must read in the dark
	ALPHA = opacity;
}
