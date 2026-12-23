// The two light spaces match tools/bake_shadows.py. Compare blocker height
// before applying coverage: a flying die can pass over the shadow on the wood.
uniform sampler2D candle_depth : filter_linear, repeat_disable;
// Preserve the HD wick drift around the center of the Classic projection.
const vec2 HD_WICK_XZ = vec2(4.935,-0.57);
const vec3 PROJECTION_CENTER = vec3(5.0,4.35,-0.5);
const vec3 SUN_DIR = vec3(-0.451,0.667,0.593);

vec2 candle_visibility(vec3 p, vec4 flame) {
	vec2 footprint = p.xz-p.y*SUN_DIR.xz/SUN_DIR.y;
	vec2 window_uv = (footprint-vec2(3.0,-6.0))/vec2(7.0,8.0);
	vec4 window_hit = texture(candle_depth,window_uv);
	float sun = 1.0 - smoothstep(0.0,0.065,window_hit.r*4.28-p.y)*window_hit.b*0.72;
	if (flame.w <= 0.0) return vec2(sun,1.0);
	vec2 drift = flame.xz-HD_WICK_XZ;
	vec2 source = PROJECTION_CENTER.xz+drift;
	float drop = max(PROJECTION_CENTER.y-p.y,0.001);
	// The Classic rim is at y=3.8 after scaling the mesh by 3.9.
	vec2 slope = (p.xz-source)/drop + drift/0.55;
	vec2 fire_uv = 0.5+slope/6.0;
	vec4 fire_hit = texture(candle_depth,fire_uv);
	float fire = 1.0 - smoothstep(0.0,0.065,fire_hit.g*4.28-p.y)*fire_hit.a*0.64;
	return vec2(sun,fire);
}
