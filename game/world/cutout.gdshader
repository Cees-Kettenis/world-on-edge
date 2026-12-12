shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 team : source_color;
uniform float tint_strength;
uniform bool foliage = false;
uniform float cutoff = .42;
uniform float exposure = 1.0;
uniform int landmark = 0;
instance uniform float activity = -1.;
instance uniform float assembly = 1.0;

void fragment() {
	vec4 texel = texture(atlas, UV, -0.48);
	if (foliage && min(min(texel.r,texel.g),texel.b) > .54) discard;
	// Only the painted stripe changes owner. Preserve copper, crane paint and lamps.
	float mask = smoothstep(0.025,0.18,texel.r-max(texel.g,texel.b)*2.15)
			* (1.-smoothstep(0.125,0.31,texel.g/max(0.01,texel.r)));
	vec3 paint = team*texel.r + vec3(texel.b*.34);
	ALBEDO = mix(texel.rgb,paint,mask*tint_strength)*exposure;
	if (landmark > 0) {
		if (activity < 0.) {
			ALBEDO *= .62;
		} else if (landmark == 1) {
			float sweep = 1.-smoothstep(.01,.12,abs(UV2.x + UV2.y*.23 - activity*1.54 + .13));
			ALBEDO += vec3(.18,.69,.93)*sweep*smoothstep(.08,.44,texel.b-texel.r);
		} else {
			float glow = smoothstep(.16,.6,texel.r-texel.b)*smoothstep(.11,.45,texel.g);
			ALBEDO += glow*vec3(.28,.095,.004)*(.65+.35*cos(activity*6.283));
		}
	}
	// Stagger neighbouring bays so the foundation, facade and roof go up in sections.
	if (assembly < 1.0) {
		float bay = floor(UV2.x * 6.);
		float front = assembly * 1.14 - .045 * mod(bay * 5., 3.) - .04;
		float depth = front - UV2.y;
		if (depth < 0.) discard;
		ALBEDO += vec3(.95,.46,.095) * (1.-smoothstep(.0,.032,depth));
	}
	ALPHA = texel.a;
	ALPHA_SCISSOR_THRESHOLD = cutoff;
}
