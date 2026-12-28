shader_type canvas_item;
render_mode unshaded;

uniform float darkness : hint_range(0.0, 1.0) = 0.0;
uniform float near_darkness : hint_range(0.0, 1.0) = 0.34;
uniform float far_darkness : hint_range(0.0, 1.0) = 0.71;
uniform float night_blackout : hint_range(0.0, 1.0) = 1.0;
uniform float night_radius = 128.0;
uniform vec2 observer = vec2(600.0, 400.0);
uniform vec2 view_size = vec2(1200.0, 800.0);
uniform vec2 view_direction = vec2(1.0, 0.0);
uniform float view_edge = 0.258819;
uniform float peripheral_shade : hint_range(0.0, 1.0) = 0.0;
uniform int room_count = 0;
uniform vec4 room_regions[48];
uniform bool beam_active = false;
uniform bool headlights = false;
uniform float beam_radius = 288.0;
uniform float beam_angle = 0.576;
uniform float beam_lengths[33];
uniform int parked_count = 0;
uniform vec4 parked_beams[4];
uniform float parked_lengths[132];

float headlight_strength(float ahead, float side, float cone, float limit, float distance_px) {
	float spread = max(4.0, (ahead - 32.0) * 0.26);
	float lobe = 1.0 - smoothstep(0.0, spread, abs(abs(side) - 12.0));
	return smoothstep(36.0, 50.0, ahead) * (0.36 * cone + 0.64 * lobe) * (1.0 - smoothstep(limit * 0.77, limit, distance_px));
}

void fragment() {
	vec2 position = UV * view_size;
	vec2 offset = position - observer;
	float radius = length(offset);
	float fade = smoothstep(56.0, 320.0, radius);
	float twilight = mix(near_darkness, far_darkness, fade);
	float falloff = smoothstep(night_radius * 0.3, night_radius, radius);
	float unlit = mix(min(near_darkness, night_blackout), night_blackout, falloff);
	float night = darkness * mix(twilight, unlit, darkness);
	float facing = dot(offset, view_direction) / max(radius, 0.00001);
	float edge = 1.0 - smoothstep(view_edge - 0.22, view_edge + 0.22, facing);
	float peripheral = peripheral_shade * edge * smoothstep(8.0, 48.0, radius);

	float room_light = 0.0;
	for (int i = 0; i < room_count; i++) {
		vec4 region = room_regions[i];
		vec2 margins = min(position - region.xy, region.xy + region.zw - position);
		float edge_distance = min(margins.x, margins.y);
		float inside = 0.42 * smoothstep(-11.0, 0.0, edge_distance) + 0.58 * smoothstep(-2.0, 8.0, edge_distance);
		vec2 local = (position - region.xy) / max(region.zw, vec2(1.0)) - 0.5;
		room_light = max(room_light, inside * (1.0 - 0.68 * dot(local, local)));
	}
	float beam = 0.0;
	if (beam_active && radius < beam_radius && (radius < 15.0 || facing > cos(beam_angle))) {
		float side = view_direction.x * offset.y - view_direction.y * offset.x;
		float angle = atan(side, dot(offset, view_direction));
		float index = clamp((angle / beam_angle * 0.5 + 0.5) * 32.0, 0.0, 32.0);
		float limit = mix(beam_lengths[int(index)], beam_lengths[min(int(index) + 1, 32)], fract(index));
		float cone = 1.0 - smoothstep(beam_angle * 0.75, beam_angle, abs(angle));
		if (headlights) {
			beam = headlight_strength(dot(offset, view_direction), side, cone, limit, radius);
		} else {
			beam = max(1.0 - smoothstep(9.0, 15.0, radius), cone * (1.0 - smoothstep(limit * 0.77, limit, radius)));
		}
	}
	// The broad spill fades before the focused centre of the flashlight.
	float spill = 1.0 - smoothstep(0.92, 1.0, facing);
	beam *= 1.0 - 0.22 * spill * smoothstep(15.0, 64.0, radius) - 0.16 * clamp(radius / max(beam_radius, 1.0), 0.0, 1.0);
	for (int i = 0; i < parked_count; i++) {
		vec4 car = parked_beams[i];
		vec2 rel = position - car.xy;
		float ahead = dot(rel, car.zw);
		float side = car.z * rel.y - car.w * rel.x;
		float half_angle = radians(24.0);
		if (ahead > 36.0 && abs(side) < ahead * tan(half_angle)) {
			float angle = atan(side, ahead);
			float ray = clamp((angle / half_angle + 1.0) * 16.0, 0.0, 32.0);
			int base = i * 33;
			float limit = mix(parked_lengths[base + int(ray)], parked_lengths[base + min(int(ray) + 1, 32)], fract(ray));
			float cone = 1.0 - smoothstep(half_angle * 0.75, half_angle, abs(angle));
			beam = max(beam, headlight_strength(ahead, side, cone, limit, length(rel)));
		}
	}
	float light = max(room_light * 0.96, beam * 0.95);
	float shade = 1.0 - (1.0 - night * (1.0 - light)) * (1.0 - peripheral);
	vec3 color = mix(vec3(0.004, 0.008, 0.014), vec3(0.50, 0.32, 0.13), room_light * 0.34);
	COLOR = vec4(color, max(shade, room_light * 0.10));
}
