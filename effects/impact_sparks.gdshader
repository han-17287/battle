shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 spark_color : source_color = vec4(0.7, 0.88, 1.0, 1.0);
uniform float energy = 2.2;

void vertex() {
	vec3 world_axis = MODEL_MATRIX[1].xyz;
	vec2 v = (VIEW_MATRIX * vec4(world_axis, 0.0)).xy;
	vec2 up = length(v) > 0.001 ? normalize(v) : vec2(0.0, 1.0);
	vec2 right = vec2(up.y, -up.x);
	vec4 center = MODELVIEW_MATRIX[3];
	MODELVIEW_MATRIX = mat4(vec4(right, 0.0, 0.0), vec4(up, 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), center);
}

void fragment() {
	vec2 p = UV * 2.0 - vec2(1.0);
	float area = 1.0 - smoothstep(0.04, 1.0, length(p));
	float hot = 1.0 - smoothstep(0.06, 0.63, length(p));
	EMISSION = mix(spark_color.rgb, vec3(1.0), hot) * energy;
	ALPHA = area * COLOR.a * 0.72;
}
