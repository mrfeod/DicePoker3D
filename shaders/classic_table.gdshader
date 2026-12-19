shader_type spatial;
render_mode world_vertex_coords, cull_disabled, shadows_disabled;

uniform sampler2D wood : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 source_position;
uniform bool projected = false;

// ShadowMatrix from pd_render.cpp specialized to the tabletop y = 0.
// Clip at the light height to keep airborne objects from projecting backwards.
void vertex() {
	if (projected) {
		float w = max(source_position.y - VERTEX.y, 0.01);
		VERTEX.xz = source_position.xz + (VERTEX.xz - source_position.xz) * source_position.y / w;
		VERTEX.y = 0.012;
	}
}

void fragment() {
	// Both sides of a projected triangle belong to the same upward-facing plane.
	NORMAL = VIEW_MATRIX[1].xyz;
	// Sample the same board at the projected pixel. Opaque silhouettes
	// replace one another, so overlaps only darken the wood once.
	vec3 point = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 uv = vec2(1.25, 1.375) - point.xz / 40.0;
	ALBEDO = texture(wood, uv).rgb * (projected ? 0.7 : 1.0);
	ROUGHNESS = 0.85;
}
