shader_type spatial;
// Both sides drawn (procedural tubes can be seen into), lit with the right normal.
render_mode unshaded, cull_disabled;

// Shared look for 3D props (pipes, flesh growths, machines). High fidelity
// (Phase 2): lit from the real lights by shade() (light.gdshaderinc), with fine
// grain, pits and scratches, worn bright edges, rust patches (heavier low
// down, flaky and dull), grime near the ground, and a shine (`shininess`,
// `shine_cut`: lower = shinier). `dark`/`mid`/`light` are the material's tones.
// `flicker` parts glow by themselves.
// `flesh` = 1 makes it living flesh: it swells on the shared heartbeat (global
// `beat_time`, same wave as the ground), veins flush red and the skin reddens.

global uniform float beat_time;

uniform vec4 dark : source_color = vec4(0.16, 0.16, 0.15, 1.0);
uniform vec4 mid : source_color = vec4(0.28, 0.28, 0.26, 1.0);
uniform vec4 light : source_color = vec4(0.42, 0.41, 0.37, 1.0);
uniform vec4 shine : source_color = vec4(0.70, 0.66, 0.58, 1.0);
uniform vec4 rust_dark : source_color = vec4(0.22, 0.10, 0.06, 1.0);
uniform vec4 rust_light : source_color = vec4(0.50, 0.25, 0.11, 1.0);
// Share of the surface covered in rust patches (0..1).
uniform float rust = 0.0;
uniform float shininess = 14.0;
// Highlight shows above this (lower = bigger highlight).
uniform float shine_cut = 0.6;
uniform float noise_scale = 2.5;
// > 0: the noise follows the part's real size (scaled balls, e.g. monster
// bodies), not its unscaled mesh, and is this much finer.
uniform float real_scale = 0.0;
// How far living flesh is pushed toward raw red (0..1).
uniform float redden = 0.35;
// Veins show where the vein noise is above this (higher = thinner, fewer).
uniform float vein_cut = 0.88;
// Bulges pushed out of the surface (metres), so scaled balls aren't smooth.
uniform float lumpy = 0.0;
// 1 = multiply by the mesh's vertex colours (spike tips darken this way).
uniform float vertex_tint = 0.0;
// 1 = flickers now and then like a failing light (tech glow).
uniform float flicker = 0.0;

uniform float flesh = 0.0;
// Metres the flesh swells outward on the beat.
uniform float swell = 0.05;
uniform vec4 vein_color : source_color = vec4(0.28, 0.10, 0.18, 1.0);
uniform vec4 blood_color : source_color = vec4(0.55, 0.05, 0.06, 1.0);

uniform float fog_start = 22.0;
uniform float fog_end = 70.0;

// Heartbeat: keep in step with scripts/world/heartbeat.gd and the ground shader.
const float BEAT_PERIOD = 1.2;
const float BEAT_TRAVEL = 0.035;

#include "res://shaders/light.gdshaderinc"
varying vec3 world_pos;
varying vec3 obj_pos;
varying float beat;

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

// Cheap 3D-ish noise: three 2D slices averaged.
float vnoise3(vec3 p) {
	return (vnoise(p.xy) + vnoise(p.yz + 7.1) + vnoise(p.zx + 3.3)) / 3.0;
}

float ridge(float n) {
	return 1.0 - abs(n * 2.0 - 1.0);
}

float beat_pulse(float phase) {
	float lub = exp(-pow((phase - 0.05) / 0.05, 2.0));
	float dub = 0.6 * exp(-pow((phase - 0.24) / 0.05, 2.0));
	return lub + dub;
}

void vertex() {
	// Merged meshes (MeshMerge) carry each part's own local position in
	// CUSTOM0 and its scale in CUSTOM1 (> 0 = merged), so noise, lumps and
	// swell follow the part as they did before it was merged.
	bool merged = CUSTOM1.x > 0.0;
	vec3 local = merged ? CUSTOM0.xyz : VERTEX;
	vec3 model_scl = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	vec3 scl = merged ? CUSTOM1.xyz : model_scl;
	// A merged vertex is already in the parent's space (its normal too).
	vec3 lump_scl = merged ? vec3(1.0) : scl;
	float part = merged ? (scl.x + scl.y + scl.z) / 3.0 : 1.0;
	obj_pos = local;
	if (real_scale > 0.0) {
		obj_pos *= real_scale * scl;
	}
	if (lumpy > 0.0) {
		VERTEX += NORMAL / lump_scl * lumpy * (vnoise3(obj_pos * 1.2 + 5.0) - 0.45) * 2.0;
	}
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float away = max(-w.z, 0.0);
	beat = beat_pulse(fract(beat_time / BEAT_PERIOD - away * BEAT_TRAVEL / BEAT_PERIOD));
	if (flesh > 0.5) {
		VERTEX += NORMAL * beat * swell * part * (0.4 + vnoise3(local * 4.0));
	}
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(FRONT_FACING ? NORMAL : -NORMAL, 0.0)).xyz);
	vec3 view = normalize(CAMERA_POSITION_WORLD - world_pos);
	float tone = vnoise3(obj_pos * noise_scale * 1.7 + 4.0);

	if (flicker > 0.5) {
		// Glowing tech parts light themselves: shaded from a fixed light, flickering.
		float diffuse = dot(n, normalize(vec3(-0.5, 0.8, -0.4))) * 0.5 + 0.5;
		vec3 col = mix(dark.rgb, mid.rgb, smoothstep(0.3, 0.55, diffuse));
		col = mix(col, light.rgb, smoothstep(0.6, 0.85, diffuse));
		col *= mix(vec3(1.0), COLOR.rgb, vertex_tint);
		// Each glowing part (by rough position) drops out for a frame or two now and then.
		vec2 cell_id = floor(world_pos.xz * 2.0) + floor(world_pos.y * 2.0);
		float f = hash21(cell_id + floor(TIME * 14.0));
		if (f > 0.9) col *= 0.25;
		else if (f > 0.8) col *= 0.6;
		ALBEDO = edge_fogged(col, world_pos, 0.0);
	} else {
		// The material (lit by shade(): the light map, from its direction).
		vec3 col = mix(mid.rgb, light.rgb, 0.3 + 0.4 * tone);
		col *= mix(vec3(1.0), COLOR.rgb, vertex_tint);
		float fine = detail_fade(world_pos, 14.0);
		float grain = vnoise3(obj_pos * 14.0);
		// Pits and scratches.
		float pit = smoothstep(0.7, 0.82, vnoise3(obj_pos * 7.0 + 11.0)) * fine;
		float h = grain * 0.004 * fine - pit * 0.006;
		col *= (0.9 + grain * 0.2 * fine) * (1.0 - pit * 0.35);
		// Worn edges: where the surface bends sharply the paint and grime rub off.
		float bend = clamp(length(fwidth(n)) * 6.0, 0.0, 1.0);
		col = mix(col, light.rgb * 1.15, bend * 0.5);
		float gloss = shininess * 2.0;
		float sh = clamp((1.0 - shine_cut) * 1.4, 0.1, 1.0) + bend * 0.3;
		// Rust: patches, heavier toward the bottom, flaky and dull.
		float rn = vnoise3(obj_pos * noise_scale) + (0.25 - clamp(world_pos.y, 0.0, 1.0) * 0.25) * rust;
		float r = smoothstep(1.0 - rust * 0.6 - 0.04, 1.0 - rust * 0.6 + 0.04, rn);
		if (r > 0.0) {
			float flake = vnoise3(obj_pos * 20.0 + 3.0);
			vec3 rc = mix(rust_dark.rgb, rust_light.rgb, smoothstep(0.3, 0.75, flake * fine + 0.5 * (1.0 - fine)));
			col = mix(col, rc, r);
			h += r * flake * 0.004 * fine;
			gloss = mix(gloss, 8.0, r);
			sh = mix(sh, 0.04, r);
		}
		// Grime gathered low down, near the ground.
		col *= mix(0.65, 1.0, smoothstep(0.0, 0.7, world_pos.y));
		if (flesh > 0.5) {
			// Living flesh: lumpy, slick, veins standing out and flushing on the beat.
			float lump = vnoise3(obj_pos * 6.0 + 2.0);
			col = mix(col, vec3(0.55, 0.14, 0.12), redden) * (0.85 + lump * 0.35);
			col = mix(col, blood_color.rgb, beat * 0.15);
			float vein = ridge(vnoise3(obj_pos * 5.0 + 2.0));
			float on_vein = smoothstep(vein_cut, vein_cut + 0.03, vein);
			col = mix(col, mix(mix(vein_color.rgb, blood_color.rgb, 0.4), blood_color.rgb * 1.3, smoothstep(0.35, 0.55, beat)), on_vein);
			h += lump * 0.02 + on_vein * 0.008;
			gloss = 70.0;
			sh = 0.5 + 0.25 * beat;
		}
		n = bump_normal(n, world_pos, h);
		col = shade(col, n, world_pos, view, gloss, sh) * (1.0 + 0.05 * beat);
		ALBEDO = fogged(col, world_pos, 0.0);
	}
}
