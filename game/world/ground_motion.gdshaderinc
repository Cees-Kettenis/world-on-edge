#include "res://game/world/unit_state.gdshaderinc"
uniform int first_unit;

struct GroundPose {
	vec3 origin;
	vec4 motion;
	float span;
	int sprite;
	bool mirrored;
	bool expired;
};

GroundPose ground_pose(int index) {
	ivec2 address = unit_address(first_unit + index);
	vec4 points = unit_data(address, 0);
	vec4 steering = unit_data(address, 1);
	vec4 action = unit_data(address, 2);
	vec4 height = unit_data(address, 3);
	vec4 status = unit_data(address, 4);
	// Keep a casualty at its last displayed pose up to the precise impact time.
	bool held = status.w > .5;
	float a = held ? status.x : unit_time.x;
	float now = held ? status.y : unit_time.y;
	vec2 p = unit_position(points, steering.xy, a);
	float lift = mix(height.x, height.y, a);
	if (height.z >= 0.) lift += max(0., 1. - (now - height.z) / 24.) * 4.;
	float turn = steering.w - steering.z;
	float heading = steering.z + atan(sin(turn), cos(turn)) * a;
	float angle = heading * 4. / PI;
	int facing = int(mod(sign(angle) * floor(abs(angle) + .5) + 1., 8.));
	vec2 delta = points.zw - points.xy;
	bool infantry = height.w < 0.;
	bool walking = infantry && dot(delta, delta) > .0001;
	float stride = action.x - distance(p, points.zw);
	float cycle = stride + action.y * .13;
	int sprite = walking ? (facing >= 5 ? 14 : 8) + int(mod(floor(cycle * 6.), 6.)) : facing;
	float phase = any(notEqual(points.xy, points.zw)) ? stride : -1.;
	float gait = 30.;
	if (infantry) {
		gait = walking ? 20. : 10.;
		phase = walking ? cycle * TAU : now * .05 * (2.55 + mod(action.y, 5.) * .17) + action.y * 1.73;
	}
	vec4 motion = vec4(phase, heading, now - action.w, gait + clamp(now - action.z, 0., 6.));
	if (unit_time.z < .5) motion = vec4(0.);
	return GroundPose(vec3(p.x, lift, p.y), motion, abs(height.w), sprite,
			facing >= 3 && facing <= 5, held && unit_time.y >= status.z);
}

vec3 ground_motion(vec3 vertex, vec4 pose, bool mirrored) {
	if (pose.w < 9.) return vertex;
	float mode = floor(pose.w / 10.);
	float since_shot = mod(pose.w, 10.);
	float since_hit = pose.z;
	float phase = pose.x;
	vec2 forward_axis = vec2(cos(pose.y), sin(pose.y));
	vec3 offset = vec3(0.);
	float kick = sin(clamp(since_shot / 5., 0., 1.) * PI);
	float flinch = sin(clamp(since_hit / 4., 0., 1.) * PI);
	if (mode == 3.) {
		// Track suspension and a short backwards kick as the turret fires.
		if (phase >= 0.) offset.y = .018 * (.5 + .5 * sin(phase * 6.4));
		offset.xz -= forward_axis * (.035 * kick);
		vertex.y *= 1. - .022 * flinch;
	} else {
		bool walking = mode == 2.;
		if (walking) {
			offset.y = .022 * (1. - cos(phase * 2.));
			offset.xz += vec2(-forward_axis.y, forward_axis.x) * .025 * sin(phase);
		} else {
			offset.y = .007 * (.5 + .5 * sin(phase));
		}
		float brace = 1. - smoothstep(8., 37., since_hit);
		float tilt = walking ? .034 * cos(phase) : .041 * sin(phase * .44);
		if (mirrored) tilt = -tilt;
		vec3 axis = vec3(.70710678, 0., .70710678);
		vertex = vertex * cos(tilt) + cross(axis, vertex) * sin(tilt)
			+ axis * dot(axis, vertex) * (1. - cos(tilt));
		vertex.y *= 1. - (walking ? .10 : .24) * brace + .015 * sin(phase);
		offset.xz -= forward_axis * (.055 * flinch + .076 * kick);
	}
	return (mirrored ? vertex.zyx : vertex) + offset;
}
