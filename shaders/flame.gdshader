shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
global uniform float candle_time;

#include "res://shaders/flame_color.gdshaderinc"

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
		float height = 0.94 + 0.026*(0.55*sin(candle_time*3.16)+0.28*sin(candle_time*5.7)+0.17*sin(candle_time*8.4));
		view_pos += VIEW_MATRIX[1].xyz * (1.0-UV.y) * height * level;
		view_pos.x += VERTEX.x*sqrt(level);
		// Keep the front of the flame visible over the curved wick.
		view_pos *= 1.0 - 0.085/max(-view_pos.z,1.0);
		lean = dot(INV_VIEW_MATRIX[0].xz,drift)*0.39;
		sway = 0.008*sin(candle_time*4.1);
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
		vec4 flame = flame_color(p,lean,sway,level);
		ALPHA = flame.a;
		ALBEDO = flame.rgb;
	}
}
