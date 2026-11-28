shader_type spatial;
render_mode cull_disabled;

uniform vec4 cloth_color : source_color;
uniform float phase;

void vertex() {
	float loose = clamp((1.0 - UV.y) * 0.5, 0.0, 1.0);
	VERTEX.y += sin(TIME * 2.0 + UV.y * 6.0 + UV.x * 2.1 + phase) * (0.04 + loose * 0.15);
}

void fragment() {
	vec2 uv = UV;
	float edge = min(uv.x, 1.0 - uv.x);
	float gold = 1.0 - smoothstep(0.014, 0.019, abs(edge - 0.072));
	vec2 center = abs(uv - vec2(0.5, 0.47));
	float badge = 1.0 - smoothstep(0.18, 0.185, center.x * 1.34 + center.y);
	float hollow = 1.0 - smoothstep(0.108, 0.115, center.x * 1.34 + center.y);
	float folds = 0.84 + sin(uv.x * 16.0 + uv.y * 4.0) * 0.16;
	ALBEDO = mix(cloth_color.rgb * folds, vec3(0.78, 0.53, 0.22), max(gold, badge - hollow));
	ROUGHNESS = 0.83;
}
