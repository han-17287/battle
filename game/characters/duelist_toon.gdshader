shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;

uniform vec4 base_tint : source_color = vec4(1.0);
uniform vec4 rim_tint : source_color = vec4(0.64, 0.82, 0.94, 1.0);
uniform vec4 crest_glow : source_color = vec4(0.0);
uniform float low_band = 0.24;
uniform float high_band = 0.64;
uniform float softness = 0.095;
uniform float shadow_value = 0.47;
uniform float rim_power = 0.29;
uniform float metal_grade = 0.0;
uniform float metal_gloss = 0.61;
uniform float hit_flash = 0.0;
uniform float crest_energy = 0.0;

void fragment() {
	float silhouette = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 2.6);
	float rim = smoothstep(0.30, 0.80, silhouette) * rim_power;
	ALBEDO = mix(base_tint.rgb, vec3(1.0), hit_flash);
	ROUGHNESS = mix(0.85, 0.40, metal_grade);
	EMISSION = rim_tint.rgb * rim * (0.36 + metal_grade * 0.56)
		+ crest_glow.rgb * crest_energy * 0.62 + vec3(hit_flash * 0.31);
}

void light() {
	float lambert = max(0.0, dot(NORMAL, LIGHT));
	float fill = smoothstep(low_band - softness, low_band + softness, lambert);
	float key = smoothstep(high_band - softness, high_band + softness, lambert);
	float ramp = shadow_value + fill * 0.28 + key * 0.25;
	DIFFUSE_LIGHT += LIGHT_COLOR * (0.33 * ramp * ATTENUATION);
	vec3 half_vector = normalize(LIGHT + VIEW);
	float spec = pow(max(0.0, dot(NORMAL, half_vector)), mix(12.0, 42.0, metal_grade));
	float reflection = smoothstep(0.34, 0.75, spec);
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * reflection * mix(0.06, metal_gloss * 0.47, metal_grade);
}
