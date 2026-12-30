shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
#include "res://game/world/ground_motion.gdshaderinc"
#include "res://game/world/air_motion.gdshaderinc"
uniform bool flying;
void vertex() {
	if (flying) {
		AirPose plane = air_pose(first_unit + INSTANCE_ID);
		vec2 p = plane.origin.xz + vec2(-.19, .13) * plane.origin.y;
		VERTEX = plane.expired ? vec3(0.) : vec3(p.x, .012, p.y) + VERTEX * plane.span;
	} else {
		GroundPose pose = ground_pose(INSTANCE_ID);
		VERTEX.xz *= pose.span;
		VERTEX = pose.expired ? vec3(0.) : pose.origin + vec3(0., .013, 0.)
				+ ground_motion(VERTEX, pose.motion, pose.mirrored);
	}
}
void fragment() {
	vec2 d = abs(UV * 2. - 1. + vec2(.10, -.11));
	ALBEDO = vec3(.021,.015,.026);
	ALPHA = .59 * (1. - smoothstep(.47, .96, length(d)));
}
