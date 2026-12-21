shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec2 drift;
uniform float level = 1.0;
uniform bool halo = false;
varying float lean;
varying float sway;

void vertex() {
	vec3 center = MODEL_MATRIX[3].xyz;
	vec3 view_pos = (VIEW_MATRIX * vec4(center,1.0)).xyz;
	lean = 0.0;
	sway = 0.0;
	if (halo) {
		view_pos.xy += VERTEX.xy * length(MODEL_MATRIX[0].xyz);
		// Move the glow clear of the wax along each camera ray.
		view_pos *= 1.0 - 0.9/max(-view_pos.z,1.8);
	} else {
		// The quad origin is at the wick. Keep its vertical axis in world space.
		float height = 0.94 + 0.026*(0.55*sin(TIME*3.16)+0.28*sin(TIME*5.7)+0.17*sin(TIME*8.4));
		view_pos += VIEW_MATRIX[1].xyz * (1.0-UV.y) * height * level;
		view_pos.x += VERTEX.x*sqrt(level);
		// Keep the front of the flame visible over the curved wick.
		view_pos *= 1.0 - 0.085/max(-view_pos.z,1.0);
		lean = dot(INV_VIEW_MATRIX[0].xz,drift)*0.39;
		sway = 0.008*sin(TIME*4.1);
	}
	POSITION = PROJECTION_MATRIX * vec4(view_pos,1.0);
}

void fragment() {
	vec2 p = UV*2.0-1.0;
	if (halo) {
		// Zero coverage keeps the original additive halo.
		ALPHA = 0.0;
		float d = dot(p,p);
		ALBEDO = vec3(1.0,0.39,0.075);
		ALBEDO *= (0.32*exp(-16.0*d)+0.08*exp(-3.2*d))*(1.0-smoothstep(0.55,1.0,d));
	} else {
		float h = 1.0-UV.y;
		float u = (p.x*0.31 - lean*h*h - sway*4.0*h*(1.0-h))/0.90;
		// Overlapping soft lobes for the amber mantle, white core and tip.
		float w = 0.044+0.105*(1.0-h);
		vec2 v = vec2(u/w,(h-0.41)*2.75);
		vec2 a = vec2(u/(w+0.038),(h-0.49)*2.7);
		float foot = smoothstep(0.05,0.28,h-2.6*u*u);
		float ends = foot*(1.0-smoothstep(0.91,1.0,h));
		float bloom = exp(-0.68*dot(a,a))*ends*(1.0-smoothstep(0.60,0.99,h));
		float body = exp(-1.06*dot(v,v))*ends;
		float tongue = exp(-u*u*650.0-(h-0.63)*(h-0.63)*14.0)*ends*(1.0-smoothstep(0.66,0.99,h));
		vec3 warm = vec3(0.92,0.23,0.016)*bloom + vec3(1.5,1.25,0.83)*body + vec3(0.86,0.57,0.22)*tongue;
		// Curve the blue mantle around the wick, fading before the quad ends.
		vec2 base = vec2(u/0.118,(h-0.166)/0.137);
		float blue = (1.0-smoothstep(0.18,1.38,dot(base,base)))
			*(1.0-smoothstep(0.105,0.30,h));
		float fade = level*(1.0-smoothstep(0.80,1.0,abs(p.x)));
		ALPHA = fade*mix(0.60*bloom,0.91,blue);
		ALBEDO = fade*mix(warm,vec3(0.26,0.63,1.08)+0.25*warm,blue);
	}
}
