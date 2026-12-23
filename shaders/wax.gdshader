shader_type spatial;
render_mode cull_disabled, ambient_light_disabled;

#include "piece_shadow.gdshaderinc"
uniform float piece_opacity = 1.0;
uniform vec3 room_light;
uniform vec3 window_light;
uniform vec3 fire_light;
uniform vec4 wax_color : source_color = vec4(1.0, 0.737, 0.31, 1.0);
uniform float melt = 1.0;
uniform float heat = 0.0;
uniform float ember = 0.0;
uniform sampler2D transmission_map : filter_linear_mipmap, repeat_disable;
uniform sampler2D detail_map : filter_linear_mipmap, repeat_disable;
// Linear data from tools/bake_window.py: window irradiance, diffusion, window and fire visibility.
uniform sampler2D window_map : filter_linear_mipmap, repeat_disable;
// Open hemisphere, reflected window and reflected fire, in candle UVs.
uniform sampler2D bounce_map : filter_linear_mipmap, repeat_disable;
// WindowLight in Main.tscn, Compatibility renderer (sRGB).
const vec3 WINDOW_DIR = vec3(-0.451,0.667,0.593);
varying vec3 local_pos;
varying float exterior;
varying float outward;
varying float bowl;
varying float polish;
varying float flame_visibility;


void vertex() {
	local_pos = VERTEX;
	outward = smoothstep(0.03,0.11,dot(NORMAL.xz,VERTEX.xz));
	// The rolled perimeter touches the wood even where it dips into a joint.
	outward *= smoothstep(0.043,0.065,UV.y);
	exterior = outward*(1.0-smoothstep(0.33,0.42,VERTEX.y));
}

void fragment() {
	vec4 baked = texture(window_map,UV);
	vec3 daylight = baked.rgb;
	vec2 incoming = piece_light((MODEL_MATRIX*vec4(local_pos,1.0)).xyz,heat);
	vec3 amplitude = texture(bounce_map,UV).rgb;
	vec3 indirect = amplitude*amplitude;
	incoming = mix(vec2(1.0),incoming,piece_opacity);
	flame_visibility = baked.a*incoming.y;
	// The wick has a dedicated UV island on the modern mesh.
	float wick = step(0.88,UV.x)*step(0.87,UV.y);
	float edge = 1.0-clamp(dot(NORMAL,VIEW),0.0,1.0);
	// Wax transmits more warm light near the thin lip and molten center.
	float radius = length(local_pos.xz-vec2(0.008,-0.013));
	float warm = heat*(1.0-wick);
	// Baked optical path through the cup wall and its thicker runs.
	vec4 transmission = texture(transmission_map,UV);
	float pool = smoothstep(0.358,0.365,local_pos.y)*(1.0-smoothstep(0.067,0.087,radius))*(1.0-wick);
	bowl = smoothstep(0.34,0.365,local_pos.y)*(1.0-outward)*(1.0-wick);
	// Object-space perturbation of the smooth mesh normal. No screen derivatives.
	vec4 detail = texture(detail_map,UV);
	float density = (detail.a-0.5)*exterior;
	vec3 bump = (detail.rgb-0.5)*0.16*exterior*(1.0-wick);
	NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX)*mat3(MODEL_MATRIX)*bump*0.25);
	float rim = edge*edge;
	// Thin layers and rivulets catch the backlight along the candle wall.
	float drip = smoothstep(0.143,0.16,length(local_pos.xz))*smoothstep(-0.49,-0.42,local_pos.y);
	// Keep an amber tint in the melted wax after the flame goes out.
	float unlit = 1.0 - smoothstep(0.0,0.9,heat);
	float liquid = pool*melt;
	float residual = melt * unlit * (1.0-wick) * smoothstep(0.17,0.39,local_pos.y)
		* (1.0-smoothstep(0.02,0.19,radius));
	vec3 body = wax_color.rgb * (1.0 + density*vec3(0.055,0.075,0.10));
	ALBEDO = mix(body,vec3(0.026,0.012,0.006),wick);
	ALBEDO *= 1.0-min(1.0,warm)*min(1.0,transmission.r*1.28)*0.92;
	float solid = (1.0-wick)*(1.0-bowl);
	// Dim the moonlit wax as the flame fades, independently of cooling.
	ALBEDO *= 1.0 - (1.0-wick)*0.22*(1.0-clamp(heat,0.0,1.0));
	polish = 1.0 - solid*0.12;
	ROUGHNESS = mix(0.53-0.16*drip+0.055*density+solid*0.08,0.19,liquid);
	// Backlight the outer shell separately from the amber pool.
	// Shorter wavelengths attenuate faster through the wax.
	vec3 shell = vec3(1.65,1.48,1.36)*transmission.rgb*(1.0+0.07*rim);
	vec3 inner = mix(vec3(1.0,0.75,0.34),vec3(0.74,0.165,0.012),pool);
	EMISSION = warm*mix(shell,inner,bowl);
	// The molten surface reflects the wick, while the wall scatters its light.
	vec3 to_flame = vec3(0.003,0.52,-0.0237)-local_pos;
	vec3 reflected = reflect(-VIEW,NORMAL);
	float glint = max(dot(reflected,normalize(mat3(VIEW_MATRIX * MODEL_MATRIX)*to_flame)),0.0);
	EMISSION += warm*pool*vec3(0.69,0.64,0.46)*pow(glint,38.0);
	// The reflected window follows the camera and the baked light direction.
	vec3 ray = mat3(INV_VIEW_MATRIX)*reflected;
	float alignment = max(dot(ray,WINDOW_DIR),0.0);
	float spread = mix(0.56,1.6,smoothstep(0.22,0.78,transmission.a));
	float sheen = pow(alignment,10.0*spread);
	float window_reflection = (0.12*exterior+0.24*liquid*unlit)*sheen;
	EMISSION += vec3(0.32,0.095,0.009)*residual;
	// The last incandescent fibers recede toward the tip as the wick cools.
	float tip = smoothstep(0.453-0.049*ember,0.460,local_pos.y);
	float burning = clamp(heat,0.0,1.0);
	vec3 glow = mix(vec3(1.1,0.12*tip*ember,0.006),vec3(1.6,0.48*tip,0.025),burning);
	EMISSION += wick*tip*ember*glow;
	// Accumulate irradiance in linear space, including the occluded room fill.
	vec3 ambient = room_light*indirect.r;
	vec3 bounced = (window_light*indirect.g + fire_light*heat*indirect.b)*vec3(1.0,0.70,0.41);
	// The window contribution is independent of the runtime shadow pass.
	float visibility = daylight.b*incoming.x;
	vec3 light = window_light * visibility;
	EMISSION += window_reflection * light;
	// Direct and diffused irradiance already include static occluders.
	vec3 irradiance = mix(vec3(daylight.r),vec3(daylight.g),vec3(0.78,0.60,0.40));
	vec3 diffuse = ambient + bounced + window_light*incoming.x*irradiance;
	// Compatibility adds EMISSION in output space.
	EMISSION += ALBEDO * pow(max(diffuse,vec3(0.0)),vec3(1.0/2.2));
	vec3 sun = mat3(VIEW_MATRIX)*WINDOW_DIR;
	float highlight = max(dot(NORMAL,normalize(VIEW+sun)),0.0);
	float gloss = mix(16.0,110.0,1.0-ROUGHNESS);
	EMISSION += light*max(dot(NORMAL,sun),0.0)*polish*(0.0015*gloss)*pow(highlight,gloss);
}

// Only the moving flame needs the real-time light pass.
void light() {
	if (!LIGHT_IS_DIRECTIONAL) {
		float exposure = mix(0.085*(1.0-smoothstep(0.08,0.28,local_pos.y)),0.12,bowl);
		vec3 light = LIGHT_COLOR*(ATTENUATION*flame_visibility*exposure/PI);
		float nl = max(dot(NORMAL,LIGHT),0.0);
		float wrap = 0.28*outward;
		DIFFUSE_LIGHT += light*max(dot(NORMAL,LIGHT)+wrap,0.0)/(1.0+wrap);
		float nh = max(dot(NORMAL,normalize(VIEW+LIGHT)),0.0);
		float power = mix(16.0,110.0,1.0-ROUGHNESS);
		SPECULAR_LIGHT += light*nl*polish*(0.0015*power)*pow(nh,power);
	}
}
