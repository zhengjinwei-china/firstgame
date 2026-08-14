shader_type canvas_item;
render_mode unshaded;

uniform float softness : hint_range(0.0, 0.25) = 0.055;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	COLOR = texture(TEXTURE, UV);
	COLOR.a *= 1.0 - smoothstep(1.0 - softness, 1.0, r);
}
