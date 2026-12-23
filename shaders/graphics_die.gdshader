shader_type canvas_item;
render_mode unshaded;

uniform sampler2D hd : source_color, filter_linear_mipmap, repeat_disable;
uniform float phase = 0.0;
uniform bool classic = false;
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

const vec2 AXIS = vec2(0.573576, 0.819152);

float hd_weight(float distance_to_edge, float width) {
	float weight = smoothstep(-width, width, distance_to_edge);
	return classic ? 1.0 - weight : weight;
}

vec2 block_center(vec2 uv, float grid) {
	return (floor(uv * grid) + 0.5) / grid;
}

vec4 pixel_stage(vec4 retro, vec4 modern, vec2 center, float split, vec4 fallback) {
	float weight = hd_weight(dot(center - 0.5, AXIS) - split, 0.065);
	vec4 block = mix(retro, modern, weight);
	return mix(fallback, block, smoothstep(0.85, 1.0, block.a));
}

// The source has a 16 px transparent border removed on each side.
// Keep the pixel grid and the diagonal in the original 256 px coordinates.
vec2 cropped(vec2 uv) {
	return (uv - 0.5) * (256.0 / 224.0) + 0.5;
}

void fragment() {
	float split = 0.60 * asin(0.98 * sin(TAU * phase / 3.76));
	float d = dot(UV - 0.5, AXIS) - split;
	vec4 base = mix(texture(TEXTURE, cropped(UV)), texture(hd, cropped(UV)), hd_weight(d, 0.075));
	float r = abs(d) * 1.25;
	COLOR = base;
	if (r < 0.27) {
		// Sample TEXTURE here because the headless compiler cannot pass it as a sampler.
		vec2 center = block_center(UV, 64.0);
		vec4 fine = pixel_stage(textureLod(TEXTURE, cropped(center), 1.0), textureLod(hd, cropped(center), 1.0), center, split, base);
		center = block_center(UV, 32.0);
		vec4 medium = pixel_stage(textureLod(TEXTURE, cropped(center), 2.0), textureLod(hd, cropped(center), 2.0), center, split, fine);
		center = block_center(UV, 16.0);
		vec4 coarse = pixel_stage(textureLod(TEXTURE, cropped(center), 3.0), textureLod(hd, cropped(center), 3.0), center, split, medium);
		vec4 pixels = mix(coarse, medium, smoothstep(0.06, 0.13, r));
		pixels = mix(pixels, fine, smoothstep(0.13, 0.20, r));
		COLOR = mix(pixels, base, smoothstep(0.20, 0.27, r));
	}
	COLOR.a = base.a;
	COLOR *= tint;
}
