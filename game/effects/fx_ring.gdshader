shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D grain : filter_linear, repeat_enable;
uniform vec4 inner_color : source_color = vec4(1.0);
uniform vec4 outer_color : source_color = vec4(0.34, 0.72, 1.0, 1.0);
uniform float visibility = 1.0;
uniform float energy = 2.0;
uniform float thickness = 0.13;
uniform float clock = 0.0;

void fragment() {
	vec2 center = UV * 2.0 - vec2(1.0);
	float r = length(center);
	float noise = texture(grain, UV * 3.0 + vec2(clock * 0.6, 0.0)).r;
	float band = abs(r - 0.83 + (noise - 0.5) * 0.038);
	float feather = 1.0 - smoothstep(thickness * 0.16, thickness, band);
	float bright = 1.0 - smoothstep(0.0, thickness * 0.47, band);
	EMISSION = mix(outer_color.rgb, inner_color.rgb, bright) * energy * (0.77 + noise * 0.52);
	ALPHA = feather * visibility * mix(outer_color.a, inner_color.a, bright);
}
