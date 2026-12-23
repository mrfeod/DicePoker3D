shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
#include "piece_shadow.gdshaderinc"
#include "table_shadow_uv.gdshaderinc"
global uniform vec4 hd_flame;
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	POSITION = vec4(table_shadow_uv(world)*2.0-1.0,0.0,1.0);
}

void fragment() {
	ALBEDO = vec3(piece_visibility(world,false), hd_flame.w > 0.0 ? piece_visibility(world,true) : 1.0, 0.0);
}
