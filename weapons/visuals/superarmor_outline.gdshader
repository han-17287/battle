shader_type spatial;
render_mode blend_add, unshaded, cull_front, depth_draw_never, shadows_disabled;

uniform vec4 metal : source_color = vec4(0.68, 0.83, 0.95, 1.0);
uniform float thickness = 0.021;
uniform float opacity = 0.23;
uniform float energy = 1.21;

void vertex() {
	VERTEX += NORMAL * thickness;
}

void fragment() {
	ALBEDO = metal.rgb * 0.10;
	EMISSION = metal.rgb * energy;
	ALPHA = opacity;
}
