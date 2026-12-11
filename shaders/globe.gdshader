shader_type canvas_item;
// A HUD globe (HudGlobe): a glass sphere of thick liquid over its painted
// iron frame (GlobeArt). The rect is the whole frame; the glass is a circle
// of `radius` (UV units).
// `mode` 0, life (Jacob: thick flowing blood with living things in it that
// try to escape): a slow heavy current turning in the globe with glossy
// streaks along it, crusted clots, a few big slow bubbles (sludge, not
// liquid: everything moves slowly); larvae / leech-worms swim in it at
// different depths, now and then one presses against the glass (sharp, pale,
// its round toothed mouth working) and is pulled back; now and then a small
// clawed hand presses flat on the glass and slides down. They thrash after a
// hit (`thrash`) and press the glass more at low life (`low`). A sticky film
// stays on the glass above the level after a hit and drains down (`stain`).
// `mode` 1, mana: dark navy oil, slowly marbling, a faint rainbow sheen.
// Life only: the force field as a blue bar with a cyan core round the very
// edge of the glass (overlapping it by a hair), emptying clockwise from the
// top; flares on hits, crackles and breaks when it runs out.

uniform int mode = 0;
uniform float fill : hint_range(0.0, 1.0) = 1.0;
uniform float stain = 1.0;      // Top of the sticky film (0..1 like fill, >= fill).
uniform float slosh = 0.0;      // Surface tilt (-1..1), springs back.
uniform float wave = 0.0;       // Surface wave height, from hits.
uniform float flash = 0.0;      // Hit flash 0..1.
uniform float beat = 0.0;       // Heartbeat 0..1.
uniform float low = 0.0;        // 0..1: how close to empty.
uniform float thrash = 0.0;     // 0..1: the things inside thrash (after a hit).
uniform float stir = 0.0;       // Mana: whirl speed-up after spending.
uniform float ff = 0.0;         // Force field fraction.
uniform float ff_flash = 0.0;   // FF took a hit.
uniform float ff_break = 0.0;   // FF just broke (1 -> 0).
uniform float radius = 0.34;
uniform float bezel = 0.372;    // Outer radius of the frame's bezel (the FF bar sits on it).
uniform float tilt = 0.0;       // The vessel's rotation (radians): the liquid settles to the screen's down (HudFlask tips over; 0 for the globes).

const int WORMS = 5;
const int SEGMENTS = 7;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int k = 0; k < 4; k++) {
		v += a * noise(p);
		p = p * 2.07 + 1.3;
		a *= 0.5;
	}
	return v;
}

mat2 rot(float a) {
	float c = cos(a);
	float s = sin(a);
	return mat2(vec2(c, s), vec2(-s, c));
}

// Bubbles: circles in cells drifting up. Returns (dark rim, bright fleck).
vec2 bubbles(vec2 p, float scale, float speed, float seed) {
	vec2 q = p * scale + vec2(0.0, TIME * speed);
	vec2 cell = floor(q);
	vec2 f = fract(q) - 0.5;
	if (hash(cell + seed) < 0.6) {
		return vec2(0.0);
	}
	vec2 c = vec2(hash(cell + seed + 3.1) - 0.5, hash(cell + seed + 7.7) - 0.5) * 0.5;
	float r = 0.1 + 0.16 * hash(cell + seed + 1.9);
	float d = length(f - c);
	float body = smoothstep(r, r - 0.06, d);
	float rim = body * smoothstep(r * 0.45, r, d);
	float fleck = smoothstep(r * 0.35, 0.0, length(f - c - vec2(-r * 0.35, -r * 0.4)));
	return vec2(rim, fleck);
}

// Where worm `i` is at time t (glass space, -1..1), and how deep (0 = on the glass).
vec3 worm_at(int i, float t) {
	float fi = float(i);
	float sp = 0.16 + 0.05 * hash(vec2(fi, 1.0));
	vec2 c = vec2(0.55 * sin(t * sp * 1.3 + fi * 2.1) + 0.12 * sin(t * sp * 3.7 + fi),
			0.5 * sin(t * sp * 0.9 + fi * 1.3 + 1.0) + 0.1 * cos(t * sp * 2.9 + fi * 4.0));
	float depth = 0.5 + 0.5 * sin(t * (0.21 + 0.05 * fi) + fi * 1.7);
	return vec3(c, depth);
}

// A small clawed hand: palm, four fingers and a thumb (signed distance,
// in hand space, fingers up).
float hand_sdf(vec2 q) {
	float d = length(q * vec2(1.0, 1.25)) - 0.13;
	for (int f = 0; f < 4; f++) {
		float ff_x = (float(f) - 1.5) * 0.065;
		vec2 a = vec2(ff_x * 0.9, -0.08);
		vec2 b = vec2(ff_x * 1.35, -0.25 - 0.03 * (1.0 - abs(float(f) - 1.5) / 1.5));
		vec2 pa = q - a;
		vec2 ba = b - a;
		float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
		d = min(d, length(pa - ba * h) - 0.026 * (1.0 - h * 0.5));
	}
	vec2 a = vec2(0.1, 0.02);
	vec2 b = vec2(0.21, -0.07);
	vec2 pa = q - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
	return min(d, length(pa - ba * h) - 0.03);
}

void fragment() {
	vec2 uv = UV - 0.5;
	float d = length(uv);
	vec4 out_col = vec4(0.0);

	if (d < radius) {
		vec2 p = uv / radius;                       // -1..1 over the glass.
		float z = sqrt(max(1.0 - dot(p, p), 0.0));  // Sphere normal z.
		vec2 lp = rot(tilt) * p;                     // In the screen's frame (tilted vessel).
		float y = 0.5 - lp.y * 0.5;                 // 0 at the bottom, 1 at the top.

		// The surface: a tilt that springs back, a slow lazy swell (thick
		// liquid), quick ripples from hits.
		// Life is sludge: everything slower, hits make slow heavy bulges.
		float tk = mode == 0 ? 0.4 : 0.7;
		float swell = 0.012 * sin(lp.x * 3.0 + TIME * 1.1 * tk) + 0.007 * sin(lp.x * 7.0 - TIME * 1.7 * tk);
		float ripple = mode == 0
				? wave * 1.4 * sin(lp.x * 4.0 - TIME * 3.0)
				: wave * sin(lp.x * 8.0 - TIME * 7.0) * (0.6 + 0.4 * sin(TIME * 3.0));
		float level = fill + slosh * lp.x * 0.12 + swell + ripple;
		float below = level - y;                    // > 0 inside the liquid.

		vec3 col = vec3(0.025, 0.018, 0.02) * (0.6 + 0.4 * z);  // Empty glass.

		if (mode == 0) {
			// The current: the blood turns slowly round the globe (faster near
			// the middle), warped, and streams along it in long glossy streaks.
			float r = length(p);
			float speed = 1.0 + thrash * 2.5;
			vec2 q = rot(TIME * 0.035 * speed * (1.3 - r)) * p;
			vec2 warp = vec2(fbm(q * 1.6 + TIME * 0.02), fbm(q * 1.6 - TIME * 0.016 + 7.0)) - 0.5;
			q += warp * 0.55;
			float ang = atan(q.y, q.x);
			float streak = fbm(vec2(ang * 2.2 - TIME * 0.045 * speed, length(q) * 7.0));
			float body = fbm(q * 2.0 + vec2(0.0, TIME * 0.012));
			float clot = smoothstep(0.58, 0.82, fbm(q * 3.2 + 9.0));
			vec3 deep = vec3(0.04, 0.0, 0.004);
			vec3 wet = vec3(0.34, 0.008, 0.02);
			vec3 blood = mix(deep, wet, pow(z, 1.4) * (0.35 + 0.55 * body + 0.35 * streak));
			blood = mix(blood, vec3(0.03, 0.0, 0.002), clot * 0.8);
			// A dull skin on the clots (congealed, not wet).
			float crust = smoothstep(0.62, 0.7, fbm(q * 3.2 + 9.0)) * (1.0 - smoothstep(0.7, 0.8, fbm(q * 3.2 + 9.0)));
			blood += vec3(0.12, 0.03, 0.02) * crust * z;
			// Glossy relief along the streaks (the skin of thick blood).
			float e = 0.035;
			float h0 = fbm(vec2(ang * 2.2 - TIME * 0.045 * speed, length(q) * 7.0) * 0.6 + q);
			float hx = fbm(vec2(ang * 2.2 - TIME * 0.045 * speed, length(q) * 7.0) * 0.6 + q + vec2(e, 0.0));
			float hy = fbm(vec2(ang * 2.2 - TIME * 0.045 * speed, length(q) * 7.0) * 0.6 + q + vec2(0.0, e));
			vec3 rn = normalize(vec3(-(hx - h0) / e * 0.5, -(hy - h0) / e * 0.5, 1.0) + vec3(p * 0.6, 0.0));
			float gloss = pow(max(dot(rn, normalize(vec3(-0.5, -0.65, 0.6))), 0.0), 14.0);
			blood += vec3(0.9, 0.35, 0.32) * gloss * 0.45 * z * (1.0 - clot);
			blood *= 1.0 + 0.3 * beat * (0.4 + low);
			blood += vec3(0.3, 0.0, 0.0) * low * beat * 0.4;

			// The things living in it. Deep ones are dark shapes the blood
			// half hides; near the glass they turn sharp and pale.
			float near_glass = 0.0;   // Strongest press here (for a glass smear).
			vec3 things = vec3(0.0);
			float things_a = 0.0;
			float t = TIME * speed * 0.6;
			for (int i = 0; i < WORMS; i++) {
				vec3 head = worm_at(i, t);
				float depth = clamp(head.z - low * 0.45 - thrash * 0.2, 0.0, 1.0);
				float dmin = 1e5;
				float seg_t = 0.0;
				for (int j = 0; j < SEGMENTS; j++) {
					float fj = float(j);
					vec3 w = worm_at(i, t - fj * 0.3);
					vec2 side = vec2(-(head.y - w.y), head.x - w.x);
					vec2 pos = w.xy + side * 0.25 * sin(t * (3.0 + thrash * 6.0) - fj * 1.3);
					float rad = 0.095 * (1.0 - fj / float(SEGMENTS) * 0.6) * (0.85 + 0.15 * sin(fj * 2.0 + t * 4.0));
					float dd = length(p - pos) - rad;
					float hk = clamp(0.5 + 0.5 * (dmin - dd) / 0.04, 0.0, 1.0);  // Smooth union: one body.
					float merged = mix(dmin, dd, hk) - 0.04 * hk * (1.0 - hk);
					if (dd < dmin) {
						seg_t = fj;
					}
					dmin = merged;
				}
				float soft = 0.01 + depth * 0.09;
				float a = smoothstep(soft, -soft, dmin) * (1.0 - depth * 0.5);
				// Pale wet flesh on the glass, dark below; rings between segments.
				vec3 flesh = mix(vec3(0.5, 0.3, 0.27), vec3(0.025, 0.0, 0.0), smoothstep(0.05, 0.75, depth));
				// Backlit by the blood: a red rim round the dark ones.
				flesh += vec3(0.55, 0.05, 0.04) * smoothstep(-0.025, 0.0, dmin) * smoothstep(0.0, 0.03, -dmin + 0.03) * depth;
				flesh *= 0.75 + 0.25 * sin(seg_t * 3.14);
				float rim = smoothstep(-0.03, 0.0, dmin);
				flesh *= 1.0 - rim * 0.5;
				flesh += vec3(1.0, 0.8, 0.75) * smoothstep(0.02, 0.0, abs(dmin + 0.03)) * (1.0 - smoothstep(0.0, 0.2, depth)) * 0.35;
				// The mouth: a dark ring of teeth at the head, working when on the glass.
				float md = length(p - head.xy);
				float open = 0.025 + 0.015 * sin(t * 8.0 + float(i));
				float mouth = smoothstep(open + 0.006, open, md) * (1.0 - smoothstep(0.0, 0.25, depth));
				float teeth = step(0.5, fract(atan(p.y - head.y, p.x - head.x) / 6.2831 * 10.0)) * smoothstep(open + 0.02, open + 0.005, md) * smoothstep(open - 0.005, open + 0.005, md);
				flesh = mix(flesh, vec3(0.02, 0.0, 0.0), mouth);
				flesh += vec3(0.8, 0.75, 0.65) * teeth * (1.0 - smoothstep(0.0, 0.25, depth)) * 0.6;
				things = mix(things, flesh, a * (1.0 - things_a * 0.5));
				things_a = max(things_a, a);
				near_glass = max(near_glass, a * (1.0 - smoothstep(0.0, 0.2, depth)));
			}
			// The hand: every ~9 s one presses on the glass and slides down.
			float cycle = 9.0;
			float n = floor(TIME / cycle);
			float ph = fract(TIME / cycle);
			float hx_ = (hash(vec2(n, 3.0)) - 0.5) * 1.0;
			float level_p = 1.0 - 2.0 * fill;              // The level in glass space (y down).
			float hy_ = mix(level_p + 0.4, 0.6, hash(vec2(n, 5.0)));
			float press = smoothstep(0.1, 0.25, ph) * (1.0 - smoothstep(0.55, 0.8, ph));
			vec2 hp = vec2(hx_, hy_ + smoothstep(0.3, 0.8, ph) * 0.25);
			vec2 hq = rot((hash(vec2(n, 9.0)) - 0.5) * 0.8) * (p - hp) / 1.0;
			float hd = hand_sdf(hq);
			float hand_depth = 1.0 - press;
			float hsoft = 0.006 + hand_depth * 0.06;
			float ha = smoothstep(hsoft, -hsoft, hd) * press * step(0.3, fill) * 0.85;
			vec3 palm = mix(vec3(0.42, 0.22, 0.19), vec3(0.03, 0.0, 0.0), hand_depth);
			palm *= 0.55 + 0.45 * smoothstep(0.0, -0.05, hd);                     // Darker toward the edges (rounded).
			palm = mix(palm, blood * 0.8, smoothstep(0.45, 0.75, fbm(hq * 9.0 + 3.0)) * 0.8);  // Blood clinging to it.
			float claw = smoothstep(-0.2, -0.27, hq.y) * step(abs(hq.x), 0.2);
			palm = mix(palm, vec3(0.05, 0.03, 0.03), claw * 0.8);                // Dark claw tips.
			palm *= 1.0 - smoothstep(-0.02, 0.0, hd) * 0.5;
			palm += vec3(1.0, 0.85, 0.8) * smoothstep(0.012, 0.0, abs(hd + 0.012)) * press * 0.3;
			things = mix(things, palm, ha);
			things_a = max(things_a, ha);
			near_glass = max(near_glass, ha);

			blood = mix(blood, things, things_a * 0.92);
			// A few big slow bubbles, stretched tall (dragged up through sludge).
			vec2 b1 = bubbles(q * vec2(1.0, 0.6), 3.0, 0.04, 1.0);
			blood = mix(blood, blood * 0.5, b1.x * 0.8);
			blood += vec3(0.8, 0.35, 0.3) * b1.y * 0.35 * z;
			// The meniscus: a dim wet lip, darker just under it.
			float lip = smoothstep(0.03, 0.0, below) * step(0.0, below);
			float under_lip = smoothstep(0.09, 0.03, below) * step(0.03, below);
			blood *= 1.0 - 0.35 * under_lip;
			blood += vec3(0.3, 0.04, 0.04) * lip * (0.3 + 0.7 * z) * (0.5 + 0.5 * noise(vec2(p.x * 8.0, TIME)));

			// The sticky film above the level (rounded tongues with beads).
			float cols = 9.0;
			float cx = p.x * cols * 0.5 + 0.5 * cols;
			float cell = floor(cx);
			float fx = fract(cx) - 0.5;
			float tongue = hash(vec2(cell, 5.0)) * step(0.3, hash(vec2(cell, 2.0)));
			float width = 0.22 + 0.2 * hash(vec2(cell, 9.0));
			float shape = pow(max(1.0 - pow(fx / width, 2.0), 0.0), 0.35);
			float span = max(stain - fill, 0.0);
			float top_edge = stain - 0.03 * fbm(vec2(p.x * 7.0, 1.0));
			float tongue_end = top_edge - span * (0.25 + 0.75 * tongue) * shape - 0.035;
			float sheet = smoothstep(top_edge + 0.012, top_edge - 0.012, y) * smoothstep(tongue_end - 0.015, tongue_end + 0.015, y);
			float bead = smoothstep(width * 0.9, width * 0.5, length(vec2(fx, (y - tongue_end) * cols * 0.6)));
			float smear = smoothstep(0.42, 0.7, fbm(vec2(p.x * 6.0, y * 3.0 + TIME * 0.02)));
			float film = (below < 0.0) ? clamp(max(sheet * (0.35 + 0.45 * smear), bead * 0.95 * shape) * step(fill + 0.004, stain), 0.0, 1.0) : 0.0;
			float cling = smoothstep(0.09, 0.0, -below) * smoothstep(0.35, 0.75, fbm(vec2(p.x * 12.0, y * 6.0)));
			film = max(film, cling * 0.85 * step(below, 0.0));
			vec3 film_col = mix(vec3(0.12, 0.0, 0.006), vec3(0.32, 0.01, 0.02), z) * (0.6 + 0.5 * smear);
			if (below > 0.0) {
				col = blood;
			} else {
				col = mix(col, film_col, film * 0.92);
				col += vec3(1.0, 0.5, 0.45) * gloss * film * 0.35;
			}
		} else {
			// Mana (Jacob: darker blue and oily, not water): dark navy oil, slowly
			// marbling (faster when spent), a thin-film rainbow sheen where the
			// layers fold, broad soft gloss, no bubbles.
			float r = length(p);
			float flow = TIME * (0.05 + stir * 0.35);
			vec2 q = rot(flow * 0.6 * (1.2 - r)) * p;
			vec2 warp = vec2(fbm(q * 1.4 + flow), fbm(q * 1.4 - flow + 5.0)) - 0.5;
			q += warp * 0.8;
			float marble = fbm(q * 2.2 + vec2(flow * 0.5, 0.0));
			float folds = 0.5 + 0.5 * sin(marble * 14.0 + flow * 2.0);
			vec3 deep = vec3(0.008, 0.012, 0.05);
			vec3 mid = vec3(0.03, 0.06, 0.22);
			vec3 mana = mix(deep, mid, smoothstep(0.3, 0.75, marble) * (0.4 + 0.6 * z));
			// The oil sheen: a faint rainbow along the folds.
			vec3 film_c = 0.5 + 0.5 * cos(6.2831 * (marble * 2.4 + flow * 0.3 + vec3(0.0, 0.33, 0.67)));
			float sheen = smoothstep(0.75, 1.0, folds) * smoothstep(0.2, 0.9, z);
			mana += film_c * sheen * 0.16;
			// Soft broad bands along the marbling (oil folding over itself, not smoke).
			float band = pow(1.0 - abs(sin(marble * 9.0 + flow * 1.5)), 3.0) * smoothstep(0.1, 0.8, z);
			mana += (vec3(0.02, 0.035, 0.11) + film_c * 0.05) * band;
			// Broad soft gloss on the oil (relief from the marbling).
			float e = 0.04;
			float m0 = fbm(q * 2.2);
			float mx = fbm(q * 2.2 + vec2(e, 0.0));
			float my = fbm(q * 2.2 + vec2(0.0, e));
			vec3 mn = normalize(vec3(-(mx - m0) / e * 0.6, -(my - m0) / e * 0.6, 1.0) + vec3(p * 0.6, 0.0));
			float mgloss = pow(max(dot(mn, normalize(vec3(-0.5, -0.65, 0.6))), 0.0), 6.0);
			mana += vec3(0.4, 0.5, 0.85) * mgloss * 0.45 * z;
			mana *= 1.0 + stir * 0.35;
			float lip = smoothstep(0.025, 0.0, below) * step(0.0, below);
			mana += vec3(0.25, 0.35, 0.7) * lip * 0.4;
			if (below > 0.0) {
				col = mana;
			} else {
				col += vec3(0.05, 0.05, 0.2) * smoothstep(0.08, 0.0, -below);
			}
		}

		col = mix(col, vec3(1.0, 0.75, 0.7), flash * 0.5);

		// Glass: dark round the edge, a fresnel rim, a big soft window
		// highlight top left and a sharp fleck, a coloured bounce bottom right,
		// a thin inner shadow under the bezel's lip.
		col *= 0.45 + 0.55 * smoothstep(0.0, 0.55, z);
		float fres = pow(1.0 - z, 3.0);
		col += vec3(0.5, 0.42, 0.4) * fres * 0.3;
		vec2 hl = p - vec2(-0.36, -0.42);
		float soft = smoothstep(0.42, 0.0, length(hl * vec2(1.0, 1.4)));
		col += vec3(1.0, 0.95, 0.9) * soft * soft * 0.26;
		float sharp = smoothstep(0.1, 0.02, length((p - vec2(-0.42, -0.5)) * vec2(1.0, 1.6)));
		col += vec3(1.0) * sharp * 0.85;
		float arc_hl = smoothstep(0.05, 0.0, abs(length(p - vec2(0.05, 0.05)) - 0.86)) * smoothstep(0.2, 0.8, -p.x - p.y);
		col += vec3(1.0, 0.95, 0.9) * arc_hl * 0.12;
		float bounce = smoothstep(0.3, 0.0, abs(length(p - vec2(0.1, 0.05)) - 0.82)) * smoothstep(-0.2, 0.6, p.x + p.y);
		col += (mode == 0 ? vec3(0.5, 0.08, 0.06) : vec3(0.2, 0.25, 0.8)) * bounce * 0.22;
		col *= 1.0 - 0.6 * smoothstep(0.9, 1.0, length(p));
		float edge = smoothstep(radius, radius - 0.004, d);
		out_col = vec4(col, edge);
	}

	// The force field bar round the edge of the glass: it overlaps the glass
	// by a hair and lies over the bezel; fills clockwise from the top.
	if (mode == 0) {
		float inner = radius - 0.006;
		float outer = radius + 0.02;
		float mid_r = (inner + outer) * 0.5;
		float half_w = (outer - inner) * 0.5;
		float g = abs(d - mid_r) / half_w;          // 0 in the middle of the bar, 1 at its edges.
		if (g < 1.6) {
			float a = fract(atan(uv.x, -uv.y) / 6.2831853 + 1.0);  // 0 at the top, clockwise.
			float on = smoothstep(ff + 0.004, ff - 0.004, a) * step(0.001, ff);
			float body = smoothstep(1.0, 0.75, g);
			float core = smoothstep(0.45, 0.0, g);
			float glow = smoothstep(1.6, 0.6, g);
			float flow = 0.7 + 0.3 * sin(a * 90.0 - TIME * 10.0) * sin(a * 23.0 + TIME * 3.0);
			vec3 blue = vec3(0.08, 0.28, 1.0);
			vec3 cyan = vec3(0.55, 0.95, 1.0);
			vec3 c = blue * body * (0.7 + 0.3 * flow) + cyan * core * flow * (0.8 + ff_flash * 1.5);
			// The bright leading tip.
			float tip = smoothstep(0.03, 0.0, abs(a - ff)) * step(0.001, ff);
			c += cyan * tip * body * 1.2;
			float alpha = body * 0.95 * on + glow * 0.35 * on + tip * glow * 0.6;
			// The empty track: a faint dark-blue line.
			alpha = max(alpha, body * 0.25 * (1.0 - on));
			c = mix(vec3(0.02, 0.05, 0.15), c, on + tip);
			// Breaking: the bar crackles in bits.
			float crack = ff_break * body * step(hash(vec2(floor(a * 48.0), floor(TIME * 24.0))), 0.55);
			c += cyan * crack * 1.5;
			alpha = max(alpha, crack);
			out_col = vec4(mix(out_col.rgb, c, clamp(alpha, 0.0, 1.0)), max(out_col.a, clamp(alpha, 0.0, 1.0)));
		}
	}
	COLOR = out_col;
}
