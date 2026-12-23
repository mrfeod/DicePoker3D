shader_type canvas_item;

uniform float flame_level = 1.0;
varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	// Lit icons occupy the top row. Their moonlit renders are directly below.
	COLOR = tint * mix(texture(TEXTURE, UV + vec2(0.0, 0.5)), texture(TEXTURE, UV), flame_level);
}
