shader_type spatial;

varying vec3 block_position;
varying vec3 block_axis;

void vertex() {
	block_position = VERTEX;
	block_axis = abs(NORMAL);
}

void fragment() {
	vec2 tile = mix(block_position.xy, block_position.zy, block_axis.x);
	tile = mix(tile, block_position.xz, block_axis.y) + vec2(0.5);
	vec2 inset = min(tile, vec2(1.0) - tile);
	float border = smoothstep(0.0, 0.055, min(inset.x, inset.y));
	float vein = sin((tile.x * 27.0 + tile.y * 18.0 + sin(tile.y * 9.0) * 1.3)) * 0.022;
	float rim = smoothstep(0.01, 0.032, inset.y) - smoothstep(0.036, 0.065, inset.y);
	ALBEDO = COLOR.rgb * (0.71 + border * 0.25 + vein + rim * 0.09);
	ROUGHNESS = 0.89;
	SPECULAR = 0.25;
}
