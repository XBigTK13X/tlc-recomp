shader_type canvas_item;

const float SOFT_BORDER = 0.5;

void fragment() {
	vec2 native_position = UV / TEXTURE_PIXEL_SIZE;
	vec2 border = clamp(fwidth(native_position), vec2(SOFT_BORDER), vec2(1.0));
	vec2 from_center = native_position - 0.5;
	vec2 blend = clamp((fract(from_center) - 0.5) / border + 0.5, 0.0, 1.0);
	COLOR = texture(TEXTURE, (floor(from_center) + 0.5 + blend) * TEXTURE_PIXEL_SIZE);
}
