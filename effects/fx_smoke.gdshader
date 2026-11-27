shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D grain : filter_linear, repeat_enable;
uniform vec4 inner_color : source_color = vec4(0.42, 0.19, 0.65, 1.0);
uniform vec4 outer_color : source_color = vec4(0.13, 0.07, 0.23, 1.0);
uniform float clock = 0.0;
uniform float visibility = 1.0;
uniform float energy = 1.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float n = texture(grain, UV * 1.7 - vec2(clock * 0.13, clock * 0.54)).r;
	float m = texture(grain, UV * 3.2 + vec2(clock * 0.19, -clock * 0.27)).r;
	float edge = clamp(1.0 - length(p), 0.0, 1.0);
	float density = smoothstep(0.22, 0.73, n * 0.64 + m * 0.36) * pow(edge, 0.78);
	vec3 tint = mix(outer_color.rgb * 0.40, inner_color.rgb, density);
	ALBEDO = tint;
	EMISSION = tint * energy * density;
	ALPHA = min(0.38, density * visibility * inner_color.a * 0.87);
}
