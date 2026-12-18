shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;
uniform float rest_height;
uniform float radius;
varying float strength;
void vertex() {
	// Project onto the tabletop independently of the body's spin.
	vec3 center = MODEL_MATRIX[3].xyz;
	float gap = max(center.y - rest_height, 0.0);
	strength = 1.0 - smoothstep(0.0, 1.2, gap);
	vec3 point = vec3(center.x, 0.008, center.z);
	point.xz += VERTEX.xy * (radius + gap * 0.4) * 2.0;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(point, 1.0);
}
void fragment() {
	float d = length(UV * 2.0 - 1.0);
	ALBEDO = vec3(0.023, 0.012, 0.01);
	ALPHA = strength * 0.73 * (1.0 - smoothstep(0.28, 1.0, d));
}
