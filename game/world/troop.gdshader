shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://game/world/ground_motion.gdshaderinc"

uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D alternate : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
#include "res://game/world/team_paint.gdshaderinc"
uniform vec4 crops[20];
uniform vec4 shapes[20];
varying flat float sheet;

void vertex() {
	GroundPose pose = ground_pose(INSTANCE_ID);
	vec4 crop = crops[pose.sprite];
	vec4 shape = shapes[pose.sprite];
	sheet = shape.w;
	// Match Art.card's upright face and ground apron, including the foot anchor.
	float row = VERTEX.y;
	float v = row < .5 ? 0. : (row > 1.5 ? 1. : 1. - shape.z / shape.y);
	UV = mix(crop.xy, crop.zw, vec2(VERTEX.x, v));
	float right = (VERTEX.x - .5) * shape.x;
	float front = row > 1.5 ? shape.z / .5736 : 0.;
	float up = row < .5 ? (shape.y - shape.z) / .819 : 0.;
	vec3 card = vec3((front + right) * .70710678, up + .045, (front - right) * .70710678);
	VERTEX = pose.expired ? vec3(0.) : pose.origin + ground_motion(card, pose.motion, pose.mirrored);
}

void fragment() {
	vec4 texel = sheet > .5 ? texture(alternate, UV, -.48) : texture(atlas, UV, -.48);
	ALBEDO = team_paint(texel);
	ALPHA = texel.a;
	ALPHA_SCISSOR_THRESHOLD = .42;
}
