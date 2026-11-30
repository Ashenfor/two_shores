// The inside of the boat: the hull dips below the water line, so the water (and the light
// on it) must not show inside it. main.gd fills these each frame from Boat.waterline().
uniform mat4 boat_inv;            // world space -> boat space
uniform float hull_half[17];      // half width of the hull at the water line, from bow to stern
uniform float hull_len = 0.0;     // half the hull's length at the water line (0: no mask)

bool in_hull(vec3 wp) {
	if (hull_len <= 0.0) {
		return false;
	}
	vec3 b = (boat_inv * vec4(wp, 1.0)).xyz;
	if (abs(b.z) >= hull_len) {
		return false;
	}
	float f = (b.z / hull_len * 0.5 + 0.5) * 16.0;
	int i = clamp(int(floor(f)), 0, 15);
	float w = mix(hull_half[i], hull_half[i + 1], fract(f));
	return abs(b.x) < w;
}
