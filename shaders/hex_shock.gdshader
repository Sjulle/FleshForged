shader_type spatial;
// The tech fireball's shockwave on the ground: a hexagon ring racing out (a
// glowing cyan edge with amber heat behind it) and a faint hex grid lighting
// up inside it, fading. TechFX animates `progress` (0..1) and `fade`.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

uniform float progress = 0.0;
uniform float fade = 1.0;
uniform vec4 edge_color : source_color = vec4(0.3, 0.95, 1.0, 1.0);
uniform vec4 heat_color : source_color = vec4(1.0, 0.5, 0.12, 1.0);
uniform float cells = 7.0;  // Hex cells across the plane.

// Distance to the centre in "hexagon" terms (1 = the hexagon touching the plane's edge).
float hex_dist(vec2 p) {
	p = abs(p);
	return max(p.x * 0.866025 + p.y * 0.5, p.y);
}

// Distance to the nearest hex cell edge (0 on the lines .. 0.5 in a cell's middle).
float hex_grid(vec2 p) {
	vec2 r = vec2(1.0, 1.732051);
	vec2 h = r * 0.5;
	vec2 a = mod(p, r) - h;
	vec2 b = mod(p - h, r) - h;
	vec2 g = abs(dot(a, a) < dot(b, b) ? a : b);
	return 0.5 - max(dot(g, vec2(0.5, 0.866025)), g.x);  // Same orientation as the tiling.
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float d = hex_dist(p);
	float ring = 1.0 - smoothstep(0.0, 0.05, abs(d - progress));
	float behind = smoothstep(progress, progress - 0.35, d) * step(d, progress);  // Heat just inside the ring.
	float grid = 1.0 - smoothstep(0.0, 0.04, hex_grid(p * cells));
	vec3 col = edge_color.rgb * ring * 1.4 + heat_color.rgb * behind * 0.18 + edge_color.rgb * grid * behind * 0.35;
	ALBEDO = col;
	ALPHA = clamp((ring + behind * (0.15 + 0.5 * grid)) * fade, 0.0, 1.0) * step(d, 1.0);
}
