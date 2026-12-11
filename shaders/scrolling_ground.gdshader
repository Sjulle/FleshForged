shader_type spatial;
render_mode unshaded;

// The ground pattern is fixed in world space; the plane itself follows the
// camera (World) and the character walks over it. `offset`/`path_offset` are
// left at 0 (from the old scrolling camera). `road_z` = the character's z.
//
// Look (The Rootway): an old concrete road (bone-dust and ochre slabs, seams,
// cracks, faded lane paint) being taken over by living flesh from the sides:
// a ribbed rim, then lumpy flesh with muscle fibres and veins, lit so it bulges
// and shines wet, then pools of blood. Everything throbs with the shared
// heartbeat (global `beat_time`), which travels away from the camera, as if
// pumped from the tree behind you. `corruption` (0..1) sets how much growth
// there is; Act 1 Zone 1, next to the tree, is 1.0. Everything is snapped to a
// world-space pixel grid and dithered so it matches the pixel-art sprites.

global uniform float beat_time;

uniform float offset = 0.0;
uniform float corruption : hint_range(0.0, 1.0) = 1.0;
uniform float pixels_per_metre = 1000.0;  // Was 20 (the old pixel grid); now finer than a screen pixel.
// The road shape (World, from RoadShape): 64 samples along the view, at world
// z = ROAD_NEAR - i * ROAD_STEP: x = road centre, y = where the growth starts,
// z = where it is solid (metres from the centre). `path_offset` = how far the
// scenery is slid sideways (the ground pattern slides with it).
const float ROAD_NEAR = 12.0;
const float ROAD_STEP = 1.5;
uniform vec3 road[64];
uniform float path_offset = 0.0;
// World z the road samples are counted from (the character's z): sample i is at road_z + ROAD_NEAR - i * ROAD_STEP.
uniform float road_z = 0.0;
// A round hole in the ground (the giant vent's shaft, World): x across (scenery
// x), ground coordinate (z - offset), radius. Nothing is drawn inside it.
uniform vec3 hole = vec3(0.0, 100000.0, 0.0);
// A blood lake (the big bend, World): centre (scenery x, ground coordinate) and
// half size across / along. The growth turns to one big pool there, with
// ripples spreading from its middle on the beat.
uniform vec4 lake = vec4(0.0, 100000.0, 1.0, 1.0);
// A blood river across the whole world (the bridge, World): ground coordinate of
// its middle, half width. The ground stops at its ragged banks (nothing drawn
// over it); the river itself (BloodBridge) flows below, and the banks swell with growth.
uniform vec2 river = vec2(100000.0, 0.0);

uniform vec4 bone_light : source_color = vec4(0.45, 0.39, 0.29, 1.0);
uniform vec4 bone_mid : source_color = vec4(0.35, 0.30, 0.22, 1.0);
uniform vec4 bone_dark : source_color = vec4(0.25, 0.21, 0.16, 1.0);
uniform vec4 seam_color : source_color = vec4(0.15, 0.12, 0.09, 1.0);
uniform vec4 paint_color : source_color = vec4(0.52, 0.47, 0.36, 1.0);
uniform vec4 flesh_shine : source_color = vec4(0.86, 0.66, 0.58, 1.0);
uniform vec4 flesh_light : source_color = vec4(0.66, 0.42, 0.34, 1.0);
uniform vec4 flesh_mid : source_color = vec4(0.48, 0.25, 0.21, 1.0);
uniform vec4 flesh_dark : source_color = vec4(0.30, 0.12, 0.11, 1.0);
uniform vec4 flesh_deep : source_color = vec4(0.17, 0.06, 0.06, 1.0);
uniform vec4 vein_color : source_color = vec4(0.28, 0.10, 0.18, 1.0);
uniform vec4 blood_bright : source_color = vec4(0.78, 0.10, 0.08, 1.0);
uniform vec4 blood_color : source_color = vec4(0.42, 0.03, 0.04, 1.0);
uniform vec4 blood_deep : source_color = vec4(0.20, 0.01, 0.02, 1.0);
uniform vec4 blood_sheen : source_color = vec4(0.80, 0.42, 0.38, 1.0);
uniform vec4 node_glow : source_color = vec4(0.45, 0.95, 0.88, 1.0);
uniform float fog_start = 22.0;
uniform float fog_end = 70.0;

// Heartbeat: keep in step with scripts/world/heartbeat.gd.
const float BEAT_PERIOD = 1.2;  // 60 / 50 bpm
// Seconds the pulse wave takes per metre away from the camera.
const float BEAT_TRAVEL = 0.035;

// Mood (scripts/world/mood.gd): a dim light round the character, dark fog.
global uniform vec3 light_center;
global uniform vec2 light_range;
global uniform float light_ambient;
global uniform float light_stretch;
global uniform vec4 fog_tint : source_color;

// How lit a point is (smooth; `dith` unused).
float light_at(vec3 wp, float dith) {
	float d = length(vec2(wp.x - light_center.x, (wp.z - light_center.z) * light_stretch));
	float l = mix(light_ambient, 1.0, 1.0 - smoothstep(light_range.x, light_range.y, d));
	return clamp(l, light_ambient, 1.0);
}
varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

vec2 hash22(vec2 p) {
	float n = hash21(p);
	return vec2(n, hash21(p + n + 1.7));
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

// x = distance to the nearest cell point, y = gap to the second nearest (small on
// cell borders = crack lines), z = the nearest cell's random id.
vec3 voronoi(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	float id = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 r = g + hash22(i + g) - f;
			float d = dot(r, r);
			if (d < d1) {
				d2 = d1;
				d1 = d;
				id = hash21(i + g + 3.7);
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	return vec3(sqrt(d1), sqrt(d2) - sqrt(d1), id);
}

// 4x4 ordered dither, 0..1.
float bayer4(vec2 px) {
	int x = int(mod(px.x, 4.0));
	int y = int(mod(px.y, 4.0));
	int idx = x + y * 4;
	float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0,
			3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return (m[idx] + 0.5) / 16.0;
}

// Thin bright line where a noise crosses its middle (veins, sheen).
float ridge(float n) {
	return 1.0 - abs(n * 2.0 - 1.0);
}

// Phase 0..1 within one beat → strength. Strong "lub", weaker "dub".
float beat_pulse(float phase) {
	float lub = exp(-pow((phase - 0.05) / 0.05, 2.0));
	float dub = 0.6 * exp(-pow((phase - 0.24) / 0.05, 2.0));
	return lub + dub;
}

// Flesh height: lumps, curving muscle fibres and raised veins. The beat swells
// the lumps and tightens the fibres.
float flesh_height(vec2 q, float pulse) {
	float lump = fbm(q * 1.1 + 55.0);
	float ang = fbm(q * 0.12 + 9.0) * 6.2832;
	vec2 dir = vec2(cos(ang), sin(ang));
	// Fine, wavy fibres (were coarse even stripes that read as contour lines at full resolution).
	float fib = sin(dot(q, dir) * 38.0 + vnoise(q * 4.0) * 9.0 + vnoise(q * 11.0) * 3.0) * 0.5 + 0.5;
	float vein = smoothstep(0.86, 1.0, ridge(vnoise(q * 2.2 + 60.0)));
	// Fibres only a trace: stronger, they alias into a maze (Phase 2 redoes them).
	return lump * (1.0 + pulse * 0.35) + fib * (0.005 + 0.003 * pulse) + vein * 0.3;
}

void fragment() {
	// Ground coordinate (metres), fixed to the ground; the offset moves it toward +z.
	vec2 p = vec2(world_pos.x + path_offset, world_pos.z - offset);
	vec2 px = floor(p * pixels_per_metre);
	vec2 q = (px + 0.5) / pixels_per_metre;
	float dith = 0.0;  // No dither any more (high fidelity, not pixel art).
	if (length(q - hole.xy) < hole.z) {
		discard;
	}
	float river_d = abs(q.y - river.x) - river.y;  // < 0 over the river.
	if (river_d < (vnoise(vec2(q.x * 0.8, sign(q.y - river.x) * 7.0)) - 0.5) * 0.5) {
		discard;
	}

	// Where the road is here: x across it from its centre, and its growth edges.
	float rf = clamp((ROAD_NEAR - (world_pos.z - road_z)) / ROAD_STEP, 0.0, 62.999);
	int ri = int(floor(rf));
	vec3 rd = mix(road[ri], road[ri + 1], fract(rf));
	float rx = q.x - rd.x;

	// The beat travels away from the camera (pumped from the tree behind you).
	float away = max(light_center.z + 1.5 - world_pos.z, 0.0);
	float phase = fract(beat_time / BEAT_PERIOD - away * BEAT_TRAVEL / BEAT_PERIOD);
	float pulse = beat_pulse(phase);
	bool glows = false;

	// --- Concrete slabs ---
	vec2 slab_size = vec2(3.0, 2.5);
	vec2 sp = q / slab_size;
	sp.x += mod(floor(sp.y), 2.0) * 0.5;  // brick-like rows
	vec2 sid = floor(sp);
	vec2 sf = fract(sp);
	float seam_d = min(min(sf.x, 1.0 - sf.x) * slab_size.x, min(sf.y, 1.0 - sf.y) * slab_size.y);
	float slab_tint = hash21(sid) - 0.5;

	float grime = fbm(q * 0.22 + 33.0);
	float shade = fbm(q * 0.6) * 0.55 + vnoise(q * 5.0) * 0.3 + slab_tint * 0.15 + (grime - 0.5) * 0.5 + dith * 0.14;
	vec3 col = mix(bone_dark.rgb, bone_mid.rgb, smoothstep(0.32, 0.48, shade));  // Smooth tones (were 3 hard ones).
	col = mix(col, bone_light.rgb, smoothstep(0.58, 0.72, shade));
	// Some slabs are broken and sunk: darker rubble.
	bool broken = hash21(sid + 7.3) < 0.1;
	if (broken) {
		float rubble = vnoise(q * 9.0) + dith * 0.2;
		col = rubble > 0.55 ? bone_dark.rgb : seam_color.rgb;
	}

	// Faded lane paint: a dashed centre line and two edge lines.
	float wear = vnoise(q * 2.5 + 11.0);
	bool centre = abs(rx) < 0.12 && fract(q.y / 3.0) < 0.5;
	bool edges = abs(abs(rx) - 10.0) < 0.12;
	if (!broken && (centre || edges) && wear + dith * 0.2 > 0.5) col = paint_color.rgb;

	// Chipped seams between slabs (worn away in places).
	if (seam_d < 0.03 + vnoise(q * 3.0) * 0.05 && vnoise(q * 1.3 + 3.0) > 0.25) col = seam_color.rgb;

	// --- Growth from the sides ---
	// The middle lane (about 2 m either side) stays mostly clear; past about 8 m
	// it is all growth. Low corruption pushes it back off the road.
	float side = smoothstep(rd.y, rd.z, abs(rx));
	float g = fbm(q * 0.17 + vec2(3.1, 7.7));
	float cover = (g - 0.5) * 1.4 + side * 1.3 - 0.62 + (corruption - 1.0) * 1.5;
	float lake_d = length((q - lake.xy) / lake.zw);  // < 1 inside the lake.
	cover += (1.0 - smoothstep(0.75, 1.15, lake_d)) * 1.6;
	cover += (1.0 - smoothstep(0.0, 3.0, river_d)) * 1.2 * smoothstep(1.3, 2.4, abs(rx));
	float c = cover + dith * 0.05;

	// Cracks: more of them near the growth. Close to it they run with blood,
	// bright drops trickling along toward the road on each beat.
	vec2 warp = vec2(fbm(q * 0.4), fbm(q * 0.4 + 5.2)) * 1.5;
	vec3 v = voronoi(q * 0.55 + warp);
	float crack_mask = fbm(q * 0.3 + 21.0) + cover * 0.5 + corruption * 0.15;
	if (v.y < 0.035 && crack_mask > 0.5) {
		col = seam_color.rgb;
		if (c > -0.45) {
			col = v.y < 0.018 ? blood_color.rgb : blood_deep.rgb;
			float trickle = fract(abs(rx) * 0.9 + v.z * 3.0 + beat_time * 0.5);
			if (v.y < 0.018 && trickle < 0.12 + pulse * 0.1) col = blood_bright.rgb;
		}
	}

	// Small blood vessels: thin branching lines reaching far out over the concrete
	// from the growth (trunk → branches hanging off it → twigs off those). They
	// darken with blood on the beat, and bright pulses run along them.
	float reach = c + 0.75 - fbm(q * 0.5 + 77.0) * 0.25;
	if (reach > 0.0) {
		vec2 vw = vec2(fbm(q * 0.7 + 81.0), fbm(q * 0.7 + 93.0)) * 0.8;
		float trunk = ridge(vnoise(q * 0.9 + vw + 101.0));
		float branch = ridge(vnoise(q * 2.6 + vw * 2.0 + 131.0));
		float twig = ridge(vnoise(q * 6.5 + vw * 3.0 + 151.0));
		bool on_trunk = trunk > 0.983 - reach * 0.006;
		bool on_branch = branch > 0.975 && trunk > 0.8 && reach > 0.12;
		bool on_twig = twig > 0.965 && branch > 0.82 && trunk > 0.7 && reach > 0.25;
		if (on_trunk || on_branch || on_twig) {
			float flow = fract(trunk * 3.0 + branch * 1.5 - beat_time * 0.9 + rx * 0.15);
			col = on_trunk ? vein_color.rgb : mix(vein_color.rgb, blood_deep.rgb, 0.5);
			if (pulse > 0.5) col = blood_color.rgb;
			if (on_trunk && flow < 0.08) col = blood_bright.rgb;
		}
	}

	// Veins crawling out over the concrete toward the growth, pulsing.
	float vein_out = ridge(vnoise(q * 1.4 + 40.0));
	if (c > -0.35 && vein_out > 0.94 - (c + 0.35) * 0.08) {
		col = pulse > 0.5 ? blood_color.rgb : vein_color.rgb;
	}

	// Blood-soaked stain on the concrete just ahead of the growth.
	if (c > -0.3) col = mix(col, blood_deep.rgb, 0.45);

	// Ribbed rim: bands of skin gripping the concrete; they tighten on the beat.
	if (c > -0.14) {
		// Soft ribs (were hard stripes: without the pixel grid they read as contour lines).
		float rib = 0.5 + 0.5 * sin((cover * 14.0 + pulse * 0.08) * 6.2832);
		col = mix(flesh_dark.rgb, flesh_mid.rgb, smoothstep(0.25, 0.75, rib));
		col = mix(col, flesh_light.rgb, smoothstep(0.85, 1.0, rib) * 0.5);
	}

	// Living flesh: lit lumps and fibres, wet highlights, veins with blood flowing.
	if (c > 0.0) {
		float e = 1.0 / pixels_per_metre;
		float hx = flesh_height(q + vec2(e, 0.0), pulse) - flesh_height(q - vec2(e, 0.0), pulse);
		float hy = flesh_height(q + vec2(0.0, e), pulse) - flesh_height(q - vec2(0.0, e), pulse);
		vec3 n = normalize(vec3(-hx / (2.0 * e) * 0.5, -hy / (2.0 * e) * 0.5, 1.0));
		vec3 light_dir = normalize(vec3(-0.5, -0.6, 0.8));
		vec3 half_dir = normalize(light_dir + vec3(0.0, 0.7, 0.7));
		float diffuse = dot(n, light_dir) + dith * 0.12;
		float spec = pow(max(dot(n, half_dir), 0.0), 28.0);

		// Smooth shading through the flesh tones, a soft wet highlight.
		col = mix(flesh_deep.rgb, flesh_dark.rgb, smoothstep(0.2, 0.45, diffuse));
		col = mix(col, flesh_mid.rgb, smoothstep(0.5, 0.72, diffuse));
		col = mix(col, flesh_light.rgb, smoothstep(0.75, 0.92, diffuse));
		float shine_at = 0.55 + (1.0 - pulse) * 0.1;
		col = mix(col, flesh_shine.rgb, smoothstep(shine_at - 0.12, shine_at + 0.05, spec));

		// Veins: dark, flushing red on the beat, with blood pulsing along them.
		float vein = ridge(vnoise(q * 2.2 + 60.0));
		if (vein > 0.9) {
			col = pulse > 0.45 ? blood_color.rgb : vein_color.rgb;
			float flow = fract(vnoise(q * 0.8 + 5.0) * 6.0 - beat_time * 0.8);
			if (vein > 0.94 && flow < 0.15) col = blood_bright.rgb;
		}

		// A few cold glowing nodes: old tech buried in the meat.
		vec3 nv = voronoi(q * 0.9 + 90.0);
		if (nv.z < 0.05 * corruption && nv.x < 0.07 && c > 0.15) {
			col = node_glow.rgb * (0.55 + 0.45 * sin(TIME * 1.7 + nv.z * 80.0));
			glows = true;
		}
	}

	// Pools of blood the growth drains into: clotted lip, dark depths, beat ripples
	// spreading from each pool's centre, and a moving wet sheen.
	if (c > 0.45) {
		vec3 pv = voronoi(q * 0.35 + 120.0);
		float depth = c - 0.45;
		col = depth > 0.12 ? blood_deep.rgb : blood_color.rgb;
		float ring = fract(pv.x * 3.0 - beat_time * 0.6);
		if (lake_d < 1.0) {
			ring = fract(lake_d * 9.0 - beat_time * 0.5);  // One set of rings across the whole lake.
		}
		if (ring < 0.06 + pulse * 0.06 && dith > -0.3) col = blood_color.rgb;
		float sheen = ridge(vnoise(q * vec2(0.9, 1.6) + 70.0 + TIME * 0.05));
		if (sheen + dith * 0.04 > 0.965) col = blood_sheen.rgb;
		else if (sheen > 0.92 && dith > 0.0) col = blood_bright.rgb;
		// Clotted lip where flesh meets the pool.
		if (c < 0.5) col = (vnoise(q * 8.0) + dith * 0.3 > 0.5) ? flesh_deep.rgb : blood_deep.rgb;
	}

	// Darker away from the character (swelling a touch on the beat); glowing nodes light themselves.
	if (!glows) col *= light_at(world_pos, dith) * (1.0 + 0.05 * pulse);

	// Distance fade into the dark.
	float fog = smoothstep(fog_start, fog_end, away);
	ALBEDO = mix(col, fog_tint.rgb, fog);
}
