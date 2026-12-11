shader_type spatial;
render_mode unshaded, cull_disabled;

// The blood river under the bridge (BloodBridge): a thick red flow running
// sideways (`flow` m/s along local x; the sign is the direction). Streaks drawn
// out along the flow, dark clots drifting with it, bright arterial ribbons, a
// wet sheen, darker and frothing along the banks, flushing on the heartbeat.
// Pixel-snapped and dithered like the ground; lit and fogged like it too.

global uniform float beat_time;
#include "res://shaders/light.gdshaderinc"

uniform float flow = 1.2;
uniform float half_width = 6.0;
uniform float pixels_per_metre = 1000.0;  // Was 20 (the old pixel grid); now finer than a screen pixel.
// The bridge's pillars (local x, z): the blood parts round them in a V-shaped wake.
uniform vec2 pillars[4];
uniform float fog_start = 22.0;
uniform float fog_end = 70.0;

uniform vec4 blood_bright : source_color = vec4(0.78, 0.10, 0.08, 1.0);
uniform vec4 blood_color : source_color = vec4(0.42, 0.03, 0.04, 1.0);
uniform vec4 blood_deep : source_color = vec4(0.20, 0.01, 0.02, 1.0);
uniform vec4 blood_sheen : source_color = vec4(0.80, 0.42, 0.38, 1.0);
uniform vec4 clot_color : source_color = vec4(0.12, 0.02, 0.03, 1.0);
uniform vec4 froth_color : source_color = vec4(0.48, 0.25, 0.21, 1.0);

const float BEAT_PERIOD = 1.2;
const float BEAT_TRAVEL = 0.035;

varying vec3 world_pos;
varying vec2 local;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	local = VERTEX.xz;
}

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
		v += a * vnoise(p);
		p = p * 2.03 + vec2(17.1, 9.3);
		a *= 0.5;
	}
	return v / 0.9375;
}

// x = distance to the nearest cell point, y = that cell's id.
vec2 cells(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float d1 = 8.0;
	float id = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 r = g + vec2(hash21(i + g), hash21(i + g + 4.1)) - f;
			float d = dot(r, r);
			if (d < d1) {
				d1 = d;
				id = hash21(i + g + 3.7);
			}
		}
	}
	return vec2(sqrt(d1), id);
}

float bayer4(vec2 px) {
	int x = int(mod(px.x, 4.0));
	int y = int(mod(px.y, 4.0));
	float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0,
			3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return (m[x + y * 4] + 0.5) / 16.0;
}

float ridge(float n) {
	return 1.0 - abs(n * 2.0 - 1.0);
}

float beat_pulse(float phase) {
	return exp(-pow((phase - 0.05) / 0.05, 2.0)) + 0.6 * exp(-pow((phase - 0.24) / 0.05, 2.0));
}

void fragment() {
	vec2 q = local;
	vec3 view = normalize(CAMERA_POSITION_WORLD - world_pos);
	float dith = 0.0;  // No dither any more (high fidelity, not pixel art).
	float away = max(light_center.z + 1.5 - world_pos.z, 0.0);
	float pulse = beat_pulse(fract(beat_time / BEAT_PERIOD - away * BEAT_TRAVEL / BEAT_PERIOD));
	// 0 at the banks, 1 mid-stream: the middle runs fastest.
	float mid = 1.0 - clamp(abs(q.y) / half_width, 0.0, 1.0);
	float speed = flow * (0.55 + 0.6 * mid);
	vec2 f = vec2(q.x - TIME * speed, q.y);
	// Swirls: the flow bends a little round slow eddies.
	f.y += (fbm(f * 0.2 + 3.0) - 0.5) * 1.2;

	float body = fbm(f * vec2(0.22, 0.9)) + mid * 0.25 + dith * 0.12;
	vec3 col = mix(blood_deep.rgb, blood_color.rgb, smoothstep(0.5, 0.6, body));
	float h = body * 0.02;  // Surface height (metres), for the light to play on.
	float matte = 0.0;  // 1 = dull froth.
	// Deep slow patches, nearly black.
	float deep = fbm(vec2(q.x - TIME * speed * 0.6, q.y) * 0.09 + 50.0);
	col = mix(col, clot_color.rgb, 0.7 * smoothstep(0.58, 0.66, deep));
	// Bright arterial ribbons drawn out along the flow; brighter on the beat.
	float streak = ridge(vnoise(f * vec2(0.35, 2.4) + 9.0));
	col = mix(col, blood_bright.rgb, smoothstep(0.93, 0.96, streak + pulse * 0.02));
	h += streak * 0.008;
	// Wet sheen sliding faster than the blood.
	float sheen = ridge(vnoise(vec2(q.x - TIME * speed * 1.6, q.y) * vec2(0.5, 1.8) + 40.0));
	h += sheen * 0.004;  // The real lights shine on it now (was a painted sheen).
	// Dark clots drifting with it.
	vec2 c = cells(f * vec2(0.5, 0.8) + 20.0);
	if (c.y < 0.22 && c.x < 0.18 + vnoise(q * 6.0) * 0.12) {
		col = c.x < 0.1 ? clot_color.rgb : blood_deep.rgb;
	}
	// Bubbles rising, swelling and popping as they drift.
	vec2 bf = vec2(q.x - TIME * speed, q.y) * 1.3 + 80.0;
	vec2 bi = floor(bf);
	float bid = hash21(bi);
	if (bid < 0.08) {
		float life = fract(TIME * (0.25 + bid * 2.0) + bid * 13.0);
		vec2 bc = bi + 0.25 + 0.5 * vec2(hash21(bi + 2.3), hash21(bi + 5.1));
		float bd = length(bf - bc) / 1.3;
		float r = 0.04 + life * 0.14;
		if (life < 0.85) {
			if (bd < r) col = bd > r - 0.025 ? blood_sheen.rgb : (bd < r * 0.35 ? blood_sheen.rgb : blood_color.rgb);
		} else {
			float ring = r + (life - 0.85) * 2.0;
			if (abs(bd - ring) < 0.02) col = blood_bright.rgb;  // Popped: a ring spreading.
		}
	}
	// Wakes: froth parting round each pillar downstream, a dark eddy behind it.
	for (int i = 0; i < 4; i++) {
		vec2 d = q - pillars[i];
		float along = d.x * sign(flow);
		float r = length(d);
		if (r < 0.45 && r > 0.25) {
			col = froth_color.rgb * (0.7 + 0.3 * vnoise(q * 9.0 + TIME * 3.0));
			matte = 1.0;
		}
		if (along > 0.0 && along < 3.5) {
			float arm = abs(abs(d.y) - 0.25 - along * 0.32);
			float chop = vnoise(vec2(along * 4.0 - TIME * abs(flow) * 4.0, d.y * 5.0));
			if (arm < 0.05 + 0.03 * chop && chop + dith * 0.3 > 0.35 + along * 0.12) col = froth_color.rgb * (0.6 + 0.4 * chop);
			if (abs(d.y) < 0.2 + along * 0.15 && along < 2.0) col = mix(col, clot_color.rgb, 0.4 * (1.0 - along * 0.5));
		}
	}
	// Banks: darker, with froth (pinkish scum) caught along them.
	float bank = smoothstep(0.75, 1.0, abs(q.y) / half_width);
	col = mix(col, clot_color.rgb, bank * 0.6);
	float froth = vnoise(vec2(f.x * 1.5, q.y * 4.0) + 70.0);
	if (bank > 0.3 && froth + dith * 0.2 > 0.72 - bank * 0.15) col = froth_color.rgb * (0.6 + 0.4 * froth);

	matte = max(matte, bank * 0.7);

	// Lit by the real lights: wet and glossy, dull froth and banks.
	vec3 n = bump_normal(normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz), world_pos, h);
	col = shade(col, n, world_pos, view, mix(110.0, 10.0, matte), mix(1.3, 0.1, matte)) * (1.0 + 0.08 * pulse);
	ALBEDO = fogged(col, world_pos, 0.0);
}
