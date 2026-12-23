#include "candle_shadow.gdshaderinc"
#include "piece_shadow.gdshaderinc"
varying vec2 incoming;
uniform float window_scale = 1.0;
uniform sampler2D surface : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float relief = 0.4;
uniform float gloss = 0.5;
uniform int die_index = 0;
uniform float metal = 0.0;

// The hand bake uses a directional key instead of the tabletop point light.
uniform vec3 window_dir;
uniform vec3 bake_direction;
global uniform vec4 hd_flame;
uniform bool hand_bake = false;
varying vec3 local_window;
varying vec3 local_candle;
varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;
	if (metal == 0.0) {
		vec3 key = hand_bake ? bake_direction : hd_flame.xyz-MODEL_MATRIX[3].xyz;
		local_window = normalize(window_dir * mat3(MODEL_MATRIX));
		local_candle = normalize(key * mat3(MODEL_MATRIX));
	}
}

// Nearest pip in face coordinates. Face order matches DieFaces.NORMALS.
vec2 pip_offset(vec2 p, int face) {
	const float spacing = 0.188;
	if (face == 1) return p;
	if (face == 2 || face == 3) {
		vec2 d = p - vec2(dot(p,vec2(1.0)) < 0.0 ? -spacing : spacing);
		return face == 3 && dot(p,p) < dot(d,d) ? p : d;
	}
	vec2 d = abs(p) - vec2(spacing);
	if (face == 5 && dot(p,p) < dot(d,d)) return p;
	if (face == 6 && abs(p.y) < spacing*0.5) d.y = abs(p.y);
	return d * mix(vec2(-1.0),vec2(1.0),step(vec2(0.0),p));
}

// The inner wall opposite the source catches light. Leave the center black.
float crescent(vec3 light_dir, vec3 face_normal, vec3 inward) {
	float facing = smoothstep(0.0,0.4,dot(face_normal,light_dir));
	return facing*smoothstep(0.04,0.72,dot(inward,light_dir));
}

#ifdef PIECE_FADE
uniform float piece_opacity = 1.0;
#endif

void fragment() {
#ifdef PIECE_FADE
	ALPHA = piece_opacity;
#endif
	vec3 world = (MODEL_MATRIX*vec4(local_pos,1.0)).xyz;
	vec3 world_normal = mat3(INV_VIEW_MATRIX)*NORMAL;
	incoming = vec2(1.0);
	if (!hand_bake) {
		incoming = candle_visibility(world,hd_flame.xz)*piece_light(world+0.075*world_normal,hd_flame.w);
	}
	vec3 p = local_pos;
	vec3 a = abs(p);
	bool side = a.x > max(a.y,a.z);
	bool top = !side && a.y > a.z;
	int face = side ? (p.x > 0.0 ? 3 : 4) : (top ? (p.y > 0.0 ? 2 : 5) : (p.z > 0.0 ? 1 : 6));
	vec3 u = side ? vec3(0,0,-sign(p.x)) : vec3(top ? 1.0 : sign(p.z),0,0);
	vec3 v = top ? vec3(0,0,-sign(p.y)) : vec3(0,1,0);
	vec2 point = vec2(dot(p,u),dot(p,v));
	// Match the hand atlas. Leave a gutter around every face for filtering.
	int tile = die_index*6 + face-1;
	vec2 bone_uv = (vec2(float(tile%8),float(tile/8))+0.5+point*0.88)/8.0;
	vec3 packed_map = texture(relief_map,metal > 0.0 ? UV : bone_uv).rgb;
	vec3 detail = packed_map - 0.5;
	if (metal == 0.0) detail.b = min(packed_map.b-0.94,0.0);
	vec2 slope = detail.xy * relief;
	if (metal > 0.0) NORMAL = normalize(NORMAL + TANGENT*slope.x + BINORMAL*slope.y);
	float edge = 1.0-clamp(dot(NORMAL,VIEW),0.0,1.0);
	float cavity = max(-detail.b,0.0);
	ROUGHNESS = clamp(1.0-gloss + 0.36*cavity - 0.12*detail.b,0.18,0.86);
	if (metal > 0.0) {
		// Approximate the reflected window and warm interior on the stamped metal.
		vec3 ray = mat3(INV_VIEW_MATRIX) * reflect(-VIEW,NORMAL);
		float window = smoothstep(0.58,0.95,dot(ray,normalize(vec3(-0.65,0.65,-0.4))));
		window *= 0.35+0.65*smoothstep(0.0,0.12,abs(ray.x+0.65));
		float sky = window_scale*smoothstep(-0.25,0.45,ray.y);
		vec3 gold = texture(surface,UV).rgb * vec3(1.04,1.04,1.15) * (1.0 - cavity*1.1);
		ALBEDO = gold;
		METALLIC = metal;
		// Cool room fill. At grazing angles the window reflection loses some gold tint.
		vec3 reflected = mix(gold,vec3(dot(gold,vec3(0.30,0.59,0.11))),0.24+0.55*edge);
		EMISSION = gold*vec3(0.042,0.044,0.055)
			+ reflected*(sky*vec3(0.06,0.095,0.19) + edge*edge*vec3(0.17,0.21,0.28)
			+ window_scale*incoming.x*window*vec3(0.54,0.74,1.0));
	} else {
		vec2 d = pip_offset(point,face);
		float r = length(d);
		float aa = clamp(0.5*fwidth(r),0.001,0.03);
		float pip = 1.0-smoothstep(0.061-aa,0.061+aa,r);
		// Concave inked bowls with a softly rounded shoulder.
		float bowl = 1.0-smoothstep(0.052,0.079,r);
		vec3 dent = (u*d.x+v*d.y)*bowl*13.0;
		float fade = 1.0-smoothstep(0.32,0.49,max(abs(point.x),abs(point.y)));
		vec3 grain = (u*slope.x + v*slope.y)*fade;
		vec3 ivory = vec3(1.0,0.965,0.835)*packed_map.b;
		vec3 color = mix(vec3(0.97,0.88,0.67),ivory,0.78*fade);
		NORMAL = normalize(NORMAL + mat3(VIEW_MATRIX*MODEL_MATRIX)*(grain*(1.0-pip)-dent));
		vec3 bone = color * vec3(0.87,0.84,0.80) * (1.0-0.32*cavity);
		ALBEDO = mix(bone,vec3(0.018,0.012,0.009),pip);
		if (!hand_bake && r < 0.061+aa) {
			vec3 face_normal = cross(u,v);
			vec3 inward = -(u*d.x+v*d.y)/max(r,0.001);
			float arc = smoothstep(0.026-aa,0.046,r)*(1.0-smoothstep(0.047,0.059+aa,r))*pip;
			float moon = crescent(local_window,face_normal,inward);
			float fire = crescent(local_candle,face_normal,inward)*hd_flame.w;
			EMISSION = arc*(vec3(0.15,0.18,0.22)*moon*incoming.x*window_scale + vec3(0.32,0.235,0.14)*fire*incoming.y);
		}
		ROUGHNESS = mix(ROUGHNESS,0.63,pip);
		SPECULAR = mix(0.34,0.16,pip);
	}
}

// Keep illumination from the other source when a light is occluded.
void light() {
	float visibility = LIGHT_IS_DIRECTIONAL ? incoming.x : incoming.y;
	vec3 energy = LIGHT_COLOR * (ATTENUATION*visibility*(LIGHT_IS_DIRECTIONAL ? 1.0 : 2.1)/PI);
	float nl = max(dot(NORMAL,LIGHT),0.0);
	float nh = max(dot(NORMAL,normalize(VIEW+LIGHT)),0.0);
	// Broad amber reflection from the candlelit room beneath the sharp flame glint.
	// Use the same distance attenuation, shadow visibility and fade as the glint.
	if (metal > 0.0 && !LIGHT_IS_DIRECTIONAL) {
		float broad = (0.24+0.76*nl)*(0.38+0.62*nh*nh);
		SPECULAR_LIGHT += energy*ALBEDO*metal*vec3(0.68,0.96,0.65)*broad;
	}
	float power = 2.0/max(0.008,pow(ROUGHNESS,4.0))-2.0;
	DIFFUSE_LIGHT += energy*nl*(1.0-metal);
	vec3 spec = mix(vec3(0.018),ALBEDO,metal);
	SPECULAR_LIGHT += energy*nl*spec * (hand_bake && metal == 0.0 ? smoothstep(0.04,0.18,ALBEDO.r) : 1.0)*((power+2.0)*0.125)*pow(nh,power);
}
