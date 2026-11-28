shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
// Streaks of light running along a strip of water: the river's current (lying flat)
// and the waterfall curtain (standing up). UV.x goes across the strip, UV.y along the flow.
// flow_speed > 0 runs toward UV.y = 0 (downstream / falling); < 0 runs the other way.
#include "res://shaders/noise.gdshaderinc"

uniform vec3 color : source_color = vec3(0.55, 0.85, 1.0);
uniform float intensity = 0.6;
uniform float flow_speed = 1.0;     // UV.y per second (sign = direction)
uniform float length_m = 10.0;      // length of the strip, so streaks keep their size
uniform float width_m = 3.0;
uniform float opening = 0.0;        // 0..1: a gap opens in the middle (curtain, reflection side)
uniform float end_fade = 2.0;       // m faded at each end

void fragment() {
	float along = UV.y * length_m;
	float across = (UV.x - 0.5) * width_m;
	vec2 p = vec2(across * 2.2, along * 0.35 + TIME * flow_speed * length_m * 0.35);
	float streak = smoothstep(0.55, 0.85, fbm(p));                 // long thin streaks
	float foam = smoothstep(0.7, 0.95, vnoise(p * vec2(1.0, 3.0))) * 0.5;
	float sides = 1.0 - smoothstep(0.3, 0.5, abs(UV.x - 0.5));     // soft edges across
	float ends = smoothstep(0.0, end_fade, along) * smoothstep(0.0, end_fade, length_m - along);
	float gap = 1.0 - opening * (1.0 - smoothstep(0.08, 0.32, abs(UV.x - 0.5)));
	ALBEDO = color * intensity;
	ALPHA = clamp((streak + foam + 0.08) * sides * ends * gap, 0.0, 1.0);
}
