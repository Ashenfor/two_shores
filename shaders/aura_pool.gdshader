shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
#include "res://shaders/noise.gdshaderinc"
// Light spreading on the water under the boat: a bright core and rays bursting outward,
// broken into tendrils, slowly turning. Drawn on a flat quad lying on the water.

uniform vec3 color : source_color = vec3(1.0, 0.44, 0.78);
uniform float strength : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;           // -1..1, the quad is already stretched to the hull's shape
	float r = length(p);
	float ang = atan(p.y, p.x);
	// Tendrils: angular noise, stretched along the radius, slowly drifting
	float rays = vnoise(vec2(ang * 7.0 + TIME * 0.05, r * 1.5 - TIME * 0.25));
	rays = rays * 0.6 + vnoise(vec2(ang * 17.0 - TIME * 0.08, r * 3.0 - TIME * 0.4)) * 0.4;
	float tendrils = smoothstep(0.5, 0.75, rays) * (1.0 - smoothstep(0.25, 1.0, r));
	float core = exp(-r * r * 9.0);
	float soft = 1.0 - smoothstep(0.0, 1.0, r);
	float power = mix(0.35, 1.0, strength);
	ALBEDO = color * (1.0 + core * 0.6);
	ALPHA = clamp((core * 0.3 + soft * 0.08 + tendrils * 0.2) * power, 0.0, 1.0);
}
