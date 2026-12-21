shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
#include "piece_projection.gdshaderinc"
varying float depth_value;
varying vec3 relative;
varying vec2 disc;
varying flat float fire;

void vertex() {
	bool flame = INSTANCE_CUSTOM.r > 0.5;
	vec3 p = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	vec3 projected = project_piece(p,flame);
	depth_value = projected.z;
	fire = INSTANCE_CUSTOM.r;
	relative = p-vec3(4.935,4.08,-0.57);
	disc = projected.xy*2.0-1.0;
	vec2 uv = vec2((projected.x+float(flame))*0.5,projected.y);
	// Reverse Z, Compatibility clip range [-1,1].
	POSITION = vec4(uv.x*2.0-1.0,1.0-uv.y*2.0,1.0-2.0*depth_value,1.0);
}

void fragment() {
	// Interpolating radius across a flat die face bows its shadow.
	// Intersect the inverse paraboloid ray with the actual triangle plane.
	vec3 n = cross(dFdx(relative),dFdy(relative));
	float z = depth_value;
	if (fire > 0.5) {
		float r = dot(disc,disc);
		vec3 ray = vec3(r-1.0,2.0*disc.yx)/(1.0+r);
		float denom = dot(n,ray);
		if (abs(denom) > 1e-10) z = dot(n,relative)/(24.0*denom);
	}
	float scaled = clamp(z,0.0,1.0)*255.0;
	ALBEDO = vec3(floor(scaled)/255.0,fract(scaled),1.0);
}
