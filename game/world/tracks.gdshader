shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float clock;
uniform int region;
varying float opacity;
varying float phase;
void vertex(){
	vec2 delta = INSTANCE_CUSTOM.xy;
	vec2 forward = normalize(delta);
	vec2 right = vec2(forward.y, -forward.x);
	// The otherwise unused translation height holds track width.
	float width = MODEL_MATRIX[3].y;
	VERTEX.xz = right * (width * VERTEX.x) + delta * .5 + (delta + forward * .02) * VERTEX.z;
	VERTEX.y = .016 - width;
	opacity = 1. - smoothstep(2., 10., clock - INSTANCE_CUSTOM.z);
	phase = INSTANCE_CUSTOM.w;
}
void fragment(){
	float tread = abs(abs(UV.x - .5) - .315);
	float ribs = smoothstep(.38, .62, fract(phase + UV.y * 4. + tread*2.));
	ALBEDO = region == 2 ? vec3(.075,.084,.113) : vec3(.039,.023,.013);
	ALPHA = opacity * (1.-smoothstep(.044,.11,tread))*(.24+.12*ribs);
}
