shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
#include "piece_shadow.gdshaderinc"
#include "table_shadow_uv.gdshaderinc"
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
	POSITION = vec4(table_shadow_uv(world)*2.0-1.0,0.0,1.0);
}

void fragment() {
	// Cache both sources even with the candle out. Flame drift is applied
	// separately to the wax silhouette in the receiving wood shader.
	ALBEDO = vec3(piece_visibility(world,false),piece_visibility(world,true),0.0);
}
