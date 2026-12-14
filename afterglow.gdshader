shader_type canvas_item;
render_mode unshaded;

uniform vec2 viewport_size = vec2(480.0, 840.0);
uniform vec2 board_half_size = vec2(216.0, 259.2);
uniform float restored_light : hint_range(0.0, 1.0) = 0.0;
uniform float completion_glow : hint_range(0.0, 1.0) = 0.0;
uniform vec3 background_color = vec3(0.098, 0.098, 0.439);

void fragment() {
	vec2 from_center = (UV - vec2(0.5)) * viewport_size;
	vec2 offset = abs(from_center);
	vec3 twilight_violet = vec3(152.0, 70.0, 229.0) / 255.0;

	float center = 1.0 - smoothstep(0.84, 1.27, max(offset.x / board_half_size.x, offset.y / board_half_size.y));
	float radiance = 1.0 - smoothstep(16.0, 300.0, length(offset));
	vec3 shade = mix(background_color, twilight_violet, restored_light * (0.35 + 0.55 * radiance));
	float opacity = center * restored_light * 0.45;

	float radius = length(from_center) / max(viewport_size.x, viewport_size.y);
	float angle = atan(from_center.y, from_center.x + 0.0001);
	float rays = smoothstep(0.25, 0.92, cos(angle * 14.0 + 0.5));
	float halo = 1.0 - smoothstep(0.02, 0.43, radius);
	float ray_fade = smoothstep(0.04, 0.18, radius) * (1.0 - smoothstep(0.24, 0.61, radius));
	float light_theme = smoothstep(0.3, 0.65, background_color.g);
	vec3 sunlight = mix(vec3(0.94, 0.82, 0.66), vec3(1.0, 0.94, 0.80), light_theme);
	float sunburst = (halo * 0.19 + rays * ray_fade * 0.24) * mix(1.0, 0.82, light_theme);
	COLOR = vec4(mix(shade, sunlight, completion_glow), mix(opacity, sunburst, completion_glow));
}
