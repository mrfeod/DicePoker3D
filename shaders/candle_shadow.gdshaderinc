// The two light spaces match tools/bake_shadows.py. Compare blocker height
// before applying coverage: a flying die can pass over the shadow on the wood.
uniform sampler2D candle_depth : filter_linear, repeat_disable;
// Finite flame center used for the wax rim, above the point light at the wick.
const vec3 FLAME_POS = vec3(4.935,4.28,-0.57);
const vec3 SUN_DIR = vec3(-0.451,0.667,0.593);

vec2 candle_visibility(vec3 p, vec2 source) {
	vec2 footprint = p.xz-p.y*SUN_DIR.xz/SUN_DIR.y;
	vec2 window_uv = (footprint-vec2(3.0,-6.0))/vec2(7.0,8.0);
	// Reproject through the wax rim, roughly 0.46 below the flame center.
	// A small wick displacement moves the distant shadow in the opposite direction.
	float drop = max(FLAME_POS.y-p.y,0.001);
	vec2 slope = (p.xz-source)/drop + (source-FLAME_POS.xz)/0.46;
	vec2 fire_uv = 0.5+slope/6.0;
	vec4 window_hit = texture(candle_depth,window_uv);
	vec4 fire_hit = texture(candle_depth,fire_uv);
	vec2 blocked = smoothstep(vec2(0.0),vec2(0.065),vec2(window_hit.r,fire_hit.g)*4.28-p.y);
	return 1.0-blocked*vec2(window_hit.b,fire_hit.a)*vec2(0.72,0.64);
}
