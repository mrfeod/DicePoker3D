shader_type canvas_item;

// Restore detail lost when magnifying the small face textures.
void fragment() {
	vec2 dx = vec2(TEXTURE_PIXEL_SIZE.x, 0.0);
	vec2 dy = vec2(0.0, TEXTURE_PIXEL_SIZE.y);
	vec3 around = texture(TEXTURE, UV + dx).rgb + texture(TEXTURE, UV - dx).rgb
		+ texture(TEXTURE, UV + dy).rgb + texture(TEXTURE, UV - dy).rgb;
	COLOR.rgb += (COLOR.rgb - around * 0.25) * 0.4;
}
