#include "piece_projection.gdshaderinc"
uniform sampler2D piece_depth : filter_nearest, repeat_disable;
uniform bool pieces_present = false;

float blocked(vec2 uv, float z) {
	vec3 depth = texture(piece_depth,uv).rgb;
	return depth.b*smoothstep(0.0005,0.002,z-depth.r-depth.g/255.0);
}

float piece_visibility(vec3 p, bool flame) {
	if (flame && p.x >= 4.935) return 1.0;
	vec3 q = project_piece(p,flame);
	if (any(greaterThan(abs(q.xy-0.5),vec2(0.499)))) return 1.0;
	// SubViewport textures use the opposite vertical axis in Compatibility.
	vec2 uv = vec2((q.x+float(flame))*0.5,1.0-q.y);
	vec2 d = vec2(0.5,1.0)/1024.0;
	float occ = 0.4*blocked(uv,q.z);
	occ += 0.15*(blocked(uv+d,q.z)+blocked(uv-d,q.z)
		+blocked(uv+vec2(d.x,-d.y),q.z)+blocked(uv+vec2(-d.x,d.y),q.z));
	return 1.0-(flame ? 0.64 : 0.72)*occ;
}

vec2 piece_light(vec3 p, float heat) {
	if (!pieces_present) return vec2(1.0);
	return vec2(piece_visibility(p,false),heat > 0.0 ? piece_visibility(p,true) : 1.0);
}
