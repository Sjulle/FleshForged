shader_type canvas_item;
render_mode blend_mul, unshaded;
// Light over a UI screen (the skill picker): a warm lamp pool from the top
// centre, falling off into a cold dark vignette. Smooth (Phase 4; was dithered
// bands on the 4 px pixel grid). Multiplies what's under it, so it only
// darkens; a separate additive glow brightens the pool. Jacob: the bottom was
// too dark, so a second, wider and weaker fill keeps the lower part readable.

uniform vec2 rect_size = vec2(720.0, 1280.0);
uniform vec2 lamp = vec2(0.5, 0.02); // Lamp position (0..1 of the rect).
uniform float flicker = 1.0; // 0.9..1.05, set from code.
uniform float darkest = 0.62; // Light left in the far corners.
uniform float fill = 0.72; // The wide fill's light reaching the bottom.
uniform vec3 warm = vec3(1.0, 0.95, 0.88);
uniform vec3 cold = vec3(0.8, 0.82, 0.9);

void fragment() {
	vec2 uv = UV;
	// The lamp pool: an ellipse, wider than tall in screen terms.
	vec2 d = (uv - lamp) * vec2(rect_size.x / rect_size.y, 1.0) * vec2(1.3, 1.0);
	float pool = 1.0 - smoothstep(0.0, 0.95, length(d));
	// A wide, soft fill from the same lamp, so the bottom isn't lost.
	float wide = mix(fill, 1.0, 1.0 - smoothstep(0.2, 1.0, uv.y));
	// Vignette toward the sides, a little toward the bottom corners.
	vec2 e = abs(uv - 0.5) * 2.0;
	float vignette = 1.0 - 0.4 * pow(e.x, 3.0) - 0.2 * pow(max(e.x, e.y), 6.0);
	float light = max(mix(darkest, 1.0, pool * flicker), wide * mix(0.92, 1.0, flicker)) * vignette;
	light = clamp(light, 0.0, 1.0);
	vec3 tint = mix(cold, warm, max(pool, 0.4));
	COLOR = vec4(clamp(tint * light, 0.0, 1.0), 1.0);
}
