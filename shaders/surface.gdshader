shader_type spatial;
render_mode cull_disabled;

uniform sampler2D surface : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float relief = 0.4;
uniform float gloss = 0.5;
uniform float metal = 0.0;
uniform bool wax = false;
uniform float heat = 0.0;

varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;
}

float height_at(vec2 uv) {
	return dot(texture(surface, uv).rgb, vec3(0.3, 0.55, 0.15));
}

void fragment() {
	vec2 texel = 1.0 / vec2(textureSize(surface, 0));
	vec3 color = texture(surface, UV).rgb;
	vec2 slope = vec2(
		height_at(UV - vec2(texel.x, 0.0)) - height_at(UV + vec2(texel.x, 0.0)),
		height_at(UV - vec2(0.0, texel.y)) - height_at(UV + vec2(0.0, texel.y))
	);
	NORMAL = normalize(NORMAL + relief * (TANGENT * slope.x + BINORMAL * slope.y));
	ALBEDO = color * tint;
	ROUGHNESS = clamp(1.0 - gloss + 0.16 * (0.55 - color.g), 0.18, 1.0);
	METALLIC = metal;
	if (metal > 0.0) {
		// Grazing reflections on the stamped rim.
		float edge = pow(1.0 - clamp(dot(NORMAL,VIEW),0.0,1.0),3.0);
		EMISSION = (0.09 + edge * 0.38) * color;
	}
	if (wax) {
		// Light scattered through the rim, fading down the candle.
		float rim = exp(5.7 * (min(local_pos.y,0.45) - 0.45));
		EMISSION = heat * rim * rim * vec3(0.82, 0.40, 0.095) * color.r;
		ALBEDO *= mix(vec3(1.25,1.07,0.84), vec3(0.16,0.11,0.08), smoothstep(0.33,0.44,local_pos.y) * min(1.0,heat));
		SPECULAR = 0.12;
	}
}
