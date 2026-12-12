shader_type spatial;
render_mode unshaded;
varying vec2 p;
uniform bool railing;
uniform float mid;
void vertex(){
	p = (MODEL_MATRIX * vec4(VERTEX,1.)).xz;
}
void fragment(){
	if(railing){
		float stripe = step(.5, fract((p.x+p.y)*1.4));
		ALBEDO = mix(vec3(.045,.061,.073), vec3(.85,.46,.065),stripe);
	} else {
		float d = abs(p.y-mid);
		float lane = mid > 60. ? min(d, abs(d-47.5)) : abs(d-25.);
		float panel = abs(fract((p.x+.5)*.25)-.5);
		float joint = smoothstep(.488,.497,panel);
		float shoulder = smoothstep(1.32,1.48,lane);
		vec3 asphalt = mix(vec3(.065,.079,.092),vec3(.145,.156,.157),shoulder);
		float studs = step(.7,fract(p.x*2.))*step(.9,fract(p.y*1.5));
		float marking = (1.-smoothstep(.02,.055,lane))*step(.41,fract(p.x*.65));
		marking += 1.-smoothstep(.02,.046,abs(lane-1.07));
		ALBEDO = asphalt*(1.-.55*joint-.14*studs) + vec3(.53,.49,.36)*marking;
	}
}
