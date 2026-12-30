shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://game/world/unit_state.gdshaderinc"
#include "res://game/world/air_motion.gdshaderinc"
uniform int first_unit;
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
#include "res://game/world/team_paint.gdshaderinc"

vec2 rotate_pair(vec2 p, float angle) {
	float c = cos(angle);
	float s = sin(angle);
	return vec2(c * p.x - s * p.y, s * p.x + c * p.y);
}

void vertex() {
	AirPose pose = air_pose(first_unit + INSTANCE_ID);
	if (pose.drone) {
		float facing = mod(round(pose.angles.y * 4. / PI) + 1., 8.);
		if (facing >= 3. && facing <= 5.) VERTEX = VERTEX.zyx;
	} else {
		// Godot's default YXZ basis rotates local vertices in Z, X, Y order.
		VERTEX.xz *= pose.scale;
		VERTEX.xy = rotate_pair(VERTEX.xy, -pose.angles.z);
		VERTEX.yz = rotate_pair(VERTEX.yz, pose.angles.x);
		VERTEX.xz = rotate_pair(VERTEX.xz, PI * .5 + pose.angles.y);
	}
	VERTEX = pose.expired ? vec3(0.) : pose.origin + VERTEX;
}

void fragment() {
	vec4 texel = texture(atlas, UV, -.48);
	ALBEDO = team_paint(texel);
	ALPHA = texel.a;
	ALPHA_SCISSOR_THRESHOLD = .42;
}
