shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform bool halo = false;
varying float age;

void vertex() {
	age = COLOR.r;
	vec3 center = MODEL_MATRIX[3].xyz;
	if (!halo) {
		float wind = sin(TIME * 6.7) + 0.48 * sin(TIME * 13.1);
		center.xz += vec2(wind, cos(TIME * 8.1)) * age * age * 0.10;
	}
	vec3 view_pos = (VIEW_MATRIX * vec4(center, 1.0)).xyz;
	float taper = (1.0 - smoothstep(0.18, 1.0, age)) * 0.84 + 0.16;
	float width = mix(0.65, 1.0, smoothstep(0.0, 0.22, age)) * taper;
	view_pos.xy += VERTEX.xy * (halo ? vec2(length(MODEL_MATRIX[0].xyz)) : vec2(width, 0.75 + 0.25 * taper));
	POSITION = PROJECTION_MATRIX * vec4(view_pos, 1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float d = dot(p,p);
	if (halo) {
		ALBEDO = vec3(1.0, 0.42, 0.08);
		ALPHA = (0.42 * exp(-6.0*d) + 0.10 * exp(-2.5*d)) * (1.0-smoothstep(0.65,1.0,d));
	} else {
		vec3 fire = mix(vec3(0.28,0.34,0.82), vec3(1.0,0.54,0.13), smoothstep(0.0,0.2,age));
		ALBEDO = mix(fire, vec3(1.0,0.24,0.025), age*age);
		ALPHA = 0.23 * pow(max(1.0-d,0.0),2.0) * (1.0-smoothstep(0.72,1.0,age));
	}
}
