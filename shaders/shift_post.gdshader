shader_type canvas_item;
#include "res://shaders/noise.gdshaderinc"
// Full-screen effect: Shift wave, chromatic aberration, flash, wet screen, vignette, grain

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float shift_amount = 0.0;
uniform float wave = 0.0;
uniform float flash = 0.0;
uniform vec3 flash_color : source_color = vec3(0.6, 1.0, 1.0);
uniform float aspect = 1.777;
uniform float vignette = 0.7;
uniform float grain = 0.018;
uniform float wet = 0.0;   // 0..1: drops running down the screen after a Shift
uniform float darkness = 0.0;  // 0..1: a dark place; only the brightest lights stay
uniform float deep = 0.0;      // 0..1: pitch dark (the cave): almost nothing but the lights
uniform float fade = 0.0;      // 0..1: fade to black (going in or out of the cave)

// Drops sliding down the screen, each with a thin trail: returns how much they bend the image
vec2 drops(vec2 uv, float t) {
	vec2 bend = vec2(0.0);
	for (int layer = 0; layer < 2; layer++) {
		float scale = layer == 0 ? 7.0 : 13.0;
		vec2 g = vec2(uv.x * aspect, uv.y) * scale;
		vec2 id = floor(g);
		float h = hash12(id + float(layer) * 17.31);
		if (h < 0.45) continue;  // only some cells hold a drop
		float y = fract(h * 7.13 + t * (0.08 + h * 0.22));        // slides down (screen y grows downward)
		vec2 f = fract(g) - vec2(0.5 + (h - 0.7) * 0.8, y);
		f.x *= 1.5;
		float rad = 0.12 + (h - 0.45) * 0.2;
		float drop = smoothstep(rad, rad * 0.4, length(f));
		float trail = smoothstep(0.05, 0.0, abs(f.x)) * smoothstep(0.0, -0.6, f.y) * smoothstep(-1.0, -0.6, f.y);
		bend += f * drop * 1.2 / scale + vec2(0.0, 0.003) * trail;
	}
	return bend;
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 c = uv - 0.5;
	float r = length(vec2(c.x * aspect, c.y));
	float x = r - wave;
	float w = exp(-x * x * 60.0) * shift_amount;
	uv += normalize(c + 1e-5) * w * 0.045;
	uv += vec2(sin(uv.y * 38.0 + TIME * 3.1), cos(uv.x * 31.0 + TIME * 2.3)) * 0.0045 * shift_amount;
	vec2 bend = wet > 0.001 ? drops(SCREEN_UV, TIME) * wet : vec2(0.0);
	uv += bend;
	float ab = 0.0015 + 0.014 * shift_amount + w * 0.02;
	vec3 col;
	col.r = texture(screen_tex, uv + c * ab).r;
	col.g = texture(screen_tex, uv).g;
	col.b = texture(screen_tex, uv - c * ab).b;
	// a watery film: a little blur and a cool sheen, stronger near the edges
	vec3 soft = textureLod(screen_tex, uv, 2.0).rgb;
	col = mix(col, soft, wet * (0.08 + 0.3 * smoothstep(0.35, 0.8, r)));
	col += vec3(0.5, 0.8, 1.0) * length(bend) * 6.0;  // drops catch a bit of light
	col += flash_color * (w * 0.22 + flash);
	// darkness: everything dims, but bright lights (flames, Rynka's path) keep their glow
	float lum = dot(col, vec3(0.3, 0.55, 0.15));
	float floor_light = mix(0.25, 0.03, deep);
	col *= mix(1.0, floor_light + (1.0 - floor_light) * smoothstep(mix(0.15, 0.025, deep), mix(0.65, 0.3, deep), lum), darkness);
	col *= 1.0 - fade;
	col *= mix(1.0, smoothstep(0.95, 0.25, r), mix(vignette, 1.0, darkness));
	col += (hash12(UV * 1000.0 + fract(TIME) * 100.0) - 0.5) * grain;
	COLOR = vec4(col, 1.0);
}
