shader_type canvas_item;
uniform sampler2D palette_texture : filter_nearest;
void fragment() {
	vec4 index_sample = texture(TEXTURE, UV);
	int palette_index = int(round(index_sample.r * 255.0));
	vec4 palette_color = texelFetch(palette_texture, ivec2(palette_index, 0), 0);
	COLOR = vec4(palette_color.rgb, index_sample.a);
}
