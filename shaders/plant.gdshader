shader_type spatial;
render_mode cull_disabled, diffuse_toon, specular_disabled;
// Lake plants drawn in many copies (MultiMesh): reed stems, cattails, leaves, lily pads.
// Painted look: flat colours from a dark base to a lighter tip, two-tone light (toon),
// so the boat's flames light them softly. They sway in the breeze and bend away from
// the boat and from the line between the boat and the camera, each stem on its own.
// Mesh convention: VERTEX.y goes from 0 (water) to 1 (top), the copy's scale sets the size.

uniform vec3 base_color : source_color = vec3(0.02, 0.02, 0.05);
uniform vec3 tip_color : source_color = vec3(0.1, 0.1, 0.2);
uniform vec3 glow_color : source_color = vec3(0.0);  // faint light so they read at night
uniform vec3 boat_pos = vec3(0.0, 0.0, 1000.0);       // updated every frame from main.gd
uniform float push_radius = 2.4;   // how close the boat must be to bend a stem (m)
uniform float push_amount = 1.2;   // how far the tops are pushed away (m)
uniform float sway_amount = 0.12;  // gentle sway in the night breeze (m)
uniform float flexible = 1.0;      // 1 = stems bend at the top, 0 = rigid (lily pads only drift)
uniform float height_scale = 1.0;  // for flat meshes (lily pads): stretches VERTEX.y to 0..1

varying float height;

void vertex() {
	height = clamp(VERTEX.y * height_scale, 0.0, 1.0);
	float bend = mix(1.0, height * height, flexible);  // stems bend, roots stay put
	vec3 root = MODEL_MATRIX[3].xyz;
	// Away from the boat and from the boat-camera line, so the boat is never hidden
	vec2 a = boat_pos.xz;
	vec2 b = CAMERA_POSITION_WORLD.xz;  // same x/z for the mirror camera
	vec2 ab = b - a;
	float k = clamp(dot(root.xz - a, ab) / max(dot(ab, ab), 0.0001), 0.0, 1.0);
	vec2 away = root.xz - (a + ab * k);
	float dist = length(away);
	float radius = push_radius * mix(1.0, 0.6, k);  // narrower toward the camera
	float push = (1.0 - smoothstep(radius * 0.25, radius, dist)) * push_amount * mix(1.0, 0.7, k);
	vec2 dir = dist > 0.001 ? away / dist : vec2(1.0, 0.0);
	vec3 offset = vec3(dir.x, 0.0, dir.y) * push * bend;
	offset.y -= push * 0.35 * bend * flexible;
	// Sway: each stem has its own rhythm
	float phase = root.x * 0.73 + root.z * 0.41;
	offset.x += sin(TIME * 1.1 + phase) * sway_amount * bend;
	offset.z += sin(TIME * 0.8 + phase * 1.7) * sway_amount * 0.6 * bend;
	// Lily pads bob gently on the water
	offset.y += (1.0 - flexible) * sin(TIME * 0.9 + phase * 3.0) * 0.015;
	// back to the copy's own space (it may be scaled differently on each axis)
	VERTEX += inverse(mat3(MODEL_MATRIX)) * offset;
}

void fragment() {
	// Two flat bands rather than a smooth gradient: painted, not photographic
	float band = smoothstep(0.55, 0.6, height);
	ALBEDO = mix(base_color, tip_color, mix(height * 0.6, 1.0, band));
	ROUGHNESS = 1.0;
	EMISSION = glow_color * height;
}
