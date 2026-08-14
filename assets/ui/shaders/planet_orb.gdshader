shader_type canvas_item;
render_mode unshaded, blend_mix;

uniform vec3 light_dir = vec3(-0.46, -0.58, 0.68);
uniform vec4 rim_color : source_color = vec4(0.55, 0.86, 1.0, 1.0);
uniform float locked : hint_range(0.0, 1.0) = 0.0;
uniform float clip_sphere : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float z = sqrt(max(1.0 - r * r, 0.0));
	vec3 n = normalize(vec3(p.x, p.y, z));

	vec3 L = normalize(light_dir + vec3(sin(TIME * 0.32) * 0.05, cos(TIME * 0.27) * 0.04, 0.0));
	float ndl = clamp(dot(n, L), 0.0, 1.0);
	float wrap = clamp(dot(n, L) * 0.52 + 0.48, 0.0, 1.0);
	float shade = mix(0.18, 1.18, pow(wrap, 0.78));

	vec4 albedo = texture(TEXTURE, UV);
	vec3 V = vec3(0.0, 0.0, 1.0);
	vec3 H = normalize(L + V);
	float spec = pow(max(dot(n, H), 0.0), 36.0) * 0.52 * ndl;
	float fres = pow(1.0 - max(n.z, 0.0), 2.5);
	vec3 rim = rim_color.rgb * fres * (0.16 + 0.84 * (1.0 - ndl));

	vec3 col = albedo.rgb * shade + vec3(spec) + rim;
	float gray = dot(col, vec3(0.22, 0.72, 0.06));
	col = mix(col, vec3(gray), locked * 0.8) * mix(1.0, 0.5, locked);

	float a = albedo.a;
	if (clip_sphere > 0.5) {
		a *= 1.0 - smoothstep(0.978, 1.0, r);
	} else {
		col = mix(albedo.rgb * mix(0.58, 1.08, wrap), col, 0.42);
		gray = dot(col, vec3(0.22, 0.72, 0.06));
		col = mix(col, vec3(gray), locked * 0.8) * mix(1.0, 0.5, locked);
	}

	if (a < 0.004) {
		discard;
	}
	COLOR = vec4(col, a);
}
