shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

uniform int region;
uniform float clock;
uniform vec2 camera_offset;
uniform float intensity;
varying float opacity;

void vertex(){
	// Normalised camera-plane coordinates keep the density stable when zooming.
	vec2 origin = INSTANCE_CUSTOM.xy;
	float depth = INSTANCE_CUSTOM.z;
	float speed = .62 + depth * .68;
	float t = clock * speed;
	float phase = INSTANCE_CUSTOM.w * 6.28318;
	vec2 motion = vec2(-.024 * t, -.61 * t);
	vec2 span = vec2(.00078, .009);
	opacity = .29;
	if (region == 2) {
		motion = vec2(-t * .017 + .009 * sin(t * 1.4 + phase), -t * .071);
		span = vec2(.00155, .00275);
		opacity = .77;
	} else if (region == 1) {
		motion = vec2(-t * .038, .014 * sin(t * .64 + phase));
		span = vec2(.093, .033);
		opacity = .087;
	}
	vec2 centre = fract(origin + motion - camera_offset * (.8 + .4 * depth));
	opacity *= intensity * speed * smoothstep(0., .09, min(min(centre.x, centre.y), min(1. - centre.x, 1. - centre.y)));
	vec2 edge = VERTEX.xy * span * speed;
	if (region == 0) edge.x += .075 * edge.y;
	POSITION = vec4((centre + edge) * 2. - 1., .9, 1.);
}

void fragment() {
	vec2 offset = UV * 2. - 1.;
	float distance2 = dot(offset, offset);
	ALBEDO = region == 1 ? vec3(.75,.46,.17) : vec3(.85,.93,1.);
	ALPHA = (1.-smoothstep(.07,1.,distance2))*opacity;
}
