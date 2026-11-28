shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;

uniform vec3 color : source_color = vec3(1.0, 0.76, 0.42);
uniform float intensity = 2.2;
varying float flick;

void vertex() {
	// Billboard facing the camera, keeping the particle scale
	mat4 m = mat4(normalize(INV_VIEW_MATRIX[0]), normalize(INV_VIEW_MATRIX[1]), normalize(INV_VIEW_MATRIX[2]), MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = VIEW_MATRIX * m * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0, 0, 0), vec4(0, length(MODEL_MATRIX[1].xyz), 0, 0), vec4(0, 0, length(MODEL_MATRIX[2].xyz), 0), vec4(0, 0, 0, 1));
	float h = fract(sin(float(INSTANCE_ID) * 12.9898) * 43758.5453);
	float f = 0.5 + 0.5 * sin(TIME * (1.2 + h * 2.0) + h * 40.0);
	flick = f * f;
}

void fragment() {
	float d = length(UV - 0.5);
	float g = exp(-d * d * 28.0) + exp(-d * d * 220.0) * 1.5;
	ALBEDO = color * intensity;
	ALPHA = clamp(g * flick * COLOR.a, 0.0, 1.0);
}
