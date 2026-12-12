shader_type spatial;
uniform sampler2D grit : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D terrain : filter_nearest, repeat_disable;
uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;
uniform vec3 earth : source_color;
uniform int region;
varying vec2 point;
void vertex(){
	point = (MODEL_MATRIX * vec4(VERTEX,1.)).xz;
}
void fragment(){
	vec2 uv = (point+.5)/100.;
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
	vec2 mirror = point.x>49.5 ? 99.-point : point;
	float road = abs(mirror.y-50.);
	if(region==0){
		road = min(abs(abs(point.y-49.5)-25.), abs(abs(point.x-49.5)-15.));
	}else if(region==1){
		road = abs(mirror.y-50.+sin((mirror.x-14.)*.175)*10.);
	}else{
		road = min(road,abs(abs(point.y-49.5)-26.));
	}
	vec3 dirt = region==0? vec3(.136,.15,.152) : earth2;
	base = mix(base,dirt*(.7+fine*.52), (1.-smoothstep(1.12,1.32+patch*.48,road))*(region==0?.94:.34));
	if(region==0 && road<.051 && fract((point.x+point.y)*.46)<.58)base+=.26;
	if(region==2){
		float track = abs(road-.49+fine*.043);
		base *= .95+.16*smoothstep(.07,.114,track)*(1.-smoothstep(.114,.175,track));
		base = mix(base,vec3(.092,.067,.049), (1.-smoothstep(.054,.078,track))*(.27+fine*.42));
	}
	if(tile>.5 && tile<.83 && region==0) {
		float ripples = texture(noise_map,point*vec2(.08,.36)+TIME*.019).r;
		base = mix(vec3(.014,.065,.081),vec3(.063,.244,.25),patch)+smoothstep(.72,.84,ripples)*.25;
		ROUGHNESS=.29;
	}else{
		ROUGHNESS=.9;
	}
	float edge = min(min(point.x,point.y),min(99.-point.x,99.-point.y));
	if(edge<-.5)base=mix(base*.29,vec3(.008,.017,.03),smoothstep(0.,29.,-edge));
	if(abs(edge+.5)<.055)base+=vec3(.48,.19,.04);
	ALBEDO=base;
}
