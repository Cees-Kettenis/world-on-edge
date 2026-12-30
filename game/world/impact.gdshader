shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
varying float road;
varying float seed;
void vertex() {
	road = INSTANCE_CUSTOM.x;
	seed = INSTANCE_CUSTOM.y;
}
void fragment() {
	vec2 p = UV * 2. - 1.;
	float a = atan(p.y, p.x) + seed;
	float grain = fract(sin(dot(floor(p * 38.), vec2(21.13, 7.61))) * 1024.);
	float r = length(p) + .04*sin(a*9.) + .03*sin(a*17.) + .035*grain;
	float lip = smoothstep(.32, .43, r) * (1. - smoothstep(.43, .57, r));
	float cracks = 1. - smoothstep(.01, .07, abs(sin(a*5. + 1.2*sin(r*23.))));
	vec3 dirt = mix(vec3(.135,.083,.042), vec3(.18,.17,.15), road);
	ALBEDO = mix(vec3(.024,.018,.016), dirt * (.75 + .5*grain), lip);
	ALPHA = max(.81 * (1. - smoothstep(.36, .74, r)), cracks * road * .86 * (1. - smoothstep(.62,.98,r)));
}
