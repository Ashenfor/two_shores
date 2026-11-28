shader_type spatial;
render_mode cull_disabled, diffuse_toon, specular_disabled;
// Stylised painted wood for the boat: flat colours, a soft two-tone light (toon),
// thin plank lines, a painted stripe under the rim, and a lighter inside.
// Mesh UVs: UV.x along the boat (0 bow .. 1 stern), UV.y across the hull
// (0 = left rim, 0.5 = keel, 1 = right rim).

uniform vec3 outer_color : source_color = vec3(0.16, 0.12, 0.2);
uniform vec3 inner_color : source_color = vec3(0.32, 0.23, 0.3);
uniform vec3 stripe_color : source_color = vec3(0.55, 0.3, 0.45);
uniform float plank_count = 7.0;   // planks from the rim to the keel
uniform vec3 rim_glow : source_color = vec3(0.0);  // faint light along the rim (aura reflection)

void fragment() {
	float from_rim = min(UV.y, 1.0 - UV.y) * 2.0;  // 0 at the rim, 1 at the keel
	// Thin darker lines between planks
	float plank = fract(from_rim * plank_count);
	float seam = 1.0 - smoothstep(0.0, 0.06, plank) * (1.0 - smoothstep(0.94, 1.0, plank));
	vec3 col;
	if (FRONT_FACING) {
		col = outer_color;
		// Painted stripe just under the rim
		float stripe = smoothstep(0.08, 0.1, from_rim) * (1.0 - smoothstep(0.2, 0.22, from_rim));
		col = mix(col, stripe_color, stripe);
	} else {
		col = inner_color;
	}
	col *= 1.0 - seam * 0.35;
	ALBEDO = col;
	ROUGHNESS = 1.0;
	EMISSION = rim_glow * (1.0 - smoothstep(0.0, 0.15, from_rim));
}
