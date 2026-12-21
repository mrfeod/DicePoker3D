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
	vec4 original = texture(TEXTURE,UV);
	// Phase stays at zero until hover. Start at the resting split, moving up.
	float split = 0.34 - 0.52*sin(phase*2.4);
	vec2 normal = vec2(0.6,0.8);
	float diagonal = smoothstep(-0.16,0.16,dot(p,normal)-split*normal.y);
	// The animated classic frame supplies the only silhouette on both sides.
	vec3 rgb = mix(original.rgb,modern.rgb,classic ? 1.0-diagonal : diagonal);
	float alpha = opacity*original.a;
	COLOR = vec4(rgb*alpha,alpha);
}
