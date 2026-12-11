// Echo Rune's stone on the floor (scripts/skills/echo_rune.gd, art from
// RuneStoneArt): the stone lit like the world (shaders/light.gdshaderinc), so it
// sits in the dark with the ground; only the cut rune and the cracks glow.
// mask: R = glow amount, G = when it lights while carving (vs `reveal`),
// B = the faint impression left after it crumbles, A = crumble noise.
shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never;

#include "res://shaders/light.gdshaderinc"

uniform sampler2D stone_tex : source_color, filter_linear_mipmap;
uniform sampler2D mask_tex : filter_linear_mipmap;
// 0..1: how far the carving has run (the cuts light in stroke by stroke).
uniform float reveal = 1.0;
// How bright the cuts glow (faint at rest, flares on an echo).
uniform float glow = 0.4;
// 0 = whole stone, 1 = crumbled to its impression.
uniform float crumble = 0.0;
// Fades everything (the stone settling in, the impression going).
uniform float fade = 1.0;
uniform vec4 glow_color : source_color = vec4(0.35, 0.85, 1.0, 1.0);
uniform vec4 hot_color : source_color = vec4(0.85, 0.98, 1.0, 1.0);

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec4 s = texture(stone_tex, UV);
	vec4 m = texture(mask_tex, UV);
	// Crumbling: the stone breaks up in patches (noise), the rim last.
	float keep = smoothstep(crumble * 1.15 - 0.06, crumble * 1.15 + 0.02, m.a);
	vec3 lit = light_at(world_pos, 0.0);
	vec3 stone = s.rgb * lit;
	vec3 scar = s.rgb * 0.45 * lit;  // The dark, shallow impression left behind.
	vec3 col = mix(scar, stone, keep);
	float a = s.a * mix(m.b * 0.55, 1.0, keep);
	col = fogged(col, world_pos, 0.0);
	// The cuts glow (only where the carving has reached), cyan at the lips, a hot
	// core when bright.
	float on = smoothstep(m.g - 0.04, m.g + 0.01, reveal);
	float g = m.r * on * glow * keep;
	vec3 light_col = mix(glow_color.rgb, hot_color.rgb, clamp(m.r * glow - 0.6, 0.0, 1.0));
	col += light_col * g * 1.6;
	a = max(a, clamp(g, 0.0, 1.0));
	if (a * fade < 0.01) {
		discard;
	}
	ALBEDO = col;
	ALPHA = a * fade;
}
