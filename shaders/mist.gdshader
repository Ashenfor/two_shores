shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;
#include "res://shaders/noise.gdshaderinc"

uniform vec3 mist_color : source_color = vec3(0.36, 0.29, 0.54);
uniform float opacity = 0.35;
uniform float seed = 0.0;
varying vec3 world_pos;

void vertex() { world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	float t = TIME;
	vec2 p = world_pos.xz * 0.045 + vec2(t * 0.012 + seed, t * 0.006);
	float n = fbm(p + fbm(p * 1.7 - t * 0.01));
	float a = smoothstep(0.38, 0.85, n);
	float dist = distance(INV_VIEW_MATRIX[3].xz, world_pos.xz);
	a *= smoothstep(1.5, 9.0, dist) * (1.0 - smoothstep(70.0, 140.0, dist));
	ALBEDO = mist_color * (0.8 + n * 0.6);
	ALPHA = a * opacity;
}
