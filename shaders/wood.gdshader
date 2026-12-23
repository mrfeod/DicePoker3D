shader_type spatial;
render_mode cull_disabled;
uniform float piece_opacity = 1.0;
global uniform float candle_time;
#include "candle_shadow.gdshaderinc"
#include "piece_shadow.gdshaderinc"
#include "table_shadow_uv.gdshaderinc"
uniform sampler2D table_shadow : filter_linear, repeat_disable;
uniform bool table_cached = false;
uniform sampler2D board_light : filter_linear_mipmap, repeat_disable;
varying vec2 visibility_map;
varying vec2 falloff;
uniform sampler2D surface : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief_map : filter_linear_mipmap_anisotropic, repeat_enable;
global uniform vec4 hd_flame;
uniform vec2 candle_base;

varying vec3 world_point;
varying vec3 plume;
varying float window_glint;
varying float joint_depth;
varying float contact;
varying float fresnel;
varying float polish;

void vertex() {
	plume = (VIEW_MATRIX*vec4(hd_flame.xyz,1.0)).xyz;
	world_point = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
}

void fragment() {
	// Refract the boards behind the rising hot air without a screen copy.
	vec2 uv = UV;
	if (hd_flame.w > 0.0) {
		vec2 offset = VERTEX.xy*(plume.z/VERTEX.z)-plume.xy;
		float air = hd_flame.w*(1.0-smoothstep(0.04,0.34,abs(offset.x))) *
			smoothstep(0.28,0.56,offset.y)*(1.0-smoothstep(0.6,1.5,offset.y));
		if (air > 0.0) uv += 0.00056*air*sin(offset.y*18.0-candle_time*8.0)*vec2(0.5,1.0);
	}
	vec3 wood = texture(surface, uv, 1.45).rgb;
	vec3 grain = texture(relief_map, uv, 0.8).rgb;
	float rounded = UV2.y * (1.0-smoothstep(10.0,16.0,UV2.x));
	joint_depth = mix(grain.b,1.0-smoothstep(0.0,12.0,UV2.x),rounded);
	vec2 slope = (grain.xy - 0.5) * 1.55;
	// Worn edges expose lighter wood where the varnish has rubbed off.
	float bevel = smoothstep(0.14,0.48,abs(slope.x)) * (1.0-joint_depth);
	// Keep the painted bevel only where the distant boards are flat.
	bevel *= 1.0-rounded;
	wood = mix(wood,wood*1.32 + vec3(0.13,0.066,0.028),bevel);
	// Keep fine grain subtle while retaining the bevels.
	slope *= mix(1.15,1.2,smoothstep(0.08,0.45,length(slope)));
	// The mesh already turns the normal across the rounded shoulder.
	slope.x *= (1.0-rounded) * (1.0-0.7*max(bevel,joint_depth));
	slope.y *= 1.0-0.65*rounded;
	NORMAL = normalize(NORMAL + TANGENT*slope.x + BINORMAL*slope.y);
	float worn = smoothstep(0.035,0.36,wood.g);
	// Soft reflection of the tall window across the polished grain.
	vec3 ray = mat3(INV_VIEW_MATRIX) * reflect(-VIEW,NORMAL);
	vec2 delta = (ray.zy - vec2(-0.31,0.55)) * vec2(7.5,4.0);
	window_glint = exp(-dot(delta,delta)) * smoothstep(0.4,0.8,-ray.x);
	ROUGHNESS = mix(0.72,0.32,max(worn,bevel)) + 0.14*bevel + 0.22*rounded + 0.23*joint_depth;
	// View-dependent terms are identical for the window and candle.
	float edge = 1.0 - max(dot(NORMAL,VIEW),0.0);
	float edge2 = edge*edge;
	fresnel = 0.035 + 0.48*edge2*edge2*edge;
	polish = 1.0 - smoothstep(0.32,0.72,ROUGHNESS);
	// Shade the wood itself so the contact shadow cannot slice through recessed wax.
	vec4 baked = texture(board_light,world_point.xz/40.0+0.5);
	falloff = baked.rg*vec2(1.28,2.0);
	vec2 shadow_uv = table_shadow_uv(world_point);
	vec2 pieces = vec2(1.0);
	if (table_cached && all(lessThan(abs(shadow_uv-0.5),vec2(0.499)))) {
		pieces = texture(table_shadow,shadow_uv).rg;
	} else if (pieces_present) {
		pieces = piece_light(world_point,hd_flame.w);
	}
	pieces = mix(vec2(1.0),pieces,piece_opacity);
	visibility_map = candle_visibility(world_point,hd_flame)*pieces;
	contact = baked.b*mix(0.56,1.0,smoothstep(0.56,1.19,distance(world_point.xz,candle_base)));
	ALBEDO = contact * wood * (1.0 - joint_depth*0.94);
	// Warm bounce from the translucent foot of the candle.
	EMISSION = hd_flame.w * ALBEDO * vec3(0.52,0.24,0.075) * baked.a;
}

void light() {
	vec3 h = normalize(LIGHT+VIEW);
	float nl = max(dot(NORMAL,LIGHT),0.0);
	float nh = max(dot(NORMAL,h),0.0);
	float transmission = LIGHT_IS_DIRECTIONAL ? visibility_map.x : visibility_map.y;
	float incident = ATTENUATION*transmission*(LIGHT_IS_DIRECTIONAL ? 1.0 : 2.25);
	float visibility = incident*(LIGHT_IS_DIRECTIONAL ? falloff.x : falloff.y);
	// Keep the board hue near Classic while retaining colored reflections.
	float intensity = dot(LIGHT_COLOR, vec3(0.2126,0.7152,0.0722));
	vec3 radiance = mix(vec3(intensity),LIGHT_COLOR,0.28) * visibility / PI;
	// Keep the flame reflection visible where diffuse light is softened.
	float power = mix(18.0,86.0,polish);
	float sheen = (power+2.0)*0.125*pow(nh,power) + 1.2*pow(nh,9.0);
	float reflected = visibility;
	if (LIGHT_IS_DIRECTIONAL) {
		sheen += window_glint*6.0;
	} else {
		reflected = mix(visibility,incident,0.72*smoothstep(1.6,4.2,distance(world_point.xz,hd_flame.xz)));
	}
	DIFFUSE_LIGHT += radiance * nl;
	SPECULAR_LIGHT += contact * LIGHT_COLOR * (1.0-joint_depth) * reflected * nl * fresnel * sheen * (0.12+polish) / PI;
}
