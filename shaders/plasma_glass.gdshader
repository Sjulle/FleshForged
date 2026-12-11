shader_type spatial;
// Tech magic (Jacob: magic comes from tech): panes of hot glass, amber and
// orange, each outlined by a glowing cyan edge. Used for the fireball's
// faceted shell, its shards and the cast lattice (fill 0 = edges only, a
// wireframe). Meshes come from TechFX: UV2 holds each triangle's barycentric
// corner (for the edges), UV.x a random value per pane (its tint and flicker).
// The particle / vertex COLOR tints it and fades it (alpha).
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

uniform vec4 fill_color : source_color = vec4(1.0, 0.55, 0.15, 1.0);
uniform vec4 fill_hot : source_color = vec4(1.0, 0.85, 0.45, 1.0);
uniform vec4 edge_color : source_color = vec4(0.1, 0.8, 1.0, 1.0);  // Deep cyan: stays cyan over the warm glow.
uniform float fill = 0.35;  // How strongly the panes themselves glow (0 = wireframe).
uniform float edge_width = 1.6;  // In screen pixels.
uniform float edge_glow = 0.9;
uniform float flicker = 1.0;  // How much the panes flicker.
uniform bool rect = false;  // Rectangle panes (the tail, GlassTail): UV2 is the 0..1 spot in the pane, not a triangle corner.

varying vec3 bary;
varying vec2 spot;
varying float pane;

void vertex() {
	bary = vec3(UV2.x, UV2.y, 1.0 - UV2.x - UV2.y);
	spot = UV2;
	pane = UV.x;
}

void fragment() {
	// Distance to the pane's nearest edge (0.33 at a triangle's centre, 0.5 at a rectangle's).
	float m = rect ? min(min(spot.x, 1.0 - spot.x), min(spot.y, 1.0 - spot.y)) * 0.66 : min(bary.x, min(bary.y, bary.z));
	float w = fwidth(m) * edge_width;
	float edge = 1.0 - smoothstep(0.0, max(w, 1e-4), m);
	// Hot at the pane's centre, cooler toward its edge; each pane its own shade.
	float centre = smoothstep(0.0, 0.33, m);
	float shimmer = 1.0 - flicker * 0.35 * (0.5 + 0.5 * sin(TIME * (9.0 + pane * 13.0) + pane * 40.0));
	vec3 pane_col = mix(fill_color.rgb, fill_hot.rgb, centre * (0.4 + 0.6 * pane)) * fill * shimmer;
	// Facing away from the camera: the glass looks thinner (dimmer).
	float facing = 0.55 + 0.45 * abs(dot(NORMAL, VIEW));
	vec3 col = pane_col * facing + edge_color.rgb * edge * edge_glow;
	ALBEDO = col * COLOR.rgb;
	ALPHA = clamp((fill * 0.6 * facing + edge) * COLOR.a, 0.0, 1.0);
}
