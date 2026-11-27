shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D grain : filter_linear, repeat_enable;
uniform vec4 inner_palette : source_color = vec4(0.92, 0.98, 1.0, 1.0);
uniform vec4 edge_palette : source_color = vec4(0.35, 0.73, 1.0, 1.0);
uniform float energy = 2.4;
uniform float opacity = 0.66;
uniform float clock = 0.0;
uniform float halo = 0.0;

void fragment() {
	float age = COLOR.a;
	float across = abs(UV.y * 2.0 - 1.0);
	float white_core = pow(1.0 - across, 3.7);
	float falloff = 1.0 - smoothstep(0.53, 1.0, across);
	float n = texture(grain, vec2(UV.x * 2.2 - clock * 1.15, UV.y * 2.8 + clock * 0.13)).r;
	float dissolve = smoothstep((1.0 - age) * 0.75 - 0.10, (1.0 - age) * 0.75 + 0.16, n);
	float fresnel = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 3.0);
	float streak = pow(max(0.0, sin(UV.x * 38.0 + n * 5.0 - clock * 14.0)), 15.0);
	vec3 palette = mix(edge_palette.rgb, inner_palette.rgb, white_core);
	EMISSION = palette * energy * (0.79 + 0.32 * n + 0.37 * streak + 0.17 * fresnel);
	ALPHA = min(opacity, pow(age, 1.5) * falloff * dissolve * opacity * mix(1.0, 0.52, halo));
}
