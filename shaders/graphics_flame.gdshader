shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
#include "res://shaders/flame_color.gdshaderinc"

uniform float phase = 0.0;
uniform bool classic = false;
varying float opacity;

void vertex() {
	opacity = COLOR.a;
}

void fragment() {
	// Align the old sprite's wick and tip with the procedural flame.
	vec2 p = UV*2.0-1.0;
	vec2 q = p*vec2(1.15,1.0);
	float lean = 0.04*sin(phase*3.16)+0.018*sin(phase*5.7);
	vec4 modern = flame_color(q,lean,0.008*sin(phase*4.1),1.0);
	modern.rgb += vec3(0.38,0.12,0.02)*exp(-3.5*dot(q,q));
	// Sample the animated sprite in square cells, including its outer edge.
	vec2 cell = (floor(UV*14.0)+0.5)/14.0;
	vec4 pixel = textureLod(TEXTURE,cell,0.0);
	pixel = floor(pixel*5.0+0.5)/5.0;
	vec2 normal = vec2(0.6,0.8);
	// At rest keep the diagonal split. On hover sweep past both corners and back.
	const float sweep = 2.0;
	const float extent = 1.4 + 0.16;
	float start = acos(0.34*normal.y/extent);
	float split = extent*cos(start+PI*phase/sweep);
	float diagonal = smoothstep(-0.16,0.16,dot(p,normal)-split);
	// Keep the smooth sprite mask on the HD side. Blend premultiplied colors.
	float mask = texture(TEXTURE,UV).a;
	vec4 hd = vec4(modern.rgb*mask,mask);
	COLOR = opacity*mix(vec4(pixel.rgb*pixel.a,pixel.a),hd,classic ? 1.0-diagonal : diagonal);
}
