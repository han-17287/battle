shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 inner_color : source_color = vec4(1.0);
uniform vec4 outer_color : source_color = vec4(0.3, 0.65, 1.0, 1.0);
uniform float energy = 1.5;
uniform float visibility = 1.0;
uniform sampler2D grain : filter_linear, repeat_enable;
uniform float clock = 0.0;

void fragment() {
	vec4 tint = mix(inner_color, outer_color, COLOR.r);
	ALBEDO = tint.rgb * 0.14;
	float n = texture(grain, UV * 2.1 + vec2(clock * 0.65, -clock * 0.14)).r;
	EMISSION = tint.rgb * energy * (0.75 + 0.49 * n);
	ALPHA = tint.a * visibility * COLOR.a * (0.78 + 0.22 * n);
}
