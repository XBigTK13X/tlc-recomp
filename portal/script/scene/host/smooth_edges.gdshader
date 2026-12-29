shader_type canvas_item;

const float SAME_COLOR = 0.06;
const float EDGE_WEIGHT = 4.0;
const float SLOPE_RATIO = 2.0;

vec3 pixel(sampler2D picture, vec2 center, vec2 pixel_size, vec2 offset) {
	return textureLod(picture, (center + offset) * pixel_size, 0.0).rgb;
}

float difference(vec3 first, vec3 second) {
	vec3 change = first - second;
	float brightness = dot(change, vec3(0.299, 0.587, 0.114));
	return abs(brightness) + 0.15 * (abs(change.r - brightness) + abs(change.b - brightness));
}

bool same(vec3 first, vec3 second) {
	return difference(first, second) < SAME_COLOR;
}

float coverage(vec2 inside, vec2 slope, float threshold, float output_pixel) {
	return clamp((dot(inside, slope) - threshold) / (length(slope) * output_pixel) + 0.5, 0.0, 1.0);
}

vec4 cut_corner(vec2 inside, float output_pixel, vec3 here,
		vec3 side, vec3 below, vec3 corner,
		vec3 above, vec3 above_side, vec3 behind, vec3 below_behind,
		vec3 far_side, vec3 far_side_below, vec3 far_below, vec3 far_below_side) {
	if (same(here, side) || same(here, below)) {
		return vec4(0.0);
	}
	float along_edge = difference(here, above_side) + difference(here, below_behind)
			+ difference(corner, far_below) + difference(corner, far_side)
			+ EDGE_WEIGHT * difference(below, side);
	float across_edge = difference(below, behind) + difference(below, far_below_side)
			+ difference(side, far_side_below) + difference(side, above)
			+ EDGE_WEIGHT * difference(here, corner);
	if (along_edge >= across_edge) {
		return vec4(0.0);
	}
	bool side_ends = !same(side, above) && !same(side, above_side);
	bool below_ends = !same(below, behind) && !same(below, below_behind);
	bool line_continues = same(here, above_side) || same(here, below_behind);
	bool corner_is_open = same(here, corner)
			&& ((!same(side, far_side) && !same(side, far_side_below))
			|| (!same(below, far_below) && !same(below, far_below_side)));
	if (!(side_ends || below_ends || line_continues || corner_is_open)) {
		return vec4(0.0);
	}
	float amount = coverage(inside, vec2(1.0, 1.0), 1.5, output_pixel);
	float shallow = difference(side, below_behind);
	float steep = difference(below, above_side);
	if (SLOPE_RATIO * shallow <= steep && !same(here, below_behind) && !same(behind, below_behind)) {
		amount = max(amount, coverage(inside, vec2(0.5, 1.0), 1.0, output_pixel));
	}
	if (SLOPE_RATIO * steep <= shallow && !same(here, above_side) && !same(above, above_side)) {
		amount = max(amount, coverage(inside, vec2(1.0, 0.5), 1.0, output_pixel));
	}
	return vec4(difference(here, side) <= difference(here, below) ? side : below, amount);
}

void fragment() {
	vec2 native_position = UV / TEXTURE_PIXEL_SIZE;
	vec2 output_size = fwidth(native_position);
	float output_pixel = max(output_size.x, output_size.y);
	vec2 center = floor(native_position) + 0.5;
	vec2 inside = fract(native_position);
	vec2 opposite = 1.0 - inside;

	vec3 here = pixel(TEXTURE, center, TEXTURE_PIXEL_SIZE, vec2(0.0, 0.0));
	vec3 north = pixel(TEXTURE, center, TEXTURE_PIXEL_SIZE, vec2(0.0, -1.0));
	vec3 south = pixel(TEXTURE, center, TEXTURE_PIXEL_SIZE, vec2(0.0, 1.0));
	vec3 west = pixel(TEXTURE, center, TEXTURE_PIXEL_SIZE, vec2(-1.0, 0.0));
	vec3 east = pixel(TEXTURE, center, TEXTURE_PIXEL_SIZE, vec2(1.0, 0.0));
	vec3 result = here;

	if (here != north || here != south || here != west || here != east) {
		vec3 north_west = pixel(TEXTURE, center, TEXTURE_PIXEL_SIZE, vec2(-1.0, -1.0));
		vec3 north_east = pixel(TEXTURE, center, TEXTURE_PIXEL_SIZE, vec2(1.0, -1.0));
		vec3 south_west = pixel(TEXTURE, center, TEXTURE_PIXEL_SIZE, vec2(-1.0, 1.0));
		vec3 south_east = pixel(TEXTURE, center, TEXTURE_PIXEL_SIZE, vec2(1.0, 1.0));
		vec3 far_north = pixel(TEXTURE, center, TEXTURE_PIXEL_SIZE, vec2(0.0, -2.0));
		vec3 far_north_west = pixel(TEXTURE, center, TEXTURE_PIXEL_SIZE, vec2(-1.0, -2.0));
		vec3 far_north_east = pixel(TEXTURE, center, TEXTURE_PIXEL_SIZE, vec2(1.0, -2.0));
		vec3 far_south = pixel(TEXTURE, center, TEXTURE_PIXEL_SIZE, vec2(0.0, 2.0));
		vec3 far_south_west = pixel(TEXTURE, center, TEXTURE_PIXEL_SIZE, vec2(-1.0, 2.0));
		vec3 far_south_east = pixel(TEXTURE, center, TEXTURE_PIXEL_SIZE, vec2(1.0, 2.0));
		vec3 far_west = pixel(TEXTURE, center, TEXTURE_PIXEL_SIZE, vec2(-2.0, 0.0));
		vec3 far_west_north = pixel(TEXTURE, center, TEXTURE_PIXEL_SIZE, vec2(-2.0, -1.0));
		vec3 far_west_south = pixel(TEXTURE, center, TEXTURE_PIXEL_SIZE, vec2(-2.0, 1.0));
		vec3 far_east = pixel(TEXTURE, center, TEXTURE_PIXEL_SIZE, vec2(2.0, 0.0));
		vec3 far_east_north = pixel(TEXTURE, center, TEXTURE_PIXEL_SIZE, vec2(2.0, -1.0));
		vec3 far_east_south = pixel(TEXTURE, center, TEXTURE_PIXEL_SIZE, vec2(2.0, 1.0));

		vec4 south_east_cut = cut_corner(inside, output_pixel, here,
				east, south, south_east, north, north_east, west, south_west,
				far_east, far_east_south, far_south, far_south_east);
		vec4 south_west_cut = cut_corner(vec2(opposite.x, inside.y), output_pixel, here,
				west, south, south_west, north, north_west, east, south_east,
				far_west, far_west_south, far_south, far_south_west);
		vec4 north_east_cut = cut_corner(vec2(inside.x, opposite.y), output_pixel, here,
				east, north, north_east, south, south_east, west, north_west,
				far_east, far_east_north, far_north, far_north_east);
		vec4 north_west_cut = cut_corner(opposite, output_pixel, here,
				west, north, north_west, south, south_west, east, north_east,
				far_west, far_west_north, far_north, far_north_west);

		vec4 strongest = south_east_cut;
		strongest = south_west_cut.a > strongest.a ? south_west_cut : strongest;
		strongest = north_east_cut.a > strongest.a ? north_east_cut : strongest;
		strongest = north_west_cut.a > strongest.a ? north_west_cut : strongest;
		result = mix(here, strongest.rgb, strongest.a);
	}
	COLOR = vec4(result, 1.0);
}
