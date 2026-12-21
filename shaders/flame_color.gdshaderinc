vec4 flame_color(vec2 p, float lean, float sway, float level) {
	float h = 0.5-0.5*p.y;
	float u = (p.x*0.31 - lean*h*h - sway*4.0*h*(1.0-h))/0.90;
	// Overlapping soft lobes for the amber mantle, white core and tip.
	float w = 0.044+0.105*(1.0-h);
	vec2 v = vec2(u/w,(h-0.41)*2.75);
	vec2 a = vec2(u/(w+0.038),(h-0.49)*2.7);
	float foot = smoothstep(0.05,0.28,h-2.6*u*u);
	float ends = foot*(1.0-smoothstep(0.91,1.0,h));
	float bloom = exp(-0.68*dot(a,a))*ends*(1.0-smoothstep(0.60,0.99,h));
	float body = exp(-1.06*dot(v,v))*ends;
	float tongue = exp(-u*u*650.0-(h-0.63)*(h-0.63)*14.0)*ends*(1.0-smoothstep(0.66,0.99,h));
	vec3 warm = vec3(0.92,0.23,0.016)*bloom + vec3(1.5,1.25,0.83)*body + vec3(0.86,0.57,0.22)*tongue;
	// Curve the blue mantle around the wick, fading before the quad ends.
	vec2 base = vec2(u/0.118,(h-0.166)/0.137);
	float blue = (1.0-smoothstep(0.18,1.38,dot(base,base)))
		*(1.0-smoothstep(0.105,0.30,h));
	float fade = level*(1.0-smoothstep(0.80,1.0,abs(p.x)));
	float alpha = fade*mix(0.60*bloom,0.91,blue);
	vec3 rgb = fade*mix(warm,vec3(0.26,0.63,1.08)+0.25*warm,blue);
	return vec4(rgb,alpha);
}
