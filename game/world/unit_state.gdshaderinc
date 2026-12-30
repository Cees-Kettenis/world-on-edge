// Five RGBA32F texels per unit, in the order written by UnitBatches.
// Never sample across records or convert these values to sRGB.
uniform sampler2D unit_state : filter_nearest, repeat_disable;
uniform vec3 unit_time; // interpolation fraction, match ticks, animate

ivec2 unit_address(int slot) {
	return ivec2((slot % 128) * 5, slot / 128);
}

vec4 unit_data(ivec2 address, int column) {
	return texelFetch(unit_state, address + ivec2(column, 0), 0);
}

// Same bounded cubic as Battlefield.motion() for picking and camera follow.
vec2 unit_position(vec4 points, vec2 last_step, float alpha) {
	vec2 delta = points.zw - points.xy;
	vec2 tangent = (delta + last_step) * .5;
	float limit = length(delta);
	float speed = length(tangent);
	if (dot(tangent, delta) <= 0.) {
		tangent = vec2(0.);
	} else if (speed > limit) {
		tangent *= limit / speed;
	}
	float inv = 1. - alpha;
	return points.xy + delta * alpha + (tangent - delta) * (alpha * inv * inv);
}
