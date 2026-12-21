shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 wick_tip;
uniform vec2 drift;
uniform float level = 1.0;
uniform bool halo = false;
varying float age;

void vertex() {
	age = COLOR.r;
	vec3 center = MODEL_MATRIX[3].xyz;
	if (!halo) {
		center.xz += drift*age*age;
		// Collapse the particle column toward the wick as it goes out.
		center = mix(wick_tip, center, level);
		center.y += 0.025*sin(TIME*4.8)*age*level;
	}
	vec3 view_pos = (VIEW_MATRIX * vec4(center,1.0)).xyz;
	float taper = 1.0-smoothstep(0.21,1.05,age);
	float width = mix(0.47,1.0,smoothstep(0.0,0.25,age))*taper+0.08;
	view_pos.xy += VERTEX.xy * (halo ? vec2(length(MODEL_MATRIX[0].xyz)) : vec2(width,0.62+0.19*taper)*sqrt(level));
	if (halo) {
		// Move the glow clear of the wax along each camera ray. Scaling all
		// three coordinates preserves its projected size and center.
		view_pos *= 1.0 - 0.9/max(-view_pos.z,1.8);
	}
	POSITION = PROJECTION_MATRIX * vec4(view_pos,1.0);
}

void fragment() {
	vec2 p = UV*2.0-1.0;
	float d = dot(p,p);
	if (halo) {
		ALBEDO = vec3(1.0,0.39,0.075);
		ALBEDO *= (0.32*exp(-16.0*d)+0.08*exp(-3.2*d))*(1.0-smoothstep(0.55,1.0,d));
	} else {
		float core = exp(-5.0*d);
		vec3 gold = mix(vec3(1.0,0.26,0.025),vec3(1.0,0.82,0.43),core);
		vec3 base = vec3(0.14,0.32,1.0);
		ALBEDO = mix(base,gold,smoothstep(0.12,0.32,age));
		ALBEDO *= level*0.16*pow(max(1.0-d,0.0),1.6)*(1.0-smoothstep(0.78,1.0,age));
	}
	// Apply falloff once, including on additive backends that ignore source alpha.
	ALPHA = 1.0;
}
