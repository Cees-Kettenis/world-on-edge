shader_type canvas_item;
render_mode unshaded;
uniform sampler2D live : filter_nearest, repeat_disable;
uniform sampler2D explored : filter_nearest, repeat_disable;
uniform vec4 palette[4];

void fragment() {
	int tile = int(round(texture(TEXTURE, UV).r * 255.0));
	float shade = texture(live, UV).r > 0.0 ? 1.0 : (texture(explored, UV).r > 0.0 ? 0.58 : 0.37);
	COLOR = vec4(palette[tile].rgb * shade, 1.0);
}
