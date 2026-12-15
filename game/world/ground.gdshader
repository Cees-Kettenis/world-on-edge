shader_type spatial;
uniform sampler2D grit : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D terrain : filter_nearest, repeat_disable;
uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;
uniform sampler2D districts : filter_linear, repeat_disable;
uniform vec3 earth : source_color;
uniform int region;
uniform bool regional;
uniform float rail_line = -1.;
uniform float clock;
uniform float clouds = 1.;
varying vec2 point;
void vertex(){
	point = (MODEL_MATRIX * vec4(VERTEX,1.)).xz;
}
void fragment(){
	float size = float(textureSize(terrain, 0).x);
	float last = size - 1.;
	float mid = last * .5;
	vec2 uv = (point+.5)/size;
	float tile = texture(terrain,uv).r;
	float fine = texture(noise_map,point*.18).r;
	float patch = texture(noise_map,point*.026).r;
	float broad = texture(noise_map,point*.005).r;
	vec3 base = earth * (.68 + patch*.36 + fine*.19 + broad*.12);
	vec3 earth2 = region==2 ? vec3(.19,.22,.23) : vec3(.29,.215,.128);
	base = mix(base,earth2,smoothstep(.5,.81,patch*.47+broad*.53)*.63);
	vec2 pos = point + vec2(broad,patch)*.23;
	vec3 bed = mix(texture(grit,pos/13.).rgb,texture(grit,pos.yx/24.).rgb,.34);
	if(region==2){
		base = mix(bed,base*.73,.21)*vec3(.78,.74,.75);
	} else {
		base = base*vec3(1.04,.94,.78)*(.25+bed.g*1.24);
	}
	vec2 mirror = point.x>mid ? last-point : point;
	float road;
	if(region==0){
		road = min(abs(abs(point.y-mid)-size*.25), abs(abs(point.x-mid)-size*.15));
		if(size > 100.) road = min(abs(point.y-mid), min(abs(abs(point.y-mid)-47.5),abs(abs(point.x-mid)-12.)));
	}else if(region==1){
		// Match Landscape.bend at the join of the two mirrored halves.
		float left = size*.5 - sin((point.x-14.)*.175)*10.;
		float right = size*.5 - 1. + sin((last-point.x-14.)*.175)*10.;
		road = abs(point.y-mix(left,right,smoothstep(mid-1.6,mid+1.6,point.x)));
	}else{
		road = size > 100. ? abs(mod(point.y,40.) - 20.) : min(abs(point.y-mid),abs(abs(point.y-mid)-26.));
	}
	if (regional) {
		vec2 block = abs(mod(point+24.,48.)-24.);
		road = min(block.x,block.y);
		// Sown rows rotate with the boundaries of the farm plots.
		vec2 field = floor(point/12.);
		float seed = fract(sin(dot(field,vec2(7.41,19.08)))*343.4);
		vec2 borders = abs(mod(point,12.)-6.);
		float furrow = cos((seed>.5 ? point.x : point.y)*10.)*.5+.5;
		float extent = 1.-smoothstep(5.15,5.94,max(borders.x,borders.y)+.4*patch);
		if(region!=2 && seed>.61)
			base = mix(base,vec3(.31,.22,.083)*(.41+patch*.52+bed.r*.6+furrow*.18),extent*.53);
	}
	// Eroded banks, broken turf and exposed shale below the snow line.
	vec3 site = texture(districts, uv).rgb;
	float weather = smoothstep(.46,.68,patch*.52 + fine*.25 + broad*.23 + .14*site.b);
	vec3 rock = region == 2 ? vec3(.18,.16,.145) : vec3(.24,.165,.076);
	base = mix(base,rock * (.40 + bed.r + fine*.38),weather * (region==2 ? .72 : .56));
	base = mix(base, vec3(.26,.143,.056)*(.54+bed.r),site.g*.57);
	base *= 1. - site.b*.56;
	// Cobbled town squares follow the occupied cells and extend to the kerb.
	vec2 slab = abs(fract(point*1.5)-.5);
	float joint = smoothstep(.46,.50,max(slab.x,slab.y));
	vec3 stone = vec3(.195,.204,.22)*(.8+bed.g*.42+fine*.26-.18*joint);
	float plaza = smoothstep(.24,.42,site.r);
	float kerb = smoothstep(.21,.32,site.r) - smoothstep(.36,.47,site.r);
	base = mix(base,stone,plaza);
	base += .047 * kerb;
	// Soft drainage channels at each shoulder and eroded gravel edges.
	float ditch = 1. - smoothstep(.05,.52,abs(road+patch*.4-2.09));
	base *= 1. - .19 * ditch * (1.-plaza);
	float verge = road+fine*.28+patch*.39;
	vec3 gravel = vec3(.175,.137,.097)*(.5+fine*.48+bed.r*.61);
	base = mix(base,gravel,(1.-smoothstep(1.5,2.18,verge))*.75);
	vec3 tarmac = vec3(.075,.082,.091)*(.59+fine*.43+bed.r*.62);
	float rut = abs(road-.51);
	tarmac *= .69+.31*smoothstep(.02,.23,rut);
	if(region==2){
		float snow = smoothstep(.37,.66,patch*.5+fine*.5+road*.13);
		tarmac = mix(tarmac, base, snow * (.32+.6*smoothstep(.06,.22,rut)));
	}
	float dash = smoothstep(.36,.46,fract((point.x+point.y)*.62));
	float paint = (1.-smoothstep(.027,.052,road))*dash + (1.-smoothstep(.018,.041,abs(road-1.06)));
	tarmac += vec3(.61,.56,.41)*paint*smoothstep(.2,.59,fine);
	float wear = (fine - .5)*.16 + (bed.r-.5)*.075;
	base = mix(base,tarmac,1.-smoothstep(1.14,1.28,road + wear));
	if(region == 0) {
		float wet = smoothstep(.53, .73, fine*.2 + patch*.8 + rut*.045);
		float inside = 1.-smoothstep(1.04,1.23,road);
		base = mix(base,vec3(.10,.132,.148),wet*inside*.58);
	}
	// Use the same river centrelines as the grid, with a narrow wet shore
	// between navigable land and deep water.
	if(!regional && region==0 && tile<.83) {
		float shore = abs(point.x-mid) - 6.;
		if(size>100.) shore = abs(mirror.x-54.-sin(mirror.y*.09)*4.)-5.5;
		shore += (fine-.5)*.85 + (bed.r-.5)*.31;
		if(shore<1.45) {
			float swell = texture(noise_map, point*vec2(.17,.6)-clock*.034).r;
			float ripples = texture(noise_map,point*vec2(.08,.36)+clock*.019).r;
			vec3 water = mix(vec3(.008,.044,.079),vec3(.066,.275,.31),patch*.65+swell*.35)+smoothstep(.63,.77,ripples*.54+swell*.46)*.33;
			water += vec3(.05,.13,.102)*smoothstep(-2.3,-.13,shore);
			float foam = abs(shore + .26 + (swell-.5)*.74);
			water += vec3(.46,.59,.56)*(1.-smoothstep(.01,.23,foam))*smoothstep(.32,.61,ripples);
			vec3 sand = vec3(.34,.248,.126)*(.28+.77*bed.r+.34*fine);
			base = mix(water, mix(sand,base,smoothstep(.12,1.43,shore)),smoothstep(-.23,.17,shore));
		}
	}
	if (regional && tile>.5 && tile<.83) {
		vec2 drift = vec2(clock*.021,-clock*.036);
		float swell = texture(noise_map,point*vec2(.14,.41)+drift).r;
		float chop = texture(noise_map,point*vec2(.22,.92)-drift).r;
		vec3 deep = region==2 ? vec3(.024,.103,.14) : vec3(.008,.051,.087);
		vec3 shoal = region==2 ? vec3(.33,.54,.62) : vec3(.045,.22,.24);
		float shore = 0.;
		for(int j=0;j<4;j++){
			vec2 dir = vec2(float(j%2),float(1-j%2))*(j<2?1.:-1.);
			float edge = texture(terrain,uv+dir*(.47+swell*.51)/size).r;
			shore = max(shore,1.-step(.5,edge));
		}
		float spec = smoothstep(.576,.79,chop*.68+swell*.32);
		base = mix(deep,shoal,.4*swell+.19*patch+.41*shore) + spec*(.22+shore*.7);
	}
	if (rail_line>=0. && abs(point.y-rail_line)<1.2) {
		float d = abs(point.y-rail_line);
		float tie = 1.-smoothstep(.19,.26,abs(fract(point.x*2.)-.5));
		vec3 ballast = vec3(.153,.133,.119)*(.51+fine+bed.r);
		ballast = mix(ballast,vec3(.081,.052,.036),tie*(1.-smoothstep(.57,.64,d)));
		ballast = mix(ballast,vec3(.4,.41,.42),1.-smoothstep(.03,.068,abs(d-.387)));
		base = mix(base,ballast,1.-smoothstep(.72,1.08,d+fine*.11));
	}
	// Broad fronts drift over the whole map independently of the camera.
	if (clouds > 0.) {
		vec2 travel = vec2(clock*.0028,-clock*.0015);
		float cover = texture(noise_map,point*.0021 + travel).r;
		float penumbra = smoothstep(.35,.7,cover) * clouds;
		base *= vec3(1.) - penumbra*vec3(.18,.14,.08);
	}
	ROUGHNESS = .89;
	float edge = min(min(point.x,point.y),min(last-point.x,last-point.y));
	if(edge<-.5)base=mix(base*.29,vec3(.008,.017,.03),smoothstep(0.,29.,-edge));
	if(abs(edge+.5)<.055)base+=vec3(.48,.19,.04);
	ALBEDO=base;
}
