shader_type canvas_item;
render_mode unshaded;

uniform vec2 viewport_size = vec2(480.0, 840.0);
uniform float restored_light : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 offset = abs((UV - vec2(0.5)) * viewport_size);
	vec3 parchment = vec3(1.0, 0.953, 0.875);
	vec3 dusk = vec3(0.19, 0.10, 0.24);
	vec3 amber = vec3(0.67, 0.30, 0.31);
	vec3 sunlight = vec3(1.0, 0.75, 0.42);

	float center = 1.0 - smoothstep(0.84, 1.27, max(offset.x, offset.y) / 216.0);
	float radiance = 1.0 - smoothstep(16.0, 300.0, length(offset));
	float dawn = pow(restored_light, 8.0);
	vec3 shade = mix(dusk, amber, restored_light * (0.35 + 0.55 * radiance));
	shade = mix(shade, sunlight, dawn);
	vec3 paper = mix(parchment, sunlight, radiance * restored_light * 0.40);

	COLOR = vec4(mix(paper, shade, center), 1.0);
}
