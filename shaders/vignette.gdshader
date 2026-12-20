shader_type canvas_item;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	COLOR = vec4(0.018,0.009,0.021,0.16 * smoothstep(0.14,1.9,dot(p,p)));
}
