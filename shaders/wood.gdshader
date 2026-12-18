shader_type spatial;
render_mode cull_disabled;
uniform sampler2D surface : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 candle;
varying vec2 table_position;

void vertex() {
	table_position = (MODEL_MATRIX * vec4(VERTEX,1.0)).xz;
}

float grain(vec2 p) {
	return texture(surface, p).g;
}

void fragment() {
	vec2 uv = UV;
	vec2 step_uv = 1.0 / vec2(textureSize(surface,0));
	vec3 color = texture(surface, uv).rgb;
	float detail = color.g;
	float dx = grain(uv-vec2(step_uv.x,0.0))-grain(uv+vec2(step_uv.x,0.0));
	float dy = grain(uv-vec2(0.0,step_uv.y))-grain(uv+vec2(0.0,step_uv.y));
	NORMAL = normalize(NORMAL + 0.5 * (TANGENT * dx + BINORMAL * dy));
	ALBEDO = color * vec3(0.73,0.66,0.57);
	ROUGHNESS = 0.5 + 0.25 * (1.0-detail);
}

void light() {
	float diffuse = max(dot(NORMAL, LIGHT),0.0);
	float shine = pow(max(dot(NORMAL,normalize(LIGHT+VIEW)),0.0), 24.0);
	float visibility = ATTENUATION;
	if (!LIGHT_IS_DIRECTIONAL) {
		// Fade the point source's hard umbra into the penumbra of the flame.
		float r = distance(table_position,candle);
		visibility *= 0.04 + 0.96 * smoothstep(4.0,6.0,r);
	}
	vec3 light = LIGHT_COLOR * visibility / PI;
	DIFFUSE_LIGHT += light * diffuse;
	SPECULAR_LIGHT += light * shine * (1.0-ROUGHNESS) * 0.18;
}
