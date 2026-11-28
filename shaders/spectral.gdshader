shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, fog_disabled, shadows_disabled;
#include "res://shaders/noise.gdshaderinc"
// Spirit matter, for 3D shapes (the spectral figures, the spirit lantern):
// almost transparent in the middle, bright on the outline (seen side-on), with soft bands
// of light sliding up through it and a few sparkles. Dissolves in with `appear`.
// `colored` (0..1) is for the reveal later: silver becomes the character's colour.

uniform vec3 silver : source_color = vec3(0.82, 0.88, 1.0);
uniform vec3 tint : source_color = vec3(0.82, 0.88, 1.0);  // colour after the reveal
uniform float colored : hint_range(0.0, 1.0) = 0.0;
uniform float appear : hint_range(0.0, 1.0) = 1.0;
uniform float shimmer = 1.0;   // 1 = alive (surface scene), lower = still (reflection)
uniform float intensity = 1.3;
uniform float body = 0.12;     // how visible the inside is (0 = outline only)

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.2);
	// Bands of light rising through the body
	float bands = 0.5 + 0.5 * sin(world_pos.y * 14.0 - TIME * 2.0 * shimmer);
	bands = smoothstep(0.75, 1.0, bands) * 0.35 * shimmer;
	// Sparkles
	float sp = vnoise(world_pos.xy * 30.0 + vec2(0.0, -TIME * 1.2)) * vnoise(world_pos.zy * 30.0);
	float sparkle = smoothstep(0.45, 0.6, sp) * shimmer;
	// Dissolve in, from the feet up, with a noisy edge
	float d = world_pos.y * 0.35 + vnoise(world_pos.xz * 6.0 + world_pos.y * 3.0) * 0.35;
	float shown = smoothstep(d - 0.05, d + 0.05, appear * 1.6 - 0.2);
	vec3 col = mix(silver, tint, colored);
	ALBEDO = col * intensity * (1.0 + rim * 0.8);
	ALPHA = clamp((body + rim * 0.85 + bands + sparkle * 0.5) * shown, 0.0, 1.0);
}
