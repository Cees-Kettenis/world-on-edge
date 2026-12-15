shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform sampler2D vapor : filter_linear_mipmap, repeat_enable;
instance uniform float phase = 0.;
uniform float clock;
void fragment(){
	float h = 1.-UV.y;
	float t = phase+clock*.24;
	float n = texture(vapor,vec2(UV.x*.055,UV.y*.11+t*.23)).r;
	float billow = texture(vapor,vec2(UV.x*.13+t*.035,UV.y*.24+t*.38)).r;
	float gust = sin(clock*.71 + h*3.)*.095;
	float x = UV.x-.77+h*(.45+gust)+(n-.5)*(.07+.46*h);
	float body = 1.-smoothstep(.005,.065+sqrt(h)*.25,abs(x));
	ALBEDO = mix(vec3(.34,.32,.36),vec3(.93,.94,1.),n);
	ALPHA = body*(1.-h)*(.18+.85*billow)*smoothstep(0.,.035,h);
}
