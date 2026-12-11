shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, blend_mix, depth_draw_never;

// One layer of a low mist patch (MistPatch stacks a few at different heights).
// Rolling noise, thickest in the middle of the patch and thinning to nothing at
// its edges. See-through in a few hard steps (banded with ordered dither on the
// world pixel grid), so it stays pixel art but reads as soft haze. (A pure
// on/off dither looked like a net.) Lit by the Mood light, fogged.

#include "res://shaders/light.gdshaderinc"

uniform vec2 size = vec2(24.0, 14.0);
uniform float seed = 0.0;
// Opacity at the thickest (0..1).
uniform float density = 0.55;
// Shifts this layer's dither pattern (layers don't line up).
uniform float layer = 0.0;
uniform vec4 mist_dark : source_color = vec4(0.42, 0.39, 0.34, 1.0);
uniform vec4 mist_light : source_color = vec4(0.62, 0.58, 0.51, 1.0);
uniform float pixels_per_metre = 1000.0;  // Was 20 (the old pixel grid); now finer than a screen pixel.
uniform float fog_start = 22.0;
uniform float fog_end = 70.0;

varying vec3 world_pos;
varying vec2 obj;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
			mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += vnoise(p) * a;
		p = p * 2.03 + 11.7;
		a *= 0.5;
	}
	return v;
}

float bayer4(vec2 px) {
	int x = int(mod(px.x, 4.0));
	int y = int(mod(px.y, 4.0));
	int idx = x + y * 4;
	float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0,
			3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return (m[idx] + 0.5) / 16.0;
}

void vertex() {
	obj = VERTEX.xz;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 px = floor(obj * pixels_per_metre);
	vec2 q = (px + 0.5) / pixels_per_metre;
	float dith = 0.5;  // No dither any more (centred: 0.5).

	// Rolling: two noise layers drifting different ways.
	float t = TIME;
	vec2 s = vec2(seed * 5.3, seed * 2.1);
	float n = fbm(q * 0.25 + s + vec2(t * 0.06, t * 0.02)) * 0.65 + fbm(q * 0.6 - s + vec2(-t * 0.04, t * 0.05)) * 0.35;
	// Thickest in the middle, nothing at the plane's edges.
	vec2 e = abs(q) / (size * 0.5);
	float edge = (1.0 - smoothstep(0.55, 1.0, e.x)) * (1.0 - smoothstep(0.4, 1.0, e.y));
	float thick = smoothstep(0.25, 0.65, n) * edge * density;
	float a = thick;
	if (a <= 0.005) {
		discard;
	}

	vec3 col = mix(mist_dark.rgb, mist_light.rgb, smoothstep(0.5, 0.7, n));
	col *= light_at(world_pos, dith - 0.5);
	ALBEDO = fogged(col, world_pos, dith - 0.5);
	ALPHA = a;
}
