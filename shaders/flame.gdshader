shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
#include "res://shaders/noise.gdshaderinc"
// Stylised flame drawn on one quad, like a 2D hand-drawn effect:
// three nested layers with clean wavy outlines (saturated outside, lighter, almost white heart),
// a round base, and tongues that curl up and break off the top as noise scrolls upward.
// The quad turns around its own up axis to face the camera, so the flame stays upright
// and its reflection in the water is correctly upside down.

uniform vec3 color : source_color = vec3(0.21, 0.94, 0.82);  // main (outer) colour of the flame
uniform float intensity = 1.0;       // overall brightness (keep near 1: soft, not blinding)
uniform float heart_boost = 1.3;     // the white heart glows a little more (light bloom)
uniform float speed = 1.0;           // how fast the tongues rise
uniform float seed = 0.0;            // different value per flame so two flames never move alike
// Like a real flame, you can see through it: the outer layer is quite transparent,
// the heart almost opaque
uniform float outer_opacity = 0.5;
uniform float mid_opacity = 0.75;
uniform float heart_opacity = 0.95;
// Rynka: the tip splits into two small fox ears (0 = a plain flame)
uniform float ears = 0.0;

void vertex() {
	vec3 up = MODEL_MATRIX[1].xyz;
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 to_cam = CAMERA_POSITION_WORLD - origin;
	vec3 right = cross(normalize(up), to_cam);
	if (length(right) < 0.0001) {
		right = MODEL_MATRIX[0].xyz;  // camera exactly above: keep the model's own axis
	}
	right = normalize(right) * length(MODEL_MATRIX[0].xyz);
	vec3 fwd = normalize(cross(right, up));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(right, 0.0), vec4(up, 0.0), vec4(fwd, 0.0), vec4(origin, 1.0));
}

// Base flame shape: > 0 inside, 0 on the outline. Round bottom, tapered top.
float shape(vec2 p, float top) {
	const float BASE_Y = 0.3;   // height of the widest point
	const float RADIUS = 0.55;  // half-width at the widest point (quad half-width = 1)
	float w;
	if (p.y < BASE_Y) {
		float k = clamp(p.y / BASE_Y, 0.0, 1.0);
		w = RADIUS * sqrt(1.0 - (1.0 - k) * (1.0 - k));  // round bottom (quarter circle)
	} else {
		w = RADIUS * pow(clamp(1.0 - (p.y - BASE_Y) / (top - BASE_Y), 0.0, 1.0), 1.1);
	}
	return (w - abs(p.x)) / RADIUS;
}

// Two pointed ears leaning slightly outward, rising from the flame's shoulders
float ear_shape(vec2 p) {
	float k = (p.y - 0.42) / 0.4;                 // 0 at the base of an ear, 1 at its tip
	if (k < 0.0 || k > 1.0) return -1.0;
	float x = abs(p.x) - 0.2 - k * 0.07;
	float w = 0.15 * (1.0 - k);
	return (w - abs(x)) / 0.55;
}

void fragment() {
	float tm = TIME * speed + seed * 17.0;
	vec2 p = vec2((UV.x - 0.5) * 2.0, 1.0 - UV.y);  // x: -1..1 across, y: 0 bottom .. 1 top

	// The upper part sways; the base stays put
	p.x -= ((vnoise(vec2(p.y * 1.8 - tm * 1.1, seed)) - 0.5) * 0.6 + sin(tm * 1.5) * 0.08) * p.y * p.y;

	// Rising noise eats the outline: more at the top, so tongues curl up and break off
	float n = vnoise(vec2(p.x * 2.6 + seed, p.y * 2.8 - tm * 1.9)) * 0.65
			+ vnoise(vec2(p.x * 5.5 - seed, p.y * 5.0 - tm * 3.1)) * 0.35;
	float erode = smoothstep(0.0, 0.85, p.y);
	float field = shape(p, mix(0.95, 0.7, ears)) + 0.2 - n * (0.35 + 1.0 * erode);
	if (ears > 0.0) {  // the ears erode less, so they keep their outline
		float ear_field = ear_shape(p) + 0.15 - n * 0.3;
		field = mix(field, max(field, ear_field), ears);
	}

	// Inner layers: same field, higher thresholds, pulled down toward the base
	float aa = fwidth(field) * 1.2;
	float outer = smoothstep(0.0, aa, field);
	float mid = smoothstep(0.2, 0.2 + aa, field - p.y * 0.2);
	float heart = smoothstep(0.48, 0.48 + aa, field - p.y * 0.45);

	// Kept darker than the "true" colour: the tonemapper washes bright colours toward white
	vec3 outer_col = color * vec3(0.3, 0.6, 0.85);  // deeper, more saturated outside
	vec3 mid_col = color * 0.85;
	vec3 heart_col = mix(color, vec3(1.0), 0.7) * heart_boost;
	vec3 col = mix(outer_col, mid_col, mid);
	col = mix(col, heart_col, heart);

	float opacity = mix(mix(outer_opacity, mid_opacity, mid), heart_opacity, heart);
	// a touch more transparent toward the tip, where the flame thins out
	opacity *= 1.0 - 0.35 * smoothstep(0.4, 1.0, p.y);
	ALBEDO = col * intensity;
	ALPHA = outer * opacity;
}
