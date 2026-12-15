shader_type spatial;
render_mode cull_disabled;
instance uniform float stride = 0.;
instance uniform float pace = 1.;

mat2 turn(float angle) {
	float c = cos(angle), s = sin(angle);
	return mat2(vec2(c,s), vec2(-s,c));
}

void vertex() {
	// Each foot stays planted for half of the .42-cell stride.
	float phase = fract(stride + (UV.x < 0. ? .5 : 0.));
	float swing = max(0., phase * 2. - 1.);
	float lift = .059 * sin(PI * swing) * pace;
	float reach = (.105 - .42 * phase + .42 * smoothstep(0.,1.,swing)) * pace;
	float rise = -.011 * (1. + cos(2. * TAU * stride)) * pace;
	float angle = 0.;
	if (UV.y > .5 && UV.y < 3.5) {
		// Solve the bend of two equal leg segments from the planted ankle.
		float drop = .218 + rise - lift;
		float bend = acos(clamp(length(vec2(drop,reach)) / .222, 0., 1.));
		float thigh = -atan(reach,drop) - bend;
		vec2 hip = vec2(.25 + rise,0.);
		if (UV.y < 1.5) {
			angle = thigh;
			VERTEX.yz = hip + turn(angle) * (VERTEX.yz - vec2(.25,0.));
		} else if (UV.y < 2.5) {
			angle = thigh + 2. * bend;
			vec2 knee = hip + turn(thigh) * vec2(-.111,0.);
			VERTEX.yz = knee + turn(angle) * (VERTEX.yz - vec2(.139,0.));
		} else {
			angle = .35 * sin(TAU * swing) * pace;
			VERTEX.yz = vec2(.032 + lift, reach) + turn(angle) * (VERTEX.yz - vec2(.032,0.));
		}
	} else {
		if (UV.y > 3.5) {
			angle = .53 * cos(TAU * phase) * pace;
			VERTEX.yz = vec2(.37,0.) + turn(angle) * (VERTEX.yz - vec2(.37,0.));
		}
		VERTEX.y += rise;
		VERTEX.x += sin(stride * TAU) * .009 * pace;
	}
	NORMAL.yz = turn(angle) * NORMAL.yz;
}

void fragment() {
	ALBEDO = pow(COLOR.rgb, vec3(2.2));
	ROUGHNESS = .87;
}
