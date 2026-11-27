shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 inner_color : source_color = vec4(0.10, 0.07, 0.06, 1.0);
uniform float visibility = 1.0;

void fragment() {
	ALBEDO = inner_color.rgb;
	ALPHA = inner_color.a * visibility * COLOR.a;
}
