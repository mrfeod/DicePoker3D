shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, shadows_disabled;

uniform float piece_opacity = 1.0;
uniform float rest_height;
uniform float radius;
uniform vec3 source_position;
uniform bool die;
uniform float flame_level = 1.0;
varying float strength;
varying vec2 delta;
varying vec2 tail;

void vertex() {
	vec3 center = MODEL_MATRIX[3].xyz;
	float gap = max(center.y-rest_height,0.0);
	strength = 1.0-smoothstep(0.0,1.2,gap);
	// Extend the contact patch away from the flame for a soft penumbra.
	tail = vec2(0.0);
	if (die && flame_level > 0.0) {
		tail = (center.xz-source_position.xz) * (0.8/(source_position.y-0.8));
	}
	delta = 0.5*tail + VERTEX.xy*(vec2(2.0*radius+0.8*gap)+abs(tail));
	vec3 point = vec3(center.x+delta.x,0.012,center.z+delta.y);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(point,1.0);
}

void fragment() {
	float d = length(delta)/radius;
	float contact = 0.78*(1.0-smoothstep(0.34,1.0,d));
	float t = clamp(dot(delta,tail)/max(dot(tail,tail),0.001),0.0,1.0);
	float distance_to_axis = length(delta-t*tail);
	float soft = 0.20*(1.0-smoothstep(0.22,1.0,distance_to_axis))*(1.0-0.65*t);
	ALBEDO = vec3(0.023,0.012,0.01);
	ALPHA = piece_opacity*strength*max(contact,flame_level*soft*min(length(tail),1.0));
}
