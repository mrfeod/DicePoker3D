shader_type canvas_item;

uniform sampler2D unlit : source_color, filter_linear_mipmap, repeat_disable;
uniform float flame_level = 1.0;
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	COLOR = tint * mix(texture(unlit,UV),texture(TEXTURE,UV),flame_level);
}
