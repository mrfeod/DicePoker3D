shader_type canvas_item;

uniform float window_scale = 1.0;
uniform float flame_level = 1.0;
uniform vec2 candle_direction = vec2(-0.6,-0.9);
uniform vec2 window_direction = vec2(0.9,-0.25);
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec2 tile = UV*8.0;
	vec2 p = fract(tile)-0.5;
	vec4 base = texture(TEXTURE,UV);
	float pixel = fwidth(p.x);
	vec3 moon = vec3(0.63,0.72,0.87);
	// Keep the candle contribution intact when reducing the cool fill.
	vec3 rgb = base.rgb*(moon*sqrt(window_scale)+(1.0-moon)*flame_level);
	// Shift the bevel toward the window as the candle fades.
	vec2 bevel = sign(p)*smoothstep(vec2(0.31),vec2(0.47),abs(p));
	float side = dot(bevel,normalize(window_direction)-normalize(candle_direction));
	rgb += (1.0-flame_level)*side*window_scale*vec3(0.052,0.058,0.065);
	// All pip centers lie on the same grid. The dark ink selects occupied cells.
	vec2 d = p*1.06;
	d -= round(d/0.188)*0.188;
	float r = length(d);
	float aa = max(0.004,pixel*0.53);
	float ring = smoothstep(0.024-aa,0.043+aa,r)*(1.0-smoothstep(0.046-aa,0.059+aa,r));
	float ink = 1.0-smoothstep(0.10,0.38,base.r);
	vec2 inward = -d/max(r,0.001);
	float sky = smoothstep(0.1,0.85,dot(inward,normalize(window_direction)));
	float fire = smoothstep(0.1,0.85,dot(inward,normalize(candle_direction)));
	rgb += ink*ring*(vec3(0.15,0.18,0.22)*sky*window_scale+vec3(0.32,0.235,0.14)*fire*flame_level);
	COLOR = tint*vec4(rgb,base.a);
}
