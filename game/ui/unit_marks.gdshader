shader_type canvas_item;
render_mode unshaded;
#include "res://game/world/unit_state.gdshaderinc"
uniform vec4 projection_axes;
uniform vec2 projection_origin;
uniform vec2 height_axis;
uniform vec4 palette[8];
uniform float hovered;
uniform float zoom;
varying flat vec4 status;
varying vec2 local;

void vertex() {
	ivec2 address = unit_address(INSTANCE_ID);
	vec4 health = unit_data(address, 4);
	vec4 altitude = unit_data(address, 3);
	vec2 p = unit_position(unit_data(address, 0), unit_data(address, 1).xy, unit_time.x);
	vec2 center = projection_origin + projection_axes.xy * p.x + projection_axes.zw * p.y
			+ height_axis * (mix(altitude.x, altitude.y, unit_time.x) + .03);
	float focus = INSTANCE_CUSTOM.w;
	float hover = float(unit_data(address, 2).y == hovered);
	float hp = focus + hover > .5 || health.x < 1. ? health.x : -1.;
	status = vec4(hp, health.y, focus, hover);
	COLOR = palette[clamp(int(health.z), 0, 7)];
	// A healthy, unselected rookie needs only a small team stripe.
	if (status.x < 0.0 && status.y < 0.5) {
		local = VERTEX * vec2(8.0, 2.5) + vec2(0., 2.);
	} else {
		float radius = max(23., 18.02 * zoom + 2.);
		float top = 31. * zoom + 5. * status.y + 8.;
		float bottom = radius * .58 + 2.;
		local = vec2(VERTEX.x * 2. * radius, (VERTEX.y + .5) * (top + bottom) - top);
	}
	VERTEX = health.w > .5 ? vec2(0.) : center + local;
}

void fragment() {
	vec4 team = COLOR;
	vec4 ink = vec4(.047, .086, .137, 1.);
	float x = abs(local.x);
	float y = local.y + 31. * zoom;
	vec4 result = vec4(0.);
	if (status.x < 0. && status.y < .5) {
		result = team;
	} else {
		if (status.z < .5 && x < 4. && abs(local.y - 2.) < 1.25) result = team;
		if (status.z > .5 || status.w > .5) {
			float r = abs(length(local * vec2(1., 1./.58)) - 18.02 * zoom);
			vec4 ring = status.z > .5 ? vec4(.38,.89,.757,1.) : team;
			result = mix(result, ring, 1. - smoothstep(.55, 1.55, r));
		}
		if (status.x >= 0. && y >= 0. && y < 6. && x <= 23.) {
			result = y >= 1. && y < 5. && local.x >= -22. && local.x < -22. + 44. * status.x ? team : ink;
		}
		for (int i = 1; i <= 2; i++) {
			if (float(i) > status.y) break;
			vec2 p = vec2(x, y + 4. + float(i) * 5.);
			vec2 v = vec2(6., 3.);
			float d = length(p - v * clamp(dot(p,v)/45., 0., 1.));
			vec4 rank = status.y > 1.5 ? vec4(.976,.784,.475,1.) : vec4(.957,.973,1.,1.);
			result = mix(result, ink, 1. - smoothstep(2., 3., d));
			result = mix(result, rank, 1. - smoothstep(.8, 1.7, d));
		}
	}
	COLOR = result;
}
