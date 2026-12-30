uniform vec3 team : source_color;

vec3 team_paint(vec4 texel) {
	float mask = smoothstep(.025, .18, texel.r - max(texel.g, texel.b) * 2.15)
			* (1. - smoothstep(.125, .31, texel.g / max(.01, texel.r)));
	return mix(texel.rgb, team * texel.r + vec3(texel.b * .34), mask) * 1.31;
}
