shader_type canvas_item;

uniform vec4 projection_axes;
uniform vec2 projection_origin;
uniform vec2 height_axis;
uniform float clock;
uniform float zoom;
uniform sampler2D events : filter_nearest, repeat_disable;
uniform int smoke_first;
uniform int debris_first;
uniform bool sparks;

// A solid colour plus analytic edge coverage for lines and circles. Sprites
// use the painted burst atlas and its original feathered corners.
varying flat vec4 ink;
varying vec2 edge;
varying flat float radius;

vec2 project_point(vec3 p) {
	return projection_origin + projection_axes.xy * p.x + projection_axes.zw * p.y + height_axis * p.z;
}

vec4 event_data(int slot, int column) {
	return texelFetch(events, ivec2((slot % 128) * 3 + column, slot / 128), 0);
}

vec2 frame_uv(vec2 corner, float frame) {
	return (corner + .5 + vec2(mod(frame, 4.), floor(frame * .25))) * .25;
}

bool visible_point(vec2 p) {
	return p.x >= -120. && p.y >= -120. && p.x < 1420. && p.y < 1020.;
}

void vertex() {
	ink = vec4(0.);
	edge = vec2(0.);
	radius = 0.;
	float tag = INSTANCE_CUSTOM.w;
	float part = UV.x;
	vec2 corner = VERTEX;
	if (tag < -3.5) {
		// Four concentric scorch marks and seven falling fragments.
		vec4 scar = event_data(debris_first + INSTANCE_ID, 0);
		vec2 center = project_point(vec3(scar.xy, 0.));
		float age = (clock - scar.z) * .05;
		if (age < 0. || age >= 24. || !visible_point(center)) {
			VERTEX = vec2(0.);
		} else if (part < 3.5) {
			radius = (15. - part * 2.) * scar.w * zoom;
			edge = corner * 2. * radius;
			ink = vec4(.086, .06, .046, .2 * (1. - smoothstep(17., 24., age)));
			VERTEX = center + edge * vec2(1., .53);
		} else if (age < 1.1) {
			float i = part - 4.;
			float angle = i * 2.4 + scar.z;
			vec2 delta = vec2(cos(angle), sin(angle)) * age * 24. * scar.w;
			delta.y -= sin(age * PI / 1.1) * (15. + i * 2.);
			ink = vec4(.24, .19, .16, 1. - age / 1.1);
			VERTEX = center + (delta + vec2(1., 2.) * (corner.x + .5)) * zoom
					+ vec2(-.89443, .44721) * corner.y * 2.;
		} else {
			VERTEX = vec2(0.);
		}
	} else if (tag < -2.5) {
		// Damaged structures and vehicles emit three drifting plumes. The
		// last two quads crossfade fire frames on critically damaged units.
		vec4 source = event_data(smoke_first + INSTANCE_ID, 0);
		vec2 params = event_data(smoke_first + INSTANCE_ID, 1).xy;
		vec2 center = project_point(source.xyz);
		float size = params.x * zoom;
		if (!visible_point(center)) {
			VERTEX = vec2(0.);
		} else if (part < 2.5) {
			float t = fract((clock + source.w * 5.37) / 28. + part / 3.);
			vec2 drift = vec2(-.58 * t + sin(source.w + t * 6.) * .07, -1.45 * t);
			UV = frame_uv(corner, 8. + floor(t * 3.));
			VERTEX = center + (drift + corner * (.57 + t)) * size;
			COLOR *= vec4(.46, .45, .46, .72 * (1. - t));
		} else if (params.y > .5) {
			float flicker = clock * .58 + source.w;
			UV = frame_uv(corner, 12. + mod(floor(flicker) + part - 3., 4.));
			VERTEX = center + (corner - vec2(0., .25)) * size;
			COLOR.a *= part > 3.5 ? fract(flicker) : 1. - fract(flicker);
		} else {
			VERTEX = vec2(0.);
		}
	} else if (tag < -1.5) {
		vec4 source = event_data(INSTANCE_ID, 0);
		vec4 target = event_data(INSTANCE_ID, 1);
		vec4 params = event_data(INSTANCE_ID, 2);
		vec2 start = project_point(source.xyz);
		vec2 end = project_point(target.xyz);
		float age = clock - source.w;
		float t = (age - target.w) / params.y;
		bool heavy = params.z > .5;
		bool destroyed = params.w > .5;
		float weight = heavy ? 1. : .6;
		float size = (destroyed ? 82. : (heavy ? 36. : 21.6)) * zoom;
		bool large = destroyed || heavy;
		if (age < 0. || t >= 1. || (!visible_point(start) && !visible_point(end))) {
			VERTEX = vec2(0.);
		} else if (part > 14.5 && part < 15.5 && age < 2.2) {
			UV = frame_uv(corner, 1.);
			VERTEX = start + corner * 41. * weight * zoom;
			COLOR *= vec4(1., 1., .85, 1. - age / 2.2);
		} else if (part > 15.5 && t < 0.) {
			// Two anti-aliased strokes follow the interpolated tracer tip.
			float progress = age / target.w;
			vec2 delta = end - start;
			vec2 dir = delta / max(.0001, length(delta));
			float along = mix(max(0., progress - .26), progress, corner.x + .5);
			float width = (part < 16.5 ? 2.1 * weight : .8) * zoom;
			edge.x = corner.y * 2. * (width + .5);
			radius = -width;
			ink = part < 16.5 ? vec4(1., .42, .09, .58) : vec4(1., .93, .64, 1.);
			VERTEX = start + delta * along + vec2(-dir.y, dir.x) * edge.x;
		} else if (t < 0. || part > 14.5) {
			VERTEX = vec2(0.);
		} else if (part < 1.5) {
			float frame = large ? min(11., floor(1. + t * 11.)) : (t < .44 ? 1. : 9.);
			float blend = (large && frame < 11.) ? fract(t * 11.) : 0.;
			UV = frame_uv(corner, frame + part);
			VERTEX = end + (corner + vec2(-.29, -.66) * t * t) * size;
			COLOR.a *= (1. - t * t) * (part > .5 ? blend : 1. - blend);
		} else if (sparks && t < .65 && (destroyed || part < 7.)) {
			float i = part - 2.;
			float angle = i * 2.39996 + params.x;
			vec2 dir = vec2(cos(angle), sin(angle));
			vec2 delta = dir * vec2(1., .58) * t * (.56 + mod(params.x + i * .31, .7));
			delta.y += t * t * 2.1 - t;
			radius = -.775 * zoom;
			edge.x = corner.y * 2. * (.5 - radius);
			ink = vec4(1., .69, .25, 1. - t);
			VERTEX = end + (delta + dir * (corner.x - .5) * .07) * size + vec2(-dir.y, dir.x) * edge.x;
		} else {
			VERTEX = vec2(0.);
		}
	} else if (tag > 1.5) {
		float age = clamp((clock - INSTANCE_CUSTOM.z) / 13., 0., 1.);
		vec2 center = project_point(vec3(INSTANCE_CUSTOM.xy, max(tag - 3., 0.) + age * .24));
		if (tag > 3.) {
			radius = zoom * (1.4 + age * 4.);
			edge = corner * 2. * (radius + .5);
			ink = vec4(.8, .9, 1., .44 * (1. - age));
			VERTEX = center + edge;
		} else {
			UV = frame_uv(corner, 9. + floor(age * 2.));
			VERTEX = center + corner * zoom * (11. + age * 27.);
			COLOR *= vec4(.86, .75, .61, .33 * (1. - age));
		}
	}
}

void fragment() {
	if (ink.a > 0. || radius != 0.) {
		COLOR = ink;
		if (radius < 0.) COLOR.a *= clamp(.5 - radius - abs(edge.x), 0., 1.);
		if (radius > 0.) COLOR.a *= clamp(.5 + radius - length(edge), 0., 1.);
	} else if (TEXTURE_PIXEL_SIZE.x < .002) {
		vec2 d = fract(UV * 4.) * 2. - 1.;
		COLOR.a *= 1. - smoothstep(.65, .98, length(d));
	}
}
