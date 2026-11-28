shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
// A thin vertical streak of light (for rising energy particles).
// It stays vertical and turns around its up axis to face the camera.
// Fade in/out comes from the particle colour ramp (COLOR.a).

uniform vec3 color : source_color = vec3(1.0, 0.44, 0.78);
uniform float intensity = 1.6;

void vertex() {
	vec3 up = vec3(0.0, length(MODEL_MATRIX[1].xyz), 0.0);  // world up, keeps the particle scale
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 right = cross(vec3(0.0, 1.0, 0.0), CAMERA_POSITION_WORLD - origin);
	right = length(right) < 0.0001 ? vec3(1.0, 0.0, 0.0) : normalize(right);
	right *= length(MODEL_MATRIX[0].xyz);
	vec3 fwd = normalize(cross(right, up));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(right, 0.0), vec4(up, 0.0), vec4(fwd, 0.0), vec4(origin, 1.0));
}

void fragment() {
	vec2 q = UV - 0.5;
	float across = exp(-q.x * q.x * 60.0);        // thin and soft across
	float along = 1.0 - smoothstep(0.2, 0.5, abs(q.y));  // tapered ends
	ALBEDO = color * intensity;
	ALPHA = clamp(across * along * COLOR.a, 0.0, 1.0);
}
