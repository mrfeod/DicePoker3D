shader_type canvas_item;

// Sharpen the rendered face before applying the selection tint.
varying vec4 tint;
void vertex() {
	tint = COLOR;
}

void fragment() {
	vec2 dx = vec2(TEXTURE_PIXEL_SIZE.x, 0.0);
	vec2 dy = vec2(0.0, TEXTURE_PIXEL_SIZE.y);
	vec3 around = texture(TEXTURE, UV + dx).rgb + texture(TEXTURE, UV - dx).rgb
		+ texture(TEXTURE, UV + dy).rgb + texture(TEXTURE, UV - dy).rgb;
	COLOR.rgb += (COLOR.rgb - around * tint.rgb * 0.25) * 0.4;
}
