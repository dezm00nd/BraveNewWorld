shader_type canvas_item;
render_mode unshaded;

uniform sampler2D relief : repeat_enable, filter_linear_mipmap;
uniform float wetness;
uniform float snow_cover;
uniform float rain;
uniform float elapsed;
uniform vec2 offset;
uniform int paved_count;
uniform vec4 paved[24];
varying vec2 ground;
varying float terrain_mask;

void vertex() {
	ground = VERTEX;
	terrain_mask = COLOR.r;
}

float rings(vec2 p) {
	vec2 cell = floor(p);
	float seed = textureLod(relief, cell * 0.137, 0.0).r;
	float phase = fract(elapsed * 2.6 + seed * 12.0);
	vec2 center = fract(seed * vec2(17.0, 7.0));
	float radius = length((fract(p) - 0.27 - center * 0.46) * vec2(1.0, 1.38));
	float edge = 1.0 - smoothstep(0.004, 0.023, abs(radius - phase * 0.26));
	return edge * (1.0 - phase) * smoothstep(0.0, 0.14, phase);
}

void fragment() {
	// Town quads are black. Outside town only water has opaque terrain texels.
	float land = 1.0 - smoothstep(0.55, 0.92, COLOR.a) * terrain_mask;
	vec2 p = ground + offset;
	float pavement = 0.0;
	for (int i = 0; i < paved_count; i++) {
		vec2 edge = min(ground - paved[i].xy, paved[i].zw - ground);
		pavement = max(pavement, smoothstep(-2.0, 6.0, min(edge.x, edge.y)));
	}
	float basin = texture(relief, p * vec2(0.00036, 0.00060)).r;
	float hummock = texture(relief, p * 0.00165).r;
	float grit = texture(relief, p * 0.012).r;
	float height = basin * 0.70 + hummock * 0.23 + grit * 0.07;
	float depth = 0.25 + wetness * (0.105 + 0.05 * pavement) - height;
	float pool = smoothstep(-0.004, 0.008, depth) * smoothstep(0.0, 0.14, wetness);
	float damp = smoothstep(-0.10, 0.0, depth);
	float moisture = smoothstep(0.0, 0.45, wetness);
	vec3 color = vec3(0.026, 0.054, 0.077);
	float alpha = moisture * (0.16 + damp * 0.24);
	if (pool > 0.0) {
		vec2 drift = vec2(elapsed * 0.0024, 0.0);
		float reflection = texture(relief, p * vec2(0.0006, 0.0011) + drift + 0.003 * grit).r;
		float wave = texture(relief, p * vec2(0.002, 0.023) - drift * 5.0).r;
		vec3 water = mix(vec3(0.11, 0.17, 0.20), vec3(0.65, 0.74, 0.79), reflection + (wave - 0.5) * 0.30);
		water += 0.12 * (1.0 - smoothstep(0.0, 0.012, depth));
		if (rain > 0.01) {
			water += 0.65 * rain * rings(p / 46.0);
		}
		color = mix(color, water, pool);
		alpha = mix(alpha, 0.64 + 0.12 * pavement, pool);
	}
	float drift = 0.48 * basin + 0.38 * hummock + 0.14 * grit;
	float thickness = snow_cover * 0.70 + drift - 0.74 - 0.16 * pavement;
	float cover = smoothstep(-0.045, 0.035, thickness) * smoothstep(0.0, 0.08, snow_cover);
	float shade = clamp(0.42 + (drift - 0.5) * 1.55 + (grit - 0.5) * 0.46, 0.0, 1.0);
	vec3 snow = mix(vec3(0.68, 0.76, 0.85), vec3(1.0, 0.996, 0.965), shade);
	snow -= vec3(0.12, 0.10, 0.07) * (1.0 - smoothstep(0.0, 0.055, thickness));
	color = mix(color, snow, cover);
	alpha = mix(alpha, 0.78 + 0.15 * smoothstep(0.0, 0.5, thickness) - 0.19 * pavement, cover);
	COLOR = vec4(color, alpha * land);
}
