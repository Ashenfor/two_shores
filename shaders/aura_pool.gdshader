shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
#include "res://shaders/hull_mask.gdshaderinc"
// Rynka's light on the water under the boat: a soft, even glow fading out toward the edges,
// a little stronger at the heart. Drawn on a flat quad lying on the water (not inside the hull).

uniform vec3 color : source_color = vec3(1.0, 0.44, 0.78);
uniform float strength : hint_range(0.0, 1.0) = 0.0;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (in_hull(world_pos)) {
		discard;
	}
	vec2 p = (UV - 0.5) * 2.0;           // -1..1, the quad is already stretched to the hull's shape
	float r = length(p);
	float core = exp(-r * r * 6.0);
	float soft = pow(1.0 - smoothstep(0.0, 1.0, r), 2.0);
	float power = mix(0.4, 1.0, strength);
	ALBEDO = color;
	ALPHA = clamp((core * 0.16 + soft * 0.1) * power, 0.0, 1.0);
}
