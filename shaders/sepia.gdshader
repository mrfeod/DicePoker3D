shader_type canvas_item;

void fragment() {
	float brightness = dot(COLOR.rgb, vec3(0.299, 0.587, 0.114));
	COLOR.rgb = brightness * vec3(1.14, 0.88, 0.53);
}
