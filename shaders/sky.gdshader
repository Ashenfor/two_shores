shader_type sky;
#include "res://shaders/noise.gdshaderinc"

uniform vec3 top_color : source_color;
uniform vec3 mid_color : source_color;
uniform vec3 horizon_color : source_color;
uniform vec3 aurora_color : source_color;
uniform vec3 moon_color : source_color;
uniform vec3 moon_dir = vec3(0.35, 0.17, -0.92);
uniform float stars_amount = 1.0;
uniform float aurora_amount = 0.4;
uniform float moon_intensity = 2.6;   // moon disc (was 7 in the web demo)
uniform float moon_halo = 0.06;       // wide halo, kept very low

void sky() {
	vec3 d = normalize(EYEDIR);
	float h = d.y;
	float t = TIME;
	vec3 col = mix(horizon_color, mid_color, smoothstep(-0.02, 0.22, h));
	col = mix(col, top_color, smoothstep(0.18, 0.85, h));
	col = mix(col, horizon_color * 0.6, smoothstep(0.0, -0.3, h));

	// Stars
	vec3 sp = d * 220.0;
	vec3 cell = floor(sp);
	float r = hash13(cell);
	if (r > 1.0 - 0.012 * stars_amount && h > 0.0) {
		vec3 c = cell + 0.5 + (vec3(hash13(cell + 1.3), hash13(cell + 2.7), hash13(cell + 5.1)) - 0.5) * 0.6;
		float tw = 0.55 + 0.45 * sin(t * (1.0 + r * 6.0) + r * 100.0);
		float s = smoothstep(0.32, 0.0, length(sp - c)) * tw;
		col += vec3(0.85, 0.9, 1.0) * s * (1.2 + 2.2 * fract(r * 37.0)) * smoothstep(0.0, 0.15, h);
	}
	float milky = fbm(d.xz / (h + 0.4) * 2.0 + 3.0);
	col += mid_color * 0.35 * pow(milky, 3.0) * smoothstep(0.05, 0.5, h) * stars_amount;

	// Aurora projected on a dome
	vec2 ap = d.xz / (h + 0.18);
	float n1 = fbm(ap * 0.6 + vec2(t * 0.015, -t * 0.01));
	float curtain = pow(fbm(vec2(ap.x * 2.2 + n1 * 3.0 + t * 0.03, ap.y * 0.35)), 2.0);
	float band = exp(-pow((h - 0.42 - (n1 - 0.5) * 0.25) * 4.0, 2.0)) * smoothstep(0.12, 0.3, h);
	float streak = 0.6 + 0.4 * sin(ap.x * 14.0 + n1 * 8.0 + t * 0.4);
	col += aurora_color * curtain * band * streak * 1.6 * aurora_amount;

	// Moon: sharp disc + soft halo, no glare
	float md = dot(d, normalize(moon_dir));
	float disc = smoothstep(0.99935, 0.9996, md);
	float crater = 0.8 + 0.2 * fbm(d.xy * 900.0);
	col += moon_color * disc * moon_intensity * crater;
	col += moon_color * (pow(max(md, 0.0), 900.0) * 0.5 + pow(max(md, 0.0), 60.0) * moon_halo + pow(max(md, 0.0), 6.0) * 0.025);

	COLOR = col;
}
