shader_type spatial;
render_mode unshaded;

// The open ground of a zone (World + ZoneLayout). The pattern is fixed in world
// space; the plane follows the camera and the character walks over it.
//
// Look (Jacob: an open plane like D2 / PoE, much more fantasy, only small hints
// of the old world): dark earth strewn with pebbles and bone chips; old worn
// flagstones along the main path (the trail the character follows) and in
// ruined patches elsewhere, their cracks running with blood; and big patches
// of living flesh spread over the plane (ribbed rim, lit lumps and fibres,
// veins, pools of blood), kept back from the trail. Everything throbs with the
// shared heartbeat (global `beat_time`). `corruption` (0..1) sets how much
// flesh. High fidelity (Phase 2): every layer has a height (bumps lit from the
// real lights, shared/light.gdshaderinc shade()), a gloss and a shine (wet
// flesh and blood glisten); fine detail fades out before it would alias.
//
// `zone_map` (ZoneLayout.map, 1 px per metre over `zone_rect`): distance to the
// main path / MAP_MAX.

global uniform float beat_time;
#include "res://shaders/light.gdshaderinc"

uniform float corruption : hint_range(0.0, 1.0) = 1.0;
uniform sampler2D zone_map : filter_linear, repeat_disable;
// x, z of the zone's corner, then its size.
uniform vec4 zone_rect = vec4(-75.0, -150.0, 150.0, 150.0);
const float MAP_MAX = 16.0;

uniform vec4 earth_light : source_color = vec4(0.27, 0.21, 0.17, 1.0);
uniform vec4 earth_mid : source_color = vec4(0.19, 0.15, 0.12, 1.0);
uniform vec4 earth_dark : source_color = vec4(0.12, 0.09, 0.08, 1.0);
uniform vec4 bone_light : source_color = vec4(0.45, 0.39, 0.29, 1.0);
uniform vec4 bone_mid : source_color = vec4(0.35, 0.30, 0.22, 1.0);
uniform vec4 bone_dark : source_color = vec4(0.25, 0.21, 0.16, 1.0);
uniform vec4 seam_color : source_color = vec4(0.10, 0.08, 0.06, 1.0);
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
const float BEAT_PERIOD = 1.2;
const float BEAT_TRAVEL = 0.035;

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
// cell borders), z = the nearest cell's random id.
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

float ridge(float n) {
	return 1.0 - abs(n * 2.0 - 1.0);
}

float beat_pulse(float phase) {
	return exp(-pow((phase - 0.05) / 0.05, 2.0)) + 0.6 * exp(-pow((phase - 0.24) / 0.05, 2.0));
}

// Flesh relief (metres): lumps, muscle fibres (wavy, along a slowly turning
// direction; `fib_fade` hides them where they'd alias), raised veins. Swells on
// the beat.
float flesh_height(vec2 q, float pulse, float fib_fade) {
	float lump = fbm(q * 1.1 + 55.0);
	float ang = fbm(q * 0.12 + 9.0) * 6.2832;
	vec2 dir = vec2(cos(ang), sin(ang));
	float fib = fib_fade > 0.0 ? sin(dot(q, dir) * 38.0 + vnoise(q * 4.0) * 9.0 + vnoise(q * 11.0) * 3.0) * 0.5 + 0.5 : 0.5;
	float vein = smoothstep(0.86, 1.0, ridge(vnoise(q * 2.2 + 60.0)));
	return lump * 0.14 * (1.0 + pulse * 0.35) + fib * 0.006 * fib_fade + vein * 0.035;
}

void fragment() {
	vec2 q = world_pos.xz;
	vec3 view = normalize(CAMERA_POSITION_WORLD - world_pos);

	// Distance to the main path, with a ragged edge.
	vec2 muv = (q - zone_rect.xy) / zone_rect.zw;
	float path_d = MAP_MAX;
	if (muv.x > 0.0 && muv.y > 0.0 && muv.x < 1.0 && muv.y < 1.0) {
		path_d = texture(zone_map, muv).r * MAP_MAX;
	}
	float pd = path_d + (fbm(q * 0.35 + 13.0) - 0.5) * 2.4;

	float away = max(light_center.z + 1.5 - world_pos.z, 0.0);
	float pulse = beat_pulse(fract(beat_time / BEAT_PERIOD - away * BEAT_TRAVEL / BEAT_PERIOD));
	bool glows = false;

	// Every layer sets colour, height (metres, for the bumps), gloss and shine.
	// --- Earth: dark soil with grit, pebbles and bone chips ---
	float grit_fade = detail_fade(world_pos, 14.0);
	float e = fbm(q * 0.5) * 0.6 + vnoise(q * 4.0) * 0.3 + (fbm(q * 0.06 + 40.0) - 0.5) * 0.5;
	vec3 col = mix(earth_dark.rgb, earth_mid.rgb, smoothstep(0.34, 0.5, e));
	col = mix(col, earth_light.rgb, smoothstep(0.56, 0.7, e));
	float grit = grit_fade > 0.0 ? vnoise(q * 14.0) : 0.5;
	col *= 1.0 + (grit - 0.5) * 0.35 * grit_fade;
	float h = e * 0.03 + grit * 0.006 * grit_fade;
	float gloss = 10.0;
	float shine = 0.08;
	// Pebbles (skipped on Low quality).
	vec3 pb = detail_level > 0.5 ? voronoi(q * 2.3 + 200.0) : vec3(1.0);
	float pebble = (1.0 - smoothstep(0.09, 0.13, pb.x)) * step(pb.z, 0.3);
	vec3 pebble_col = pb.z < 0.08 ? bone_light.rgb : (pb.z < 0.18 ? bone_dark.rgb : seam_color.rgb * 1.6);
	col = mix(col, pebble_col, pebble);
	h += pebble * (0.13 - pb.x) * 0.25;
	shine = mix(shine, 0.25, pebble);

	// --- Old flagstones: the trail, and ruined patches of paving here and there ---
	float paving = (1.0 - smoothstep(1.2, 3.0, pd)) + smoothstep(0.66, 0.76, fbm(q * 0.035 + 70.0)) * 0.9;
	vec2 fw = vec2(fbm(q * 0.3), fbm(q * 0.3 + 4.0)) * 0.45;
	vec3 fv = voronoi(q * 0.8 + fw);
	float stone = smoothstep(0.57, 0.63, paving + (fv.z - 0.5) * 0.6);
	if (stone > 0.0) {
		float sh = fbm(q * 0.6) * 0.5 + vnoise(q * 5.0) * 0.3 + (fv.z - 0.5) * 0.35;
		vec3 sc = mix(bone_dark.rgb, bone_mid.rgb, smoothstep(0.34, 0.5, sh));
		sc = mix(sc, bone_light.rgb, smoothstep(0.58, 0.72, sh));
		float worn = (1.0 - smoothstep(0.4, 1.0, pd)) * smoothstep(0.3, 0.45, sh);
		sc = mix(sc, bone_light.rgb, worn * 0.35);  // Worn down the middle of the trail.
		// Pits and fine grain in the stone.
		float pit_fade = detail_fade(world_pos, 9.0);
		float pit = pit_fade > 0.0 ? smoothstep(0.72, 0.86, vnoise(q * 9.0 + 31.0)) * pit_fade : 0.0;
		float grain_fade = detail_fade(world_pos, 22.0);
		float grain = grain_fade > 0.0 ? vnoise(q * 22.0 + 7.0) * grain_fade : 0.0;
		sc *= (1.0 - pit * 0.35) * (0.92 + grain * 0.16);
		// Joints between the stones: rounded edges falling into dark, grimy gaps.
		float joint = fv.y - vnoise(q * 3.0) * 0.04;
		float edge = smoothstep(0.03, 0.16, joint);
		sc = mix(seam_color.rgb, sc, smoothstep(0.03, 0.07, joint));
		sc = mix(sc * 0.75, sc, smoothstep(0.05, 0.14, joint));  // Grime along the edges.
		float sh_h = 0.03 * edge + sh * 0.02 - pit * 0.008 + grain * 0.002;
		col = mix(col, sc, stone);
		h = mix(h, sh_h, stone);
		gloss = mix(gloss, mix(16.0, 40.0, worn), stone);
		shine = mix(shine, mix(0.12, 0.35, worn), stone);
	}

	// --- Flesh: big patches over the plane, kept back from the trail ---
	float big = fbm(q * 0.033 + vec2(3.1, 7.7));
	float mid = fbm(q * 0.13 + 11.0);
	float cover = (big - 0.5) * 2.8 + (mid - 0.5) * 0.9 - 0.35 + (corruption - 1.0) * 1.5;
	cover -= (1.0 - smoothstep(1.5, 5.5, pd)) * 1.3;
	float c = cover;

	// Cracks through stone and earth, sunk in; near the flesh they run with blood.
	vec2 warp = vec2(fbm(q * 0.4), fbm(q * 0.4 + 5.2)) * 1.5;
	vec3 v = voronoi(q * 0.55 + warp);
	float crack = (1.0 - smoothstep(0.018, 0.034, v.y)) * smoothstep(0.42, 0.48, fbm(q * 0.3 + 21.0) + cover * 0.5);
	if (crack > 0.0) {
		vec3 cc = seam_color.rgb;
		float bloody = smoothstep(-0.5, -0.4, c);
		vec3 bc = mix(blood_deep.rgb, blood_color.rgb, 1.0 - smoothstep(0.008, 0.02, v.y));
		float trickle = fract(v.z * 3.0 + length(q) * 0.3 + beat_time * 0.5);
		bc = mix(bc, blood_bright.rgb, (1.0 - smoothstep(0.1, 0.16 + pulse * 0.1, trickle)) * (1.0 - smoothstep(0.01, 0.02, v.y)));
		cc = mix(cc, bc, bloody);
		col = mix(col, cc, crack);
		h -= crack * 0.03;
		gloss = mix(gloss, 90.0, crack * bloody);
		shine = mix(shine, 1.0, crack * bloody);
	}

	// Blood vessels reaching out from the flesh over the ground, raised.
	float reach = c + 0.75 - fbm(q * 0.5 + 77.0) * 0.25;
	if (reach > 0.0) {
		vec2 vw = vec2(fbm(q * 0.7 + 81.0), fbm(q * 0.7 + 93.0)) * 0.8;
		float trunk = ridge(vnoise(q * 0.9 + vw + 101.0));
		float branch = ridge(vnoise(q * 2.6 + vw * 2.0 + 131.0));
		float twig = detail_level > 0.5 ? ridge(vnoise(q * 6.5 + vw * 3.0 + 151.0)) : 0.0;
		float t_at = 0.983 - reach * 0.006;
		float on_trunk = smoothstep(t_at - 0.004, t_at + 0.003, trunk);
		float on_branch = smoothstep(0.97, 0.978, branch) * smoothstep(0.78, 0.82, trunk) * step(0.12, reach);
		float on_twig = smoothstep(0.96, 0.968, twig) * smoothstep(0.8, 0.84, branch) * step(0.7, trunk) * step(0.25, reach)
				* detail_fade(world_pos, 6.5);
		float vessel = max(on_trunk, max(on_branch, on_twig));
		if (vessel > 0.0) {
			float flow = fract(trunk * 3.0 + branch * 1.5 - beat_time * 0.9);
			vec3 vc = mix(mix(vein_color.rgb, blood_deep.rgb, 0.5), vein_color.rgb, on_trunk);
			vc = mix(vc, blood_color.rgb, smoothstep(0.4, 0.6, pulse));
			vc = mix(vc, blood_bright.rgb, on_trunk * (1.0 - smoothstep(0.05, 0.1, flow)));
			col = mix(col, vc, vessel);
			h += vessel * (0.012 + 0.006 * pulse);
			gloss = mix(gloss, 60.0, vessel);
			shine = mix(shine, 0.7, vessel);
		}
	}

	// Blood-soaked ground just outside the flesh: dark and damp.
	float soaked = smoothstep(-0.34, -0.26, c);
	col = mix(col, blood_deep.rgb, soaked * 0.45);
	gloss = mix(gloss, 40.0, soaked);
	shine = mix(shine, 0.35, soaked);

	// Ribbed rim: ridges of skin gripping the ground; they tighten on the beat.
	float rim = smoothstep(-0.16, -0.12, c);
	if (rim > 0.0) {
		float rib = 0.5 + 0.5 * sin((cover * 14.0 + pulse * 0.08) * 6.2832);
		vec3 rc = mix(flesh_dark.rgb, flesh_mid.rgb, smoothstep(0.2, 0.8, rib));
		col = mix(col, rc, rim);
		h = mix(h, 0.02 + rib * 0.008 * detail_fade(world_pos, 7.0), rim);  // Low ridges: high ones glint in stripes.
		gloss = mix(gloss, 40.0, rim);
		shine = mix(shine, 0.35, rim);
	}

	// Living flesh: lumps and fibres, slick and glistening, veins with blood flowing.
	float flesh = smoothstep(-0.02, 0.04, c);
	if (flesh > 0.0) {
		float lump = fbm(q * 1.1 + 55.0);
		float fh = flesh_height(q, pulse, detail_fade(world_pos, 38.0));
		// Darker in the folds, paler on the swells.
		vec3 fc = mix(flesh_deep.rgb, flesh_dark.rgb, smoothstep(0.15, 0.32, lump));
		fc = mix(fc, flesh_mid.rgb, smoothstep(0.32, 0.5, lump));
		fc = mix(fc, flesh_light.rgb, smoothstep(0.55, 0.78, lump) * 0.8);
		fc = mix(fc, vec3(0.6, 0.13, 0.11), 0.3);  // Meatier: red, not brown.
		fc = mix(fc, blood_color.rgb, pulse * 0.12);
		float vein = ridge(vnoise(q * 2.2 + 60.0));
		float on_vein = smoothstep(0.88, 0.92, vein);
		vec3 vc = mix(mix(vein_color.rgb, blood_color.rgb, 0.45), blood_color.rgb * 1.3, smoothstep(0.35, 0.55, pulse));
		float flow = fract(vnoise(q * 0.8 + 5.0) * 6.0 - beat_time * 0.8);
		vc = mix(vc, blood_bright.rgb, smoothstep(0.93, 0.95, vein) * (1.0 - smoothstep(0.1, 0.16, flow)));
		fc = mix(fc, vc, on_vein);
		col = mix(col, fc, flesh);
		h = mix(h, 0.04 + fh, flesh);
		gloss = mix(gloss, 60.0, flesh);
		shine = mix(shine, 0.5 + 0.25 * pulse, flesh);
		// Very rarely a cold glowing node: a last trace of the old world in the meat.
		vec3 nv = voronoi(q * 0.9 + 90.0);
		if (nv.z < 0.015 * corruption && nv.x < 0.07 && c > 0.15) {
			col = node_glow.rgb * (0.55 + 0.45 * sin(TIME * 1.7 + nv.z * 80.0));
			glows = true;
		}
	}

	// Pools of blood the flesh drains into: a clotted lip, then dark glossy blood
	// with rings spreading on the beat (the shine is the real light on it).
	float lip = smoothstep(0.73, 0.77, c);
	if (lip > 0.0) {
		float pool = smoothstep(0.79, 0.83, c);
		vec3 pv = voronoi(q * 0.12 + 120.0);
		float clot = vnoise(q * 8.0);
		vec3 lc = mix(flesh_deep.rgb, blood_deep.rgb, smoothstep(0.4, 0.6, clot));
		vec3 pc = mix(blood_color.rgb, blood_deep.rgb, smoothstep(0.85, 0.95, c));
		float ring = fract(pv.x * 2.0 - beat_time * 0.6);
		float ripple = (1.0 - smoothstep(0.0, 0.05 + pulse * 0.04, ring)) * smoothstep(0.0, 0.01, ring);
		pc = mix(pc, blood_color.rgb, ripple * 0.5);
		col = mix(col, mix(lc, pc, pool), lip);
		h = mix(h, mix(0.05 + clot * 0.02, 0.03 + ripple * 0.004, pool), lip);
		gloss = mix(gloss, mix(40.0, 140.0, pool), lip);
		shine = mix(shine, mix(0.6, 1.6, pool), lip);
	}

	if (glows) {
		ALBEDO = edge_fogged(col, world_pos, 0.0);
	} else {
		vec3 n = bump_normal(vec3(0.0, 1.0, 0.0), world_pos, h);
		col = shade(col, n, world_pos, view, gloss, shine) * (1.0 + 0.05 * pulse);
		ALBEDO = fogged(col, world_pos, 0.0);
	}
}
