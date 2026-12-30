shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform bool structure;
uniform bool road;
void fragment() {
	vec2 p = UV*2.-1.;
	if(road){
		float track = abs(abs(p.x)-.41);
		ALBEDO = vec3(.065,.042,.031);
		ALPHA = (1.-smoothstep(.064,.13,track))*(.18+.12*step(.51,fract(UV.y*53.))) +
			.1*(1.-smoothstep(.48,.85,abs(p.x)));
	} else {
		vec2 d = abs(p+vec2(.10,-.11));
		float r = structure ? max(d.x,d.y) : length(d);
		ALBEDO = vec3(.021,.015,.026);
		ALPHA = .59*(1.-smoothstep(.47,.96,r));
	}
}
