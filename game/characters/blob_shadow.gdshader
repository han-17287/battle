shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

uniform float opacity = 0.29;

void fragment() {
	vec2 aq = UV * 2.0 - 1.0;
	float radial = dot(aq, aq);
	ALBEDO = vec3(0.018, 0.030, 0.051);
	ALPHA = opacity * (1.0 - smoothstep(0.19, 1.0, radial));
}
