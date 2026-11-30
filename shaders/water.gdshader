shader_type spatial;
render_mode unshaded, cull_back, depth_draw_opaque;
#include "res://shaders/noise.gdshaderinc"
#include "res://shaders/hull_mask.gdshaderinc"

// Reflection texture rendered by the mirror camera (see planar_reflection.gd)
uniform sampler2D reflection_tex : filter_linear, repeat_disable;
uniform vec3 water_color : source_color = vec3(0.02, 0.03, 0.12);
uniform vec3 moon_color : source_color = vec3(1.0, 0.88, 0.7);
uniform vec3 moon_dir = vec3(0.35, 0.17, -0.92);
uniform float moon_sparkle = 1.4;
uniform float chop = 1.0;
uniform float now = 0.0;              // game time (in sync with the ripples)
uniform vec4 rings[16];               // x, z, start time, amplitude

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float ring_field(vec2 p) {
	float v = 0.0;
	for (int i = 0; i < 16; i++) {
		vec4 r = rings[i];
		float age = now - r.z;
		if (age < 0.0 || age > 7.0 || r.w <= 0.0) continue;
		float x = distance(p, r.xy) - age * 1.25;
		v += sin(x * 9.0) * exp(-x * x * 2.5) * exp(-age * 0.55) * r.w;
	}
	return v;
}

float height(vec2 p) {
	float t = now;
	float v = sin(p.x * 0.32 + t * 0.55) * 0.18;
	v += sin(p.y * 0.47 + p.x * 0.21 - t * 0.7) * 0.15;
	v += (vnoise(p * 0.9 + t * 0.18) - 0.5) * 0.45 * chop;
	v += (vnoise(p * 2.6 - vec2(t * 0.3, t * 0.1)) - 0.5) * 0.16 * chop;
	v += ring_field(p) * 0.55;
	return v;
}

void fragment() {
	if (in_hull(world_pos)) {
		discard;  // inside the boat: no water
	}
	vec2 p = world_pos.xz;
	float e = 0.06;
	float hx = height(p + vec2(e, 0.0)) - height(p - vec2(e, 0.0));
	float hz = height(p + vec2(0.0, e)) - height(p - vec2(0.0, e));
	vec3 n = normalize(vec3(-hx / (2.0 * e) * 0.12, 1.0, -hz / (2.0 * e) * 0.12));

	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	vec3 to_cam = cam - world_pos;
	float dist = length(to_cam);
	vec3 v = to_cam / dist;

	float strength = 0.045 / (1.0 + dist * 0.04);
	vec2 ruv = vec2(1.0 - SCREEN_UV.x, SCREEN_UV.y) + n.xz * strength * 6.0;
	vec3 refl = texture(reflection_tex, clamp(ruv, vec2(0.001), vec2(0.999))).rgb;

	float cos_t = clamp(dot(v, n), 0.0, 1.0);
	float fres = 0.05 + 0.95 * pow(1.0 - cos_t, 4.0);
	vec3 col = mix(water_color, refl * 0.92, clamp(fres + 0.35, 0.0, 1.0));

	vec3 r = reflect(-v, n);
	col += moon_color * pow(max(dot(r, normalize(moon_dir)), 0.0), 320.0) * moon_sparkle;
	ALBEDO = col;
}
