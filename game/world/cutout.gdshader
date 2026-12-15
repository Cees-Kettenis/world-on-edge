shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 team : source_color;
uniform float tint_strength;
uniform float paint_ceiling = 1.;
uniform bool foliage = false;
uniform float cutoff = .42;
uniform float exposure = 1.0;
uniform int landmark = 0;
uniform float wind = 0.;
uniform float clock = 0.;
instance uniform float damage = 0.;
instance uniform float activity = -1.;
instance uniform float assembly = 1.0;

void vertex() {
	if (wind > 0.) {
		vec2 root = MODEL_MATRIX[3].xz;
		float phase = dot(root, vec2(.42, .27));
		float gust = sin(phase+clock*1.9) + .43*sin(phase*2.83+clock*3.52);
		float bend = VERTEX.y * UV2.y * wind * (.5 + .5*gust);
		// Move the crown in a common world direction even on mirrored cards.
		VERTEX.xz += vec2(-1.,1.) * bend * sign(MODEL_MATRIX[0].x - MODEL_MATRIX[0].z);
	}
}

float grit(vec2 p) {
	vec3 q = fract(p.xyx * .1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void fragment() {
	vec4 texel = texture(atlas, UV, -0.48);
	if (foliage && min(min(texel.r,texel.g),texel.b) > .54) discard;
	// Only the painted stripe changes owner. Preserve copper, crane paint and lamps.
	float mask = smoothstep(0.025,0.18,texel.r-max(texel.g,texel.b)*2.15)
			* (1.-smoothstep(0.125,0.31,texel.g/max(0.01,texel.r)));
	mask *= 1. - smoothstep(paint_ceiling, paint_ceiling + .035, UV2.y);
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
	// Char around two structural failures. UV2 follows the visible facade.
	if (damage > 0.) {
		float speck = grit(floor(UV2 * vec2(78.,64.)));
		float chips = grit(floor(UV2 * vec2(20.,26.)));
		float r = length((UV2 - vec2(.33,.46))*vec2(1.2,.82));
		if(damage > .5) r = min(r, length(UV2 - vec2(.73,.72)));
		float burn = (1.-smoothstep(.025, .28 + damage*.19, r + chips*.095 + speck*.035));
		ALBEDO *= mix(vec3(1.), vec3(.138,.115,.12) * (.5 + speck), burn);
		ALBEDO += vec3(.52,.062,.008)*smoothstep(.90,.98,speck)*burn*burn;
		if (damage > .5 && UV2.y > .52 && burn > .81 && chips < .13) discard;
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
