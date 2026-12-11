shader_type canvas_item;
// The inventory's backdrop, behind the slots and the backpack (InventoryCanvas
// sets the uniforms in pixels). `mode` 0, Gear: a classic ARPG inventory, dark
// worn leather with creases and pores, a stitched border, a rune circle cut
// behind the paper doll. `mode` 1, Body: an operation on a temple altar,
// stone blocks with cracks, a carved slab under the body, blood soaked in
// and pooled, drips running down from the top, warm flickering candle light.

uniform int mode = 0;
uniform vec2 size = vec2(670.0, 880.0);
uniform vec4 doll_rect = vec4(0.0, 0.0, 670.0, 600.0); // x, y, w, h
uniform vec4 grid_rect = vec4(0.0, 620.0, 670.0, 260.0);
uniform vec2 candle_a = vec2(-9999.0);
uniform vec2 candle_b = vec2(-9999.0);
uniform float unit = 1.0; // Pixels per layout unit.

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
	for (int k = 0; k < 5; k++) {
		v += a * noise(p);
		p *= 2.03;
		a *= 0.5;
	}
	return v;
}

// Signed distance to a rounded box (x, y, w, h), negative inside.
float box(vec2 p, vec4 r, float rad) {
	vec2 c = r.xy + r.zw * 0.5;
	vec2 q = abs(p - c) - (r.zw * 0.5 - rad);
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - rad;
}

vec3 leather(vec2 p) {
	float s = 1.0 / unit;
	float g = fbm(p * 0.018 * s);
	float fine = noise(p * 0.55 * s);
	float crease = smoothstep(0.035, 0.0, abs(fbm(p * 0.011 * s + 3.1) - 0.5));
	vec3 col = vec3(0.085, 0.064, 0.05) * (0.68 + 0.64 * g) * (0.9 + 0.2 * fine);
	col *= 1.0 - 0.4 * crease;
	col *= 1.0 - 0.3 * step(0.84, noise(p * 0.32 * s + 7.0)); // Pores.
	// Stitches round the border.
	float inside = -box(p, vec4(0.0, 0.0, size), 8.0 * unit);
	float seam = smoothstep(1.4, 0.0, abs(inside - 11.0 * unit));
	float along = (abs(p.x - size.x * 0.5) / size.x > abs(p.y - size.y * 0.5) / size.y) ? p.y : p.x;
	float dash = step(0.45, fract(along / (9.0 * unit)));
	col = mix(col, vec3(0.46, 0.38, 0.27), seam * dash * 0.7);
	col *= 1.0 - 0.35 * smoothstep(1.5, 0.0, abs(inside - 11.0 * unit)) * (1.0 - dash);
	// A rune circle cut into the leather behind the doll, faintly warm in the middle.
	vec2 c = doll_rect.xy + doll_rect.zw * 0.5;
	float rr = length(p - c);
	float R = min(doll_rect.z, doll_rect.w) * 0.48;
	float ring = smoothstep(1.6, 0.0, abs(rr - R)) + smoothstep(1.2, 0.0, abs(rr - R * 0.9));
	float ang = atan(p.y - c.y, p.x - c.x) / 6.28318 + 0.5;
	float slot = fract(ang * 24.0);
	float tick = step(0.35, slot) * step(slot, 0.55) * step(R * 0.91, rr) * step(rr, R * 0.99);
	tick *= step(0.4, hash(vec2(floor(ang * 24.0), 2.0)));
	col = mix(col, col * 0.45, clamp(ring + tick, 0.0, 1.0) * 0.85);
	col += vec3(0.3, 0.18, 0.08) * 0.11 * smoothstep(R * 1.05, 0.0, rr);
	// The backpack sunk a little into the leather.
	float gd = box(p, grid_rect, 6.0 * unit);
	col *= 1.0 - 0.45 * smoothstep(14.0 * unit, 0.0, gd) * step(0.0, gd);
	return col;
}

vec3 altar(vec2 p) {
	float s = 1.0 / unit;
	vec2 bsize = vec2(150.0, 92.0) * unit;
	float row = floor(p.y / bsize.y);
	vec2 q = vec2(p.x / bsize.x + 0.5 * mod(row, 2.0), p.y / bsize.y);
	vec2 f = fract(q);
	float seam = min(min(f.x, 1.0 - f.x) * bsize.x, min(f.y, 1.0 - f.y) * bsize.y);
	float g = fbm(p * 0.016 * s + floor(q) * 7.0);
	vec3 col = vec3(0.125, 0.125, 0.12) * (0.6 + 0.75 * g);
	col *= mix(0.35, 1.0, smoothstep(0.0, 3.5 * unit, seam));
	float crack = abs(fbm(p * 0.009 * s + 5.0) - 0.5);
	col *= 1.0 - 0.6 * smoothstep(0.012, 0.0, crack);
	// The slab under the body: smoother, colder, a carved groove round it,
	// its edge catching the light at the top left.
	vec4 slab = doll_rect + vec4(10.0, 0.0, -20.0, 0.0) * unit;
	float sd = box(p, slab, 16.0 * unit);
	if (sd < 0.0) {
		col = vec3(0.19, 0.195, 0.19) * (0.75 + 0.45 * fbm(p * 0.028 * s + 2.0));
		float rim = smoothstep(-9.0 * unit, 0.0, sd);
		vec2 toward = normalize(p - (slab.xy + slab.zw * 0.5));
		col *= 1.0 + rim * 0.5 * dot(toward, normalize(vec2(-0.55, -0.83)));
		col *= 1.0 - 0.55 * smoothstep(2.2 * unit, 0.0, abs(sd + 18.0 * unit));
	} else {
		col *= 1.0 - 0.55 * smoothstep(22.0 * unit, 0.0, sd);
	}
	// Blood soaked into the stone, more on the slab; wet where it's thick.
	float b = fbm(p * 0.0075 * s + 11.0);
	float cut = sd < 0.0 ? 0.56 : 0.62;
	float stain = smoothstep(cut, cut + 0.08, b);
	float thick = smoothstep(cut + 0.08, cut + 0.18, b);
	vec3 blood = mix(vec3(0.2, 0.02, 0.02), vec3(0.36, 0.03, 0.035), thick);
	blood += vec3(0.5, 0.2, 0.18) * thick * step(0.86, noise(p * 0.08 * s + 3.0)) * 0.5;
	col = mix(col, blood, stain * 0.92);
	// A wet sheen on the thick blood near the candles, shifting with their flicker.
	float near = exp(-length(p - candle_a) / (220.0 * unit)) + exp(-length(p - candle_b) / (220.0 * unit));
	float glint = smoothstep(0.6, 0.95, noise(p * 0.05 * s + vec2(TIME * 0.12, 0.0)));
	col += vec3(0.65, 0.16, 0.1) * thick * glint * near * (0.6 + 0.4 * noise(vec2(TIME * 6.0, 4.0))) * 0.45;
	// Drips running down from the top edge.
	float w = 10.0 * unit;
	float cx = floor(p.x / w);
	float hsh = hash(vec2(cx, 3.0));
	float len = hsh > 0.7 ? (hsh - 0.7) / 0.3 * 240.0 * unit : 0.0;
	float fx = (fract(p.x / w) - 0.5) * w;
	float width = (1.2 + 2.2 * hash(vec2(cx, 9.0))) * unit * (1.0 - 0.4 * p.y / max(len, 1.0));
	float drip = step(abs(fx), width) * step(p.y, len);
	drip = max(drip, step(length(vec2(fx, p.y - len)), width * 1.6) * step(1.0, len));
	col = mix(col, vec3(0.3, 0.015, 0.02) + vec3(0.25, 0.08, 0.06) * step(abs(fx + width * 0.4), width * 0.25), drip * 0.95);
	// The limb tray sunk into the stone.
	float gd = box(p, grid_rect, 6.0 * unit);
	col *= 1.0 - 0.5 * smoothstep(16.0 * unit, 0.0, gd) * step(0.0, gd);
	// Candle light, flickering.
	float fl = 0.82 + 0.18 * noise(vec2(TIME * 7.0, 1.0));
	float fl2 = 0.82 + 0.18 * noise(vec2(TIME * 6.3, 9.0));
	col += vec3(1.0, 0.55, 0.2) * 0.2 * fl * exp(-length(p - candle_a) / (120.0 * unit));
	col += vec3(1.0, 0.55, 0.2) * 0.2 * fl2 * exp(-length(p - candle_b) / (120.0 * unit));
	return col;
}

void fragment() {
	vec2 p = UV * size;
	vec3 col = mode == 0 ? leather(p) : altar(p);
	float v = 1.0 - 0.6 * pow(clamp(length((UV - 0.5) * vec2(1.0, 0.85)) * 1.4, 0.0, 1.0), 2.4);
	COLOR = vec4(col * v, 1.0);
}
