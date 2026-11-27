shader_type canvas_item;
render_mode unshaded;
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;
uniform vec2 center_uv = vec2(0.5);
uniform float flash = 0.0;
uniform float blur = 0.0;
uniform float chroma = 0.0;
uniform float vignette = 0.0;
uniform float punch = 0.0;
uniform float chill = 0.0;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 offset = uv - center_uv;
	vec2 ray = offset * blur;
	vec3 original = texture(screen_texture, uv).rgb;
	vec3 rad = (texture(screen_texture, uv - ray).rgb + texture(screen_texture, uv + ray * 0.45).rgb) * 0.5;
	vec2 split = offset * chroma * 0.045;
	vec3 displaced = vec3(texture(screen_texture, uv + split).r, original.g, texture(screen_texture, uv - split).b);
	vec3 result = mix(original, rad, min(0.52, length(ray) * 8.0));
	result += displaced - original;
	float luma = dot(result, vec3(0.2126, 0.7152, 0.0722));
	result = mix(vec3(luma), result, 1.0 + 0.27 * punch - 0.48 * chill);
	result = (result - vec3(0.5)) * (1.0 + 0.14 * punch) + vec3(0.5);
	result = mix(result, result * vec3(0.67, 0.89, 1.22), chill * 0.55);
	float frame = smoothstep(0.28, 0.77, length((uv - vec2(0.5)) * vec2(1.12, 0.86)));
	result *= 1.0 - frame * vignette;
	float local_flash = exp(-4.0 * dot(offset, offset)) * flash;
	COLOR = vec4(mix(result, vec3(0.92, 0.97, 1.0), local_flash), 1.0);
}
