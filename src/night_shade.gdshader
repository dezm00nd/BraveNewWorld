shader_type canvas_item;
render_mode unshaded;

uniform float darkness : hint_range(0.0, 1.0) = 0.0;
uniform float near_darkness : hint_range(0.0, 1.0) = 0.34;
uniform float far_darkness : hint_range(0.0, 1.0) = 0.71;
uniform vec2 observer = vec2(0.5);
uniform vec2 view_direction = vec2(1.0, 0.0);
uniform float view_edge = 0.258819;
uniform float peripheral_shade : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 offset = (UV - observer) * vec2(1.5, 1.0);
	float radius = length(offset);
	float fade = smoothstep(0.07, 0.40, radius);
	float night = darkness * mix(near_darkness, far_darkness, fade);
	float facing = dot(offset, view_direction) / max(radius, 0.00001);
	float edge = 1.0 - smoothstep(view_edge - 0.025, view_edge + 0.025, facing);
	float peripheral = peripheral_shade * edge * smoothstep(0.01, 0.06, radius);
	COLOR = vec4(0.024, 0.045, 0.096, 1.0 - (1.0 - night) * (1.0 - peripheral));
}
