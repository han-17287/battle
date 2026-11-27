shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, shadows_disabled;

uniform vec4 line_color : source_color = vec4(0.05, 0.10, 0.16, 1.0);
uniform float thickness = 0.008;
uniform float outline_light = 0.0;

void vertex() {
	vec3 world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	VERTEX += inverse(mat3(MODEL_MATRIX)) * world_normal * thickness;
}

void fragment() {
	ALBEDO = line_color.rgb;
	EMISSION = line_color.rgb * outline_light;
	ALPHA = line_color.a;
}
