shader_type canvas_item;

uniform sampler2D palette_tex : filter_nearest, repeat_disable;

void fragment() {
    float idx_val = texture(TEXTURE, UV).r;
    float pal_u = (floor(idx_val * 255.0 + 0.5) + 0.5) / 256.0;
    COLOR = texture(palette_tex, vec2(pal_u, 0.5));
}
