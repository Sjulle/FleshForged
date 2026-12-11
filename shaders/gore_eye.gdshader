shader_type canvas_item;
// A gory eye (GoreEye; Jacob: an eye in the panel's top corners that follows
// the mouse and bleeds a bit). A wet eyeball, yellowed and veined, with a dark
// red-brown iris and pupil that turn toward `look`, lit from the top left
// like the UI, between lids of raw flesh that close on `blink`. The rect is
// the eye's square; outside the lids' oval it is transparent (the flesh lump
// under it shows).

uniform vec2 look = vec2(0.0); // -1..1: where the eye looks (x right, y down).
uniform float blink = 0.0; // 0 open .. 1 shut.
uniform float pupil = 1.0; // Pupil size (beats with the heart).
uniform float wild = 0.0; // 0..1: bloodshot.

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0; // -1..1
	float aa = fwidth(p.x) * 1.5;
	float r = length(p);
	// The whole eye area: an oval; nothing outside it.
	float oval = length(p * vec2(1.0, 1.25));
	float area = 1.0 - smoothstep(1.0 - aa, 1.0, oval);
	if (area <= 0.0) {
		discard;
	}
	vec3 light = normalize(vec3(-0.42, -0.62, 0.66));

	// --- The eyeball (a sphere of radius 0.95).
	float rb = r / 0.95;
	vec3 n = vec3(p / 0.95, sqrt(max(1.0 - rb * rb, 0.0)));
	vec3 sclera = vec3(0.78, 0.68, 0.54);
	// Veins: thin red branches creeping in from the edge.
	float a = atan(p.y, p.x);
	float vein = abs(sin(a * 9.0 + vnoise(p * 5.0) * 4.0 + rb * 3.0));
	vein = 1.0 - smoothstep(0.0, 0.2 + 0.12 * wild, vein);
	vein *= smoothstep(0.2, 0.85, rb) * (0.5 + 0.5 * vnoise(p * 7.0 + 3.0));
	sclera = mix(sclera, vec3(0.62, 0.08, 0.06), clamp(vein * (0.8 + 0.4 * wild), 0.0, 1.0));
	sclera = mix(sclera, vec3(0.7, 0.42, 0.3), smoothstep(0.4, 1.0, rb) * 0.7); // Yellowed, raw toward the rim.
	// Iris: where the eye looks, squashed as it turns away from us.
	vec2 c = look * 0.42;
	vec2 d = p - c;
	float lc = length(c);
	if (lc > 0.001) {
		vec2 dir = c / lc;
		float along = dot(d, dir);
		d += dir * along * (1.0 / max(sqrt(1.0 - lc * lc), 0.3) - 1.0);
	}
	float ri = length(d) / 0.4;
	vec3 col = sclera;
	if (ri < 1.0 + aa * 3.0) {
		float streak = vnoise(vec2(atan(d.y, d.x) * 6.0, ri * 3.0));
		vec3 iris = mix(vec3(0.32, 0.07, 0.04), vec3(0.62, 0.26, 0.08), streak * smoothstep(0.2, 0.8, ri));
		iris = mix(iris, vec3(0.08, 0.02, 0.02), smoothstep(0.75, 1.0, ri)); // Dark limbal ring.
		float pr = 0.4 * pupil;
		iris = mix(vec3(0.01, 0.0, 0.0), iris, smoothstep(pr - 0.04, pr + 0.04, ri));
		col = mix(iris, sclera, smoothstep(1.0 - aa * 3.0, 1.0 + aa * 3.0, ri));
	}
	// Lit: from the top left, darker toward the rim (the socket's shadow).
	float diff = 0.45 + 0.75 * max(dot(n, light), 0.0);
	col *= diff * mix(1.0, 0.35, smoothstep(0.6, 1.0, rb));
	// Wet highlights.
	float spec = pow(max(dot(n, normalize(light + vec3(0.0, 0.0, 1.0))), 0.0), 60.0);
	col += vec3(1.0, 0.95, 0.9) * spec * 1.2;
	col += vec3(1.0) * (1.0 - smoothstep(0.03, 0.07, length(p - vec2(-0.28, -0.34)))) * 0.9;

	// --- The lids: raw flesh closing over it from above and below.
	float open_h = 0.52 * (1.0 - blink);
	float edge = open_h * pow(max(1.0 - p.x * p.x, 0.0), 0.65);
	float upper = edge - 0.1 * (1.0 - blink) - (-p.y); // A heavy, hooded upper lid. // > 0 inside the opening (top).
	float lower = edge + 0.08 * (1.0 - blink) - p.y; // > 0 inside the opening (bottom).
	float inside = smoothstep(-aa, aa, min(upper, lower));
	// The lid's shadow on the eyeball, under the upper lid.
	col *= mix(0.45, 1.0, smoothstep(0.0, 0.18, upper));
	// Lid flesh: raw red, wet, folded, darker at its rim.
	float lid_d = -min(upper, lower); // Distance into the lid.
	float fold = 0.5 + 0.5 * sin(lid_d * 40.0 + vnoise(p * 6.0) * 3.0);
	vec3 lid = mix(vec3(0.5, 0.1, 0.08), vec3(0.68, 0.22, 0.17), fold * 0.6 + vnoise(p * 9.0) * 0.3);
	lid = mix(vec3(0.22, 0.02, 0.02), lid, smoothstep(0.0, 0.08, lid_d)); // Dark wet rim.
	float lid_lit = 0.6 + 0.5 * clamp(-p.y * 0.5 + 0.5 - p.x * 0.3, 0.0, 1.0);
	lid *= lid_lit * mix(1.0, 0.45, smoothstep(0.7, 1.0, oval));
	lid += vec3(1.0, 0.8, 0.75) * pow(fold, 12.0) * 0.25; // Wet glints on the folds.
	COLOR = vec4(mix(lid, col, inside), area);
}
