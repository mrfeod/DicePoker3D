// Direct projection of HD board vertices preserves the bevel and knot heights.
vec2 table_shadow_uv(vec3 world) {
	return (world.xz-vec2(-14.0,-8.0))/vec2(20.0,24.0);
}
