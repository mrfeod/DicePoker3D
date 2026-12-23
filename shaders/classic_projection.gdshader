shader_type spatial;
render_mode world_vertex_coords, unshaded, cull_disabled, depth_draw_never;

uniform vec3 source_position;
uniform sampler2D scene : hint_screen_texture, filter_nearest, repeat_disable;

void vertex() {
	float w = max(source_position.y - VERTEX.y, 0.01);
	VERTEX.xz = source_position.xz + (VERTEX.xz - source_position.xz) * source_position.y / w;
	VERTEX.y = 0.002;
}

void fragment() {
	// Every projection reads the same opaque pass. Overlap therefore
	// darkens the recessed boards only once, like Premium's stencil.
	ALBEDO = textureLod(scene, SCREEN_UV, 0.0).rgb * 0.7;
}
