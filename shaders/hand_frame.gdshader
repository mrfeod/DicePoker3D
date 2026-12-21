shader_type canvas_item;

// Both modes draw the same frame. Only transfer the fine wood grain from
// the HD scan, so its differently sized rails cannot move the visible edges.
uniform float window_scale = 1.0;
uniform sampler2D wood : source_color, filter_linear_mipmap, repeat_disable;

uniform bool backing = false;
uniform float flame_level = 1.0;

void fragment() {
	// The backing already contains the HD grain.
	if (!backing) {
		vec2 uv = vec2(UV.x, 0.5 + (UV.y - 0.5) * (300.0 / 1254.0));
		vec3 grain = texture(wood, uv).rgb - texture(wood, uv, 1.5).rgb;
		COLOR.rgb += grain * 0.6;
	}
	vec3 moon = vec3(0.64,0.74,0.88);
	COLOR.rgb *= moon*sqrt(window_scale)+(1.0-moon)*flame_level;
}
