shader_type canvas_item;
render_mode unshaded;

uniform vec2 viewport_size = vec2(480.0, 840.0);
uniform vec2 board_half_size = vec2(216.0, 259.2);
uniform vec2 play_background_band = vec2(0.0);
uniform float restored_light : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 offset = abs((UV - vec2(0.5)) * viewport_size);
	// Match the indigo, violet and peach sampled from the background sky.
	vec3 night_blue = vec3(32.0, 32.0, 170.0) / 255.0;
	vec3 twilight_violet = vec3(152.0, 70.0, 229.0) / 255.0;
	vec3 dawn_peach = vec3(252.0, 202.0, 139.0) / 255.0;

	float center = 1.0 - smoothstep(0.84, 1.27, max(offset.x / board_half_size.x, offset.y / board_half_size.y));
	if (play_background_band.y > play_background_band.x) {
		float y = UV.y * viewport_size.y;
		float top_fade = smoothstep(play_background_band.x, play_background_band.x + 12.0, y);
		float bottom_fade = 1.0 - smoothstep(play_background_band.y - 12.0, play_background_band.y, y);
		float sides = 1.0 - smoothstep(188.0, 240.0, offset.x);
		center = top_fade * bottom_fade * sides;
		offset.y = abs(y - (play_background_band.x + play_background_band.y) * 0.5);
	}
	float radiance = 1.0 - smoothstep(16.0, 300.0, length(offset));
	float dawn = pow(restored_light, 8.0);
	vec3 shade = mix(night_blue, twilight_violet, restored_light * (0.35 + 0.55 * radiance));
	shade = mix(shade, dawn_peach, dawn);
	float opacity = center * mix(0.86, 0.58, dawn);
	COLOR = vec4(shade, opacity);
}
