shader_type spatial;
render_mode unshaded, shadows_disabled;

uniform vec2 pad_size;
uniform vec2 bay_offset;
uniform vec2 runway_end;

float line(float distance_to_line, float width) {
	float aa = max(.001, fwidth(distance_to_line) * .55);
	return 1. - smoothstep(width - aa, width + aa, abs(distance_to_line));
}

void fragment() {
	vec2 p = (UV - .5) * pad_size;
	float x = abs(p.x);
	float z = abs(p.y - runway_end.y);
	vec2 margin = pad_size * .5 - abs(p);
	float seam = min(abs(fract(p.x * 1.5) - .5), abs(fract(p.y * 1.5) - .5));
	float grain = fract(sin(dot(floor(p * 50.), vec2(13.95, 48.34))) * 4375.);
	vec3 paint = vec3(.155, .173, .192) - .042 * line(seam, .014);
	paint = mix(paint, vec3(.045, .055, .068), 1. - smoothstep(.48, .52, z));
	paint += .014 * grain;
	float lane = line(z - .43, .022) + line(z, .028) * step(.46, fract(p.x * 2.));
	float bars = line(x - runway_end.x, .21) * line(abs(z - .19) - .09, .042);
	paint = mix(paint, vec3(.84, .88, .84), clamp(lane + bars, 0., 1.));

	float bay = abs(mod(p.x + bay_offset.x * .5, bay_offset.x) - bay_offset.x * .5);
	float row = p.y - bay_offset.y;
	float taxi = line(bay - .80, .023) * line(row, .63) + line(row + .63, .021) * step(bay, .80);
	taxi += line(bay, .02) * line(row - .73, .48);
	paint = mix(paint, vec3(.98, .56, .06), clamp(taxi, 0., 1.));
	paint = mix(paint, vec3(.29, .32, .33), step(min(margin.x, margin.y), .055));
	float lights = line(z - .505, .037) * line(fract(p.x * 2.) - .5, .08);
	ALBEDO = paint + lights * vec3(.29, .86, 1.);
}
