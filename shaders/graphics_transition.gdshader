shader_type canvas_item;
render_mode unshaded;

uniform float opacity = 1.0;
uniform bool diagonal = false;

void fragment() {
	float a = opacity;
	if (diagonal) {
		// The leading edge stays 18 degrees from vertical at any aspect ratio.
		float slope = tan(radians(18.0)) * SCREEN_PIXEL_SIZE.x / SCREEN_PIXEL_SIZE.y;
		float edge = mix(-0.075, 1.075 + slope, 1.0 - opacity);
		a = smoothstep(edge - 0.075, edge + 0.075, UV.x + slope * UV.y);
	}
	COLOR = vec4(texture(TEXTURE, UV).rgb, a);
}
