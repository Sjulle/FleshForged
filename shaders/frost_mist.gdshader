shader_type spatial;
// Frost Bloom's cold mist (FrostBloomFx): a flat layer over the ground that
// rolls out from the middle with the burst, thickest at its edge, wispy
// (noise drifting), then thins away. A few layers are stacked low.
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, shadows_disabled;

uniform float t = 0.0;  // Seconds since the burst.
uniform vec2 radius = vec2(3.5);  // Metres: how far it rolls (along, across), a little past the spikes.
uniform vec2 size = vec2(9.0);  // Metres: the plane's sides.
uniform float life = 1.3;  // Seconds until it is gone.
uniform float seed = 0.0;
uniform vec4 color : source_color = vec4(0.72, 0.9, 1.0, 0.55);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void fragment() {
	vec2 p = (UV - 0.5) * size;
	float d = length(p / radius);
	float front = 0.2 + 1.0 * (1.0 - exp(-t * 4.5));  // Rolls out fast, then slows.
	float body = smoothstep(front, front - 0.35, d) * (0.25 + 0.75 * smoothstep(front - 0.7, front - 0.1, d));
	vec2 q = p * 0.9 + vec2(seed, seed * 1.7);
	float n = noise(q + vec2(t * 0.4, -t * 0.25)) * 0.6 + noise(q * 2.3 - vec2(t * 0.3, 0.0)) * 0.4;
	float fade = smoothstep(0.0, 0.12, t) * (1.0 - smoothstep(life * 0.35, life, t));  // Rolls in, not a flash.
	ALBEDO = color.rgb;
	ALPHA = clamp(body * smoothstep(0.25, 0.75, n) * color.a * fade, 0.0, 1.0);
}
