shader_type canvas_item;
render_mode unshaded;

uniform float darkness : hint_range(0.0, 1.0) = 0.0;
uniform float near_darkness : hint_range(0.0, 1.0) = 0.34;
uniform float far_darkness : hint_range(0.0, 1.0) = 0.71;
uniform vec2 observer = vec2(0.5);

void fragment() {
	vec2 offset = (UV - observer) * vec2(1.5, 1.0);
	float fade = smoothstep(0.07, 0.40, length(offset));
	COLOR = vec4(0.024, 0.045, 0.096, darkness * mix(near_darkness, far_darkness, fade));
}
