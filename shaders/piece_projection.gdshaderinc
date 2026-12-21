// Two side-by-side shadow views. In both, z increases away from the source.
vec3 project_piece(vec3 p, bool flame) {
	if (!flame) {
		vec2 plane = p.xz-p.y*vec2(-0.451,0.593)/0.667;
		return vec3((plane+vec2(10.0,11.0))/vec2(20.0,22.0),(9.0-p.y)/10.0);
	}
	// A hemisphere facing the play area, with the origin at the wick.
	vec3 ray = p-vec3(4.935,4.08,-0.57);
	float radius = length(ray);
	return vec3(0.5+0.5*ray.zy/max(radius-ray.x,0.001),radius/24.0);
}
