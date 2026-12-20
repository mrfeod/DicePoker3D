shader_type spatial;
render_mode cull_disabled;

uniform vec4 wax_color : source_color = vec4(0.96, 0.76, 0.43, 1.0);
uniform float melt = 1.0;
uniform float heat = 0.0;
varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	// The wick has a dedicated UV island on the modern mesh.
	float wick = step(0.88,UV.x)*step(0.87,UV.y);
	float edge = 1.0-clamp(dot(NORMAL,VIEW),0.0,1.0);
	// Wax transmits more warm light near the thin lip and molten center.
	float radius = length(local_pos.xz-vec2(0.008,-0.013));
	float warm = heat*(1.0-wick);
	float lip = exp(-6.4*max(0.0,0.46-local_pos.y));
	float pool = smoothstep(0.358,0.365,local_pos.y)*(1.0-smoothstep(0.067,0.087,radius))*(1.0-wick);
	float rim = edge*edge;
	// Thin layers and rivulets catch the backlight along the candle wall.
	float wall = smoothstep(0.08,0.12,radius);
	float thickness = (1.0-smoothstep(0.115,0.155,radius))*wall;
	float drip = smoothstep(0.143,0.16,length(local_pos.xz))*smoothstep(-0.49,-0.42,local_pos.y);
	// Keep an amber tint in the melted wax after the flame goes out.
	float unlit = 1.0 - smoothstep(0.0,0.9,heat);
	float residual = melt * unlit * (1.0-wick) * smoothstep(0.17,0.39,local_pos.y)
		* (1.0-smoothstep(0.02,0.19,radius));
	vec3 body = wax_color.rgb * mix(vec3(1.0),vec3(1.0,0.78,0.48),unlit);
	ALBEDO = mix(body,vec3(0.026,0.012,0.006),wick);
	ALBEDO *= 1.0-min(1.0,warm)*min(1.0,lip*1.28+pool*0.35)*0.92;
	ROUGHNESS = mix(0.52-0.18*drip,0.19,pool*melt);
	SPECULAR = mix(0.13,0.23,min(1.0,warm));
	EMISSION = warm * (vec3(0.41,0.145,0.022)*lip +
		vec3(0.41,0.215,0.074)*sqrt(lip)*(0.96+rim) +
		vec3(0.15,0.084,0.022)*pool +
		vec3(0.075,0.044,0.018)*thickness*(0.55+rim) +
		vec3(0.13,0.075,0.021)*drip*(0.45+rim) +
		vec3(0.16,0.084,0.012)*(1.0-lip)*wall*0.87);
	// The molten surface reflects the wick, while the wall scatters its light.
	vec3 to_flame = vec3(0.003,0.5875,-0.0237)-local_pos;
	vec3 reflected = reflect(-VIEW,NORMAL);
	float glint = max(dot(reflected,normalize(mat3(VIEW_MATRIX * MODEL_MATRIX)*to_flame)),0.0);
	EMISSION += warm*pool*vec3(0.84,0.78,0.57)*pow(glint,38.0);
	// A broad window reflected in the rounded ridges of cooled wax.
	vec3 ray = mat3(INV_VIEW_MATRIX)*reflected;
	float strip = smoothstep(0.82,0.998,dot(ray,normalize(vec3(-0.46,0.3,-0.84))));
	// Soft ambient transmission through the unlit wax, including the inner wall.
	vec3 world_normal = mat3(INV_VIEW_MATRIX) * NORMAL;
	float bounce = 0.5 + 0.5*dot(world_normal,normalize(vec3(0.42,0.35,0.84)));
	EMISSION += vec3(0.32,0.095,0.009)*residual;
	EMISSION += ALBEDO * (1.0-wick) * unlit *
		(0.055 + 0.24*bounce*bounce + 0.055*rim);
	EMISSION += vec3(0.075,0.085,0.10)*strip*(1.0-wick)*(0.45+0.55*min(warm,1.0))*(0.38+rim+drip);
}
