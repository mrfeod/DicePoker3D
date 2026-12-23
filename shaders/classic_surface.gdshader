shader_type spatial;
render_mode unshaded, cull_disabled;

uniform sampler2D surface : source_color, filter_linear_mipmap, repeat_enable;
uniform bool wax = false;
uniform vec4 lamp = vec4(5.0, 4.35, -0.5, 1.0);
varying vec3 illumination;

void vertex() {
	// The fixed-function renderer lit each vertex, clamped it, then
	// modulated the texture. GL_COLOR_MATERIAL tracked ambient and diffuse.
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	float diffuse = max(dot(n, normalize(lamp.xyz - p)), 0.0);
	vec3 lit = vec3(0.5) + vec3(0.8, 0.6, 0.3) * diffuse;
	// Premium set LIGHT1 before gluLookAt and enabled it only for wax.
	if (wax) {
		vec3 fill = (INV_VIEW_MATRIX * vec4(6.0, 3.0, 5.0, 1.0)).xyz;
		lit += vec3(0.6, 0.3, 0.0) * max(dot(n, normalize(fill - p)), 0.0);
	}
	illumination = mix(vec3(0.2), min(lit, vec3(1.0)), lamp.w);
}

void fragment() {
	ALBEDO = texture(surface, UV).rgb * illumination;
}
