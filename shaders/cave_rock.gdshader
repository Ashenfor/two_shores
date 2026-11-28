shader_type spatial;
// Rough rock for the cave's walls and ceiling: projected from the three axes (works on any
// flat CSG face), colour patches, layers of stone, and bumps that catch the lantern's light.
#include "noise.gdshaderinc"

uniform vec3 dark_stone : source_color = vec3(0.16, 0.15, 0.17);
uniform vec3 light_stone : source_color = vec3(0.42, 0.38, 0.36);
uniform vec3 moss : source_color = vec3(0.14, 0.3, 0.24);
uniform float scale = 0.45;        // size of the stone patterns (bigger: smaller patterns)
uniform float bumpiness = 1.6;     // how rough it looks under a light
uniform float layers = 2.2;        // stone strata per metre

varying vec3 wpos;
varying vec3 wnormal;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnormal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float rock_height(vec3 p, vec3 w) {
	vec3 q = p * scale;
	float h = w.x * fbm(q.zy) + w.y * fbm(q.xz) + w.z * fbm(q.xy);
	q *= 3.7;
	h += 0.45 * (w.x * fbm(q.zy) + w.y * fbm(q.xz) + w.z * fbm(q.xy));
	return h;
}

void fragment() {
	vec3 w = pow(abs(wnormal), vec3(4.0));
	w /= (w.x + w.y + w.z);
	float h = rock_height(wpos, w);
	// bumps: the slope of the height, around this point
	float e = 0.06;
	vec3 grad = vec3(
		rock_height(wpos + vec3(e, 0.0, 0.0), w) - h,
		rock_height(wpos + vec3(0.0, e, 0.0), w) - h,
		rock_height(wpos + vec3(0.0, 0.0, e), w) - h) / e;
	grad -= wnormal * dot(grad, wnormal);
	vec3 n = normalize(wnormal - grad * bumpiness * 0.25);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);

	float strata = smoothstep(0.35, 0.65, sin((wpos.y + h * 1.5) * layers * 3.14159) * 0.5 + 0.5);
	vec3 col = mix(dark_stone, light_stone, clamp(h * 0.9 - 0.15 + strata * 0.2, 0.0, 1.0));
	col *= 0.55 + 0.45 * smoothstep(0.25, 0.6, h);  // dark cracks
	col = mix(col, moss, smoothstep(0.62, 0.8, fbm(wpos.xz * 0.3 + h)) * (1.0 - w.y) * 0.6);
	ALBEDO = col;
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
}
