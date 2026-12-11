shader_type spatial;
render_mode unshaded, cull_disabled;

// A pool of black machine oil on the ground (a flat plane, see OilPool).
// Pixel-snapped and dithered like the ground. Dead tech, so it doesn't pulse
// with the heartbeat: it's still, glossy and black, with slow drifting patches
// of rainbow film, a few cold sky glints, a dark soaked rim with loose splatters,
// and rings spreading where the drips land.

uniform float seed = 0.0;
// The plane's size in metres (the pool fills most of it).
uniform vec2 size = vec2(2.0, 2.0);
// Where drips land (object space, metres) and how often; drip_on 0 = no drips.
uniform vec2 drip = vec2(0.0, 0.0);
uniform float drip_on = 0.0;
uniform float drip_period = 0.9;
uniform float pixels_per_metre = 1000.0;  // Was 20 (the old pixel grid); now finer than a screen pixel.

uniform vec4 oil : source_color = vec4(0.018, 0.017, 0.02, 1.0);
uniform vec4 oil_light : source_color = vec4(0.06, 0.06, 0.07, 1.0);
uniform vec4 rim : source_color = vec4(0.08, 0.065, 0.05, 1.0);
uniform vec4 glint : source_color = vec4(0.62, 0.64, 0.6, 1.0);

uniform float fog_start = 22.0;
uniform float fog_end = 70.0;

#include "res://shaders/light.gdshaderinc"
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

// Thin-film colours: dark and murky, so they read as a sheen on black oil.
vec3 film(float h) {
	int i = int(mod(floor(h * 6.0), 6.0));
	if (i == 0) return vec3(0.20, 0.07, 0.28);  // violet
	if (i == 1) return vec3(0.07, 0.16, 0.34);  // blue
	if (i == 2) return vec3(0.05, 0.30, 0.27);  // teal
	if (i == 3) return vec3(0.28, 0.32, 0.08);  // yellow-green
	if (i == 4) return vec3(0.38, 0.19, 0.05);  // amber
	return vec3(0.32, 0.06, 0.18);              // magenta
}

void vertex() {
	obj = VERTEX.xz;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 q = obj;
	float dith = 0.0;
	vec3 view = normalize(CAMERA_POSITION_WORLD - world_pos);
	float h = 0.0;  // Surface height (metres), for the light to play on.
	float matte = 0.0;  // 1 = the dull soaked rim.
	vec2 s = vec2(seed * 3.7, seed * 1.9);

	// Outline: a warped blob that fills most of the plane.
	vec2 d = q / (size * 0.5);
	float r = length(d);
	float edge = 0.74 + 0.32 * (fbm(q * 1.4 + s) - 0.5) * 2.0 + 0.08 * (vnoise(q * 5.0 + s) - 0.5);
	float inside = edge - r;
	// Loose splatters round the edge.
	vec2 cell = floor(q / 0.22);
	vec2 centre = (cell + 0.25 + 0.5 * vec2(hash21(cell + s), hash21(cell + s + 3.1))) * 0.22;
	float drop = hash21(cell + s + 7.7) > 0.86 && r < 1.12 ? 0.07 * hash21(cell + 1.3) + 0.02 - length(q - centre) : -1.0;
	if (inside + dith * 0.04 < 0.0 && drop < 0.0) {
		discard;
	}

	vec3 col = oil.rgb;
	// Slow, still surface: a faint lighter swell and drifting rainbow film patches.
	float t = TIME;
	float body = fbm(q * 0.8 + s + vec2(t * 0.01, -t * 0.007));
	col = mix(col, oil_light.rgb, smoothstep(0.58, 0.68, body));
	h += body * 0.006;
	float sheet = fbm(q * 0.55 + s * 2.0 + vec2(t * 0.02, t * 0.013));
	if (sheet > 0.48) {
		float film_h = fbm(q * 1.6 + s + vec2(-t * 0.03, t * 0.02)) * 3.0 + t * 0.015;
		float strength = smoothstep(0.52, 0.66, sheet);
		col = mix(col, film(film_h), (0.35 + 0.35 * strength) * smoothstep(0.48, 0.54, sheet));
	}
	// Cold sky glints (sharp, sparse, shifting very slowly).
	float g = vnoise(q * 3.0 + s + vec2(t * 0.05, 0.0));
	col = mix(col, glint.rgb, smoothstep(0.92, 0.97, g) * 0.5);  // Faint: the real lights glint on it now.

	// Drips: rings spreading from where they land.
	if (drip_on > 0.5) {
		float dd = length(q - drip);
		for (int k = 0; k < 3; k++) {
			float age = fract(t / drip_period + float(k) / 3.0);
			float ring = age * 0.8;
			float wave = (1.0 - smoothstep(0.0, 0.04, abs(dd - ring))) * (1.0 - smoothstep(0.6, 0.9, age));
			col = mix(col, glint.rgb, 0.3 * wave * (1.0 - age));
			h += wave * 0.004 * (1.0 - age);
		}
		if (dd < 0.06) col = oil_light.rgb;
	}

	// Soaked dark rim on the concrete.
	matte = (1.0 - smoothstep(0.03, 0.06, inside)) * step(0.0, inside);
	col = mix(col, rim.rgb, matte);

	// Lit by the real lights: glossy black, so the lamps and torches glint on it.
	vec3 n = bump_normal(normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz), world_pos, h);
	col = shade(col, n, world_pos, view, mix(140.0, 10.0, matte), mix(1.6, 0.1, matte));
	ALBEDO = fogged(col, world_pos, 0.0);
}
