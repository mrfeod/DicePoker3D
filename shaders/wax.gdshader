shader_type spatial;
render_mode cull_disabled;

#include "piece_shadow.gdshaderinc"
uniform float window_scale = 1.0;
uniform vec4 wax_color : source_color = vec4(1.0, 0.737, 0.31, 1.0);
uniform float melt = 1.0;
uniform float heat = 0.0;
uniform float ember = 0.0;
uniform sampler2D grain_map : filter_linear_mipmap, repeat_disable;
// Linear data from tools/bake_window.py: wrapped diffuse, scattering, visibility.
uniform sampler2D window_map : filter_linear_mipmap, repeat_disable;
// WindowLight in Main.tscn, Compatibility renderer (sRGB).
const vec3 WINDOW_LIGHT = vec3(0.60,0.77,1.0)*0.49*1.35;
const vec3 WINDOW_DIR = vec3(-0.451,0.667,0.593);
varying vec3 local_pos;
varying vec3 grain_weights;
varying float exterior;
varying float outward;
varying float bowl;
varying float polish;
varying float flame_visibility;


void vertex() {
	local_pos = VERTEX;
	vec3 w = NORMAL*NORMAL;
	w *= w;
	grain_weights = w / max(dot(w,vec3(1.0)),0.001);
	outward = smoothstep(0.03,0.11,dot(NORMAL.xz,VERTEX.xz));
	// The rolled perimeter touches the wood even where it dips into a joint.
	outward *= smoothstep(0.043,0.065,UV.y);
	exterior = outward*(1.0-smoothstep(0.33,0.42,VERTEX.y));
}

void fragment() {
	vec4 baked = texture(window_map,UV);
	vec3 daylight = baked.rgb;
	vec2 incoming = piece_light((MODEL_MATRIX*vec4(local_pos,1.0)).xyz,heat);
	flame_visibility = mix(0.36,1.0,baked.a)*incoming.y;
	float contact = 1.0-smoothstep(0.036,0.052,UV.y);
	daylight.g *= 1.0-contact;
	// Occlusion in the concave transition from the wall to the puddle.
	float foot = smoothstep(0.078,0.098,UV.y)*(1.0-smoothstep(0.103,0.131,UV.y));
	daylight.g *= 1.0-0.65*foot;
	// The wick has a dedicated UV island on the modern mesh.
	float wick = step(0.88,UV.x)*step(0.87,UV.y);
	float edge = 1.0-clamp(dot(NORMAL,VIEW),0.0,1.0);
	// Wax transmits more warm light near the thin lip and molten center.
	float radius = length(local_pos.xz-vec2(0.008,-0.013));
	float warm = heat*(1.0-wick);
	float lip = exp(-6.4*max(0.0,0.46-local_pos.y));
	float pool = smoothstep(0.358,0.365,local_pos.y)*(1.0-smoothstep(0.067,0.087,radius))*(1.0-wick);
	bowl = smoothstep(0.34,0.365,local_pos.y)*(1.0-outward)*(1.0-wick);
	// Project broad color variations continuously across the UV seams.
	vec3 p = local_pos*0.92+0.5;
	vec2 grain = grain_weights.x*texture(grain_map,p.zy).rg
		+ grain_weights.y*texture(grain_map,p.xz).rg
		+ grain_weights.z*texture(grain_map,p.xy).rg;
	float density = (grain.r-0.5)*exterior;
	// Surface gradient bump in view space, independent of UV seams and mesh scale.
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 u = cross(dy,NORMAL);
	vec3 v = cross(NORMAL,dx);
	float det = dot(dx,u);
	vec3 slope = dFdx(grain.g)*u + dFdy(grain.g)*v;
	float bump = 0.00085*length(MODEL_MATRIX[0].xyz)*exterior*(1.0-wick);
	NORMAL = normalize(NORMAL - bump*sign(det)*slope/max(abs(det),1e-8));
	float rim = edge*edge;
	// Thin layers and rivulets catch the backlight along the candle wall.
	float thin_wall = outward*(1.0-smoothstep(0.13,0.175,radius));
	float drip = smoothstep(0.143,0.16,length(local_pos.xz))*smoothstep(-0.49,-0.42,local_pos.y);
	// Keep an amber tint in the melted wax after the flame goes out.
	float unlit = 1.0 - smoothstep(0.0,0.9,heat);
	float liquid = pool*melt;
	float residual = melt * unlit * (1.0-wick) * smoothstep(0.17,0.39,local_pos.y)
		* (1.0-smoothstep(0.02,0.19,radius));
	vec3 body = wax_color.rgb * (1.0 + density*vec3(0.055,0.075,0.10));
	ALBEDO = mix(body,vec3(0.026,0.012,0.006),wick);
	ALBEDO *= 1.0-min(1.0,warm)*min(1.0,lip*1.28)*0.92;
	float solid = (1.0-wick)*(1.0-bowl);
	// Dim the moonlit wax as the flame fades, independently of cooling.
	ALBEDO *= 1.0 - (1.0-wick)*0.22*(1.0-clamp(heat,0.0,1.0));
	polish = 1.0 - solid*0.12;
	ROUGHNESS = mix(0.53-0.16*drip+0.055*density+solid*0.08,0.19,liquid);
	// Backlight the outer shell separately from the amber pool.
	float transmission = 0.055 + lip*(0.68+0.13*rim);
	vec3 shell = vec3(1.0,0.49,0.065)*transmission;
	shell += vec3(0.47,0.32,0.068)*(0.7*outward+0.3*thin_wall)*smoothstep(0.22,0.39,local_pos.y);
	vec3 inner = mix(vec3(0.86,0.395,0.054),vec3(0.74,0.165,0.012),pool);
	EMISSION = warm*mix(shell,inner,bowl);
	// Warm scattered light on the outer wall, fading toward the bright lip.
	EMISSION += vec3(0.112,0.052,0.009)*warm*outward*(1.0-lip);
	// The molten surface reflects the wick, while the wall scatters its light.
	vec3 to_flame = vec3(0.003,0.52,-0.0237)-local_pos;
	vec3 reflected = reflect(-VIEW,NORMAL);
	float glint = max(dot(reflected,normalize(mat3(VIEW_MATRIX * MODEL_MATRIX)*to_flame)),0.0);
	EMISSION += warm*pool*vec3(0.69,0.64,0.46)*pow(glint,38.0);
	// A broad window reflected in the rounded ridges of cooled wax.
	vec3 ray = mat3(INV_VIEW_MATRIX)*reflected;
	float strip = smoothstep(0.82,0.998,dot(ray,normalize(vec3(-0.46,0.3,-0.84))));
	// A narrower vertical reflection picks out the contours of the barrel.
	vec2 window = vec2(0.25,0.97);
	float alignment = dot(ray.xz,normalize(window))/max(length(ray.xz),0.001);
	// Vary the width and peak together across the matte wax.
	float spread = max(0.0,1.0-alignment);
	float scatter = mix(0.56,1.6,smoothstep(0.22,0.78,grain.g));
	float sheen = 0.048/(1.0+10.0*spread) + 0.072/(scatter+95.0*spread);
	vec3 window_reflection = vec3(1.0,0.94,0.80)*sheen*exterior*smoothstep(0.2,0.6,length(ray.xz));
	// The window still reflects off liquid wax after the flame goes out.
	window_reflection += liquid*unlit*vec3(0.17,0.20,0.24)*(strip+0.55*rim);
	// Soft ambient transmission through the wax, including the inner wall.
	vec3 world_normal = mat3(INV_VIEW_MATRIX) * NORMAL;
	float bounce = 0.5 + 0.5*dot(world_normal,normalize(vec3(0.42,0.35,0.84)));
	EMISSION += vec3(0.32,0.095,0.009)*residual;
	// The last incandescent fibers recede toward the tip as the wick cools.
	float tip = smoothstep(0.453-0.049*ember,0.460,local_pos.y);
	float burning = clamp(heat,0.0,1.0);
	vec3 glow = mix(vec3(1.1,0.12*tip*ember,0.006),vec3(1.6,0.48*tip,0.025),burning);
	EMISSION += wick*tip*ember*glow;
	EMISSION += ALBEDO * (1.0-wick) *
		(0.115 + window_scale*(0.21*bounce*bounce + 0.075*rim));
	window_reflection += vec3(0.04,0.038,0.025)*strip*polish*(1.0-wick)*(0.38+rim+drip);
	// The window contribution is independent of the runtime shadow pass.
	float visibility = mix(0.38,1.0,daylight.b)*incoming.x;
	float film = 1.0-smoothstep(-0.49,-0.477,local_pos.y);
	vec3 light = window_scale * WINDOW_LIGHT * mix(visibility,1.0,0.32*film);
	EMISSION += window_reflection * window_scale * dot(WINDOW_LIGHT,vec3(0.30,0.59,0.11))*2.6*visibility;
	EMISSION += ALBEDO * light * (daylight.r + vec3(1.85,1.15,0.80)*daylight.g);
	vec3 sun = mat3(VIEW_MATRIX)*WINDOW_DIR;
	float highlight = max(dot(NORMAL,normalize(VIEW+sun)),0.0);
	float gloss = mix(16.0,110.0,1.0-ROUGHNESS);
	EMISSION += light*max(dot(NORMAL,sun),0.0)*polish*(0.0015*gloss)*pow(highlight,gloss);
	// The board edges shield the submerged wax from the window and flame.
	float recess = smoothstep(0.005,0.044,-0.5-local_pos.y);
	EMISSION *= (1.0-0.32*contact-0.25*foot)*(1.0-0.72*recess);
	ALBEDO *= 1.0-0.72*recess;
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
