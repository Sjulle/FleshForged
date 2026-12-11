shader_type spatial;
// The force field bubble round the character (ForceFieldBubble; Jacob: a
// blue force field round the character, like the globe's bar). Mostly see-
// through: a soft bright rim (fresnel), a faint hex shimmer drifting over it,
// stronger the fuller the force field. A hit sends a ripple out from where it
// came from and flashes it; breaking flares it and breaks it up cell by cell;
// coming back sweeps it in from the ground up.
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled, fog_disabled;

uniform float strength = 1.0;     // 0..1: how full the force field is (0 = gone).
uniform float flash = 0.0;        // A hit.
uniform vec3 hit_dir = vec3(0.0, 0.0, 1.0);  // Local direction the hit came from.
uniform float hit_age = 10.0;     // Seconds since the hit.
uniform float breaking = 0.0;     // 1 -> 0 after it broke.
uniform float form = 1.0;         // 0 -> 1 while it comes back.

varying vec3 local_pos;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float hex_edge(vec2 p) {
	vec2 r = vec2(1.0, 1.7320508);
	vec2 h = r * 0.5;
	vec2 a = mod(p, r) - h;
	vec2 b = mod(p - h, r) - h;
	vec2 g = dot(a, a) < dot(b, b) ? a : b;
	vec2 q = abs(g);
	return 0.5 - max(dot(q, normalize(vec2(1.0, 1.7320508))), q.x);
}

vec2 hex_id(vec2 p) {
	vec2 r = vec2(1.0, 1.7320508);
	vec2 h = r * 0.5;
	vec2 a = mod(p, r) - h;
	vec2 b = mod(p - h, r) - h;
	return dot(a, a) < dot(b, b) ? p - a : p - b;
}

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	vec3 n = normalize(local_pos);
	float fres = pow(1.0 - abs(dot(NORMAL, VIEW)), 2.2);
	vec2 hp = vec2(atan(n.x, n.z) * 2.2, n.y * 3.2 + TIME * 0.08) * 2.0;
	float line = smoothstep(0.07, 0.0, hex_edge(hp));
	float shimmer = 0.5 + 0.5 * sin(TIME * 2.3 + n.y * 7.0 + atan(n.x, n.z) * 3.0);
	// Ripple from the hit.
	float dist = acos(clamp(dot(n, normalize(hit_dir)), -1.0, 1.0));
	float ring = smoothstep(0.35, 0.0, abs(dist - hit_age * 4.0)) * exp(-hit_age * 2.5);
	float near_hit = smoothstep(1.0, 0.0, dist) * exp(-hit_age * 6.0);
	// Coming back: sweeps up from the bottom.
	float sweep_y = mix(-1.2, 1.2, form);
	float formed = smoothstep(sweep_y + 0.05, sweep_y - 0.05, n.y);
	float sweep_line = smoothstep(0.08, 0.0, abs(n.y - sweep_y)) * (1.0 - form) * 4.0;
	float s = strength * formed;
	// Breaking: cells flare and drop out.
	float cell = hash(hex_id(hp));
	float shards = breaking * step(cell, breaking) * (0.6 + line);
	vec3 blue = vec3(0.1, 0.35, 1.0);
	vec3 cyan = vec3(0.5, 0.95, 1.0);
	vec3 col = blue * fres * (0.55 + 0.25 * shimmer) * s;
	col += cyan * line * (0.05 + 0.25 * fres) * s * (0.7 + 0.3 * shimmer);
	col += cyan * (ring * (0.6 + line) + near_hit * 0.6) * max(s, 0.2);
	col += (blue + cyan) * flash * (0.25 + fres * 0.6) * max(s, 0.3);
	col += cyan * shards * 1.4;
	col += cyan * sweep_line * strength;
	col *= 1.8;
	ALBEDO = col;
	ALPHA = clamp(max(max(col.r, col.g), col.b) * 0.85, 0.0, 0.9);
}
