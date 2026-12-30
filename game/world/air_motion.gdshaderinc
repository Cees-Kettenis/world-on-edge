// Aircraft and their separate ground shadows share the same bank, height and
// landing interpolation. The mesh is already the painted, raised fuselage.
struct AirPose {
	vec3 origin;
	vec3 angles;
	float scale;
	float span;
	bool drone;
	bool expired;
};

AirPose air_pose(int slot) {
	ivec2 address = unit_address(slot);
	vec4 steering = unit_data(address, 1);
	vec4 action = unit_data(address, 2);
	vec4 height = unit_data(address, 3);
	vec4 status = unit_data(address, 4);
	bool held = status.w > .5;
	float a = held ? status.x : unit_time.x;
	vec2 p = unit_position(unit_data(address, 0), steering.xy, a);
	float altitude = mix(height.x, height.y, a);
	float turn = steering.w - steering.z;
	float heading = steering.z + atan(sin(turn), cos(turn)) * a;
	float pitch = clamp((height.y - height.x) * 1.5, -.24, .24);
	float bank = mix(action.x, action.z, a);
	bool drone = action.w > .5;
	float scale = drone ? 1. : mix(1.52 / height.z, 1., smoothstep(0., 2.4, altitude));
	return AirPose(vec3(p.x, altitude, p.y), vec3(pitch, heading, bank), scale,
			drone ? height.w : height.z * scale, drone, held && unit_time.y >= status.z);
}
