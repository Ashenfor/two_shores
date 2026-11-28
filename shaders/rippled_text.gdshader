shader_type canvas_item;
// Rynka's words heard from the surface: the letters ripple and fade in patches,
// like a reflection in moving water. amount = 0 leaves the text untouched.

uniform float amount = 0.0;
uniform vec3 tint : source_color = vec3(0.7, 1.0, 1.05);

void vertex() {
	VERTEX.y += sin(VERTEX.x * 0.045 + TIME * 2.1) * 5.0 * amount;
	VERTEX.x += sin(VERTEX.y * 0.25 + TIME * 1.4) * 2.5 * amount;
}

void fragment() {
	vec4 c = texture(TEXTURE, UV) * COLOR;
	float patches = 0.5 + 0.5 * sin(SCREEN_UV.x * 38.0 + TIME * 1.7 + sin(SCREEN_UV.y * 26.0 + TIME * 0.9) * 2.0);
	c.a *= mix(1.0, 0.25 + 0.6 * patches, amount);
	c.rgb = mix(c.rgb, c.rgb * tint, amount);
	COLOR = c;
}
