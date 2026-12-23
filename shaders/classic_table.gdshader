shader_type spatial;
render_mode unshaded, cull_disabled;

uniform sampler2D wood : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool lit = true;

void fragment() {
	// Premium lit only the four corners of its 100-unit floor.
	vec3 light = lit ? vec3(0.55,0.54,0.52) : vec3(0.2);
	ALBEDO = texture(wood, UV).rgb * light;
}
