shader_type canvas_item;
// Inventory item icons (flat white game-icons.net shapes, tinted by the
// item's colour) given depth: a bevel from the shape's own edge, lit from the
// top left like the painted UI. `mode` 0: metal (brushed grain, worn bright
// edges, rust spots, a hard highlight); 1: wet flesh (mottled, veins, dark
// creases at the edges, a sharp wet shine).

uniform int mode = 0;
uniform float bevel = 2.2; // Texels.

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
		p *= 2.07;
		a *= 0.5;
	}
	return v;
}

void fragment() {
	vec4 base = COLOR;
	if (base.a > 0.004) {
		vec2 px = TEXTURE_PIXEL_SIZE * bevel;
		float l = texture(TEXTURE, UV - vec2(px.x, 0.0)).a;
		float r = texture(TEXTURE, UV + vec2(px.x, 0.0)).a;
		float u = texture(TEXTURE, UV - vec2(0.0, px.y)).a;
		float d = texture(TEXTURE, UV + vec2(0.0, px.y)).a;
		vec2 px2 = px * 2.6;
		float l2 = texture(TEXTURE, UV - vec2(px2.x, 0.0)).a;
		float r2 = texture(TEXTURE, UV + vec2(px2.x, 0.0)).a;
		float u2 = texture(TEXTURE, UV - vec2(0.0, px2.y)).a;
		float d2 = texture(TEXTURE, UV + vec2(0.0, px2.y)).a;
		vec2 grad = vec2(r - l + 0.6 * (r2 - l2), d - u + 0.6 * (d2 - u2));
		vec3 n = normalize(vec3(-grad.x, -grad.y, 0.85));
		vec3 L = normalize(vec3(-0.42, -0.62, 0.66));
		vec3 H = normalize(L + vec3(0.0, 0.0, 1.0));
		float edge = 1.0 - min(min(l, r), min(u, d));
		float lit = 0.42 + 0.8 * max(dot(n, L), 0.0);
		vec2 sp = UV / TEXTURE_PIXEL_SIZE;
		vec3 col;
		if (mode == 0) {
			float grain = noise(sp * vec2(0.08, 0.9));
			float rust = smoothstep(0.6, 0.74, fbm(sp * 0.035 + 3.0));
			vec3 c = base.rgb * (0.82 + 0.32 * grain);
			c = mix(c, vec3(0.36, 0.17, 0.08), rust * 0.65);
			float spec = pow(max(dot(n, H), 0.0), 16.0) * 0.75 * (1.0 - rust);
			col = c * lit + vec3(spec);
			col = mix(col, col * 1.3 + 0.07, edge * 0.55 * (1.0 - rust)); // Worn bright edges.
		} else {
			float mott = fbm(sp * 0.045);
			vec3 c = base.rgb * (0.7 + 0.55 * mott);
			float vein = smoothstep(0.045, 0.0, abs(fbm(sp * 0.03 + 7.0) - 0.5));
			c = mix(c, c * vec3(0.5, 0.18, 0.24), vein * 0.7);
			float spec = pow(max(dot(n, H), 0.0), 38.0) * 1.2 * (0.5 + mott);
			col = c * lit + vec3(1.0, 0.88, 0.84) * spec;
			col = mix(col, col * vec3(0.4, 0.18, 0.18), edge * 0.6); // Dark, bloody creases.
		}
		COLOR = vec4(col, base.a);
	}
}
