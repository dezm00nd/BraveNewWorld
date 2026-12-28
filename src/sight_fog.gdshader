shader_type canvas_item;
render_mode unshaded;

uniform sampler2D coverage : filter_linear, repeat_disable;
uniform sampler2D scene : hint_screen_texture, filter_nearest, repeat_disable;

void fragment() {
	// Blur the union of shadows so overlapping walls never compound the darkness.
	vec2 texel = 1.0 / vec2(textureSize(coverage, 0));
	vec2 local = UV * vec2(1200.0, 800.0);
	float distance_fade = smoothstep(65.0, 460.0, length(local - vec2(600.0, 400.0)));
	vec2 step_uv = texel * mix(1.2, 2.5, distance_fade);
	float mask = 0.0;
	for (int y = 0; y < 4; y++) {
		for (int x = 0; x < 4; x++) {
			vec2 offset = vec2(float(x), float(y)) - 1.5;
			vec2 weight = 2.5 - abs(offset);
			mask += texture(coverage, UV + step_uv * offset).a * weight.x * weight.y;
		}
	}
	float opacity = mask / 36.0;
	vec3 surroundings = texture(scene, SCREEN_UV).rgb;
	float value = dot(surroundings, vec3(0.299, 0.587, 0.114));
	// A neutral veil softens contrast without shifting the original hues.
	vec3 faded = mix(vec3(value), surroundings, 0.80);
	COLOR = vec4(mix(faded, vec3(0.20), 0.20), opacity);
}
