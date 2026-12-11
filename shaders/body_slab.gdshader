shader_type canvas_item;
// The Body screen's backdrop, under the passive tree (Jacob: the tree and the
// body outline are good, the rest was flat stone with no life or light): an
// old stone slab of big worn flagstones, cracked, with wet patches and old
// stains, lit by a lamp hanging over it that swings slowly and flickers
// (relief from the stone's surface: the light rakes across it, wet parts
// shine). It moves slower than the tree when you pan (`offset`), so it reads
// as a layer underneath. A flash lights it where a node is taken.
// All in this rect's pixels.

uniform vec2 rect_size = vec2(696.0, 900.0);
uniform vec2 offset = vec2(0.0);      // Parallax (px).
uniform vec3 lamp = vec3(348.0, 120.0, 260.0);  // x, y, height (px).
uniform float lamp_energy = 1.0;
uniform vec4 flash = vec4(0.0);       // x, y, -, strength.
uniform vec3 flash_color = vec3(1.0, 0.3, 0.2);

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
		p = p * 2.03 + 1.7;
		a *= 0.5;
	}
	return v;
}

// The stone's surface height at p (px): flagstones with sunken seams, worn
// hollows, cracks.
float surface(vec2 p) {
	vec2 bsize = vec2(260.0, 190.0);
	float row = floor(p.y / bsize.y);
	vec2 q = vec2(p.x / bsize.x + 0.37 * row, p.y / bsize.y);
	vec2 f = fract(q);
	float seam = min(min(f.x, 1.0 - f.x) * bsize.x, min(f.y, 1.0 - f.y) * bsize.y);
	float h = 0.55 * fbm(p * 0.008 + floor(q) * 3.7) + 0.18 * fbm(p * 0.05);
	h -= 0.5 * (1.0 - smoothstep(0.0, 7.0, seam));
	float crack = abs(fbm(p * 0.006 + 5.0) - 0.5);
	h -= 0.25 * smoothstep(0.012, 0.0, crack);
	return h;
}

void fragment() {
	vec2 screen = UV * rect_size;
	vec2 p = screen + offset;
	float e = 1.5;
	float h = surface(p);
	float hx = surface(p + vec2(e, 0.0));
	float hy = surface(p + vec2(0.0, e));
	vec3 n = normalize(vec3(-(hx - h) / e * 14.0, -(hy - h) / e * 14.0, 1.0));
	// Colour: cold dark stone, darker in the seams, old dark stains.
	float g = fbm(p * 0.011 + 3.0);
	vec3 col = vec3(0.085, 0.08, 0.078) * (0.7 + 0.6 * g);
	col *= 0.55 + 0.45 * smoothstep(-0.35, 0.3, h);
	float stain = smoothstep(0.58, 0.72, fbm(p * 0.004 + 21.0));
	col = mix(col, vec3(0.09, 0.02, 0.02), stain * 0.6);
	// Wet patches (shine) where the stone dips.
	float wet = smoothstep(0.5, 0.62, fbm(p * 0.006 + 9.0)) * smoothstep(0.35, 0.15, h);
	col *= 1.0 - 0.3 * wet;
	// The lamp: raking light, falling off with distance; wet parts shine.
	vec3 to = vec3(lamp.xy - screen, lamp.z);
	float dist = length(to.xy);
	vec3 l = normalize(to);
	float fall = lamp_energy / (1.0 + pow(dist / 330.0, 2.0));
	float diff = max(dot(n, l), 0.0);
	float spec = pow(max(dot(n, normalize(l + vec3(0.0, 0.0, 1.0))), 0.0), 40.0) * (0.15 + 0.85 * wet);
	vec3 warm = vec3(1.0, 0.72, 0.45);
	vec3 lit = col * (0.35 + 1.5 * warm * diff * fall) + warm * spec * fall * 0.6;
	// A flash where a node is taken.
	float fd = length(screen - flash.xy) / 220.0;
	lit += flash_color * flash.w * 0.25 * (1.0 - smoothstep(0.0, 1.0, fd)) * (0.4 + diff);
	// Darker toward the edges.
	vec2 v = abs(UV - 0.5) * 2.0;
	lit *= 1.0 - 0.45 * pow(max(v.x, v.y), 3.0);
	COLOR = vec4(lit, 1.0);
}
