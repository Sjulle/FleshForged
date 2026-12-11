shader_type canvas_item;
render_mode blend_mul, unshaded;
// The light falling on a UI screen (UiLight.shade_over): pools of warm light
// round each light (lamp, candles), darker between them and toward the edges,
// a short burst where a flash goes off. Multiplied over what is under it, so
// it only darkens (UiLight's bright pieces are lit by ui_lit instead).
// Everything in this rect's pixels.

uniform vec2 rect_size = vec2(720.0, 1280.0);
uniform int light_count = 0;
uniform vec4 lights[4];          // x, y, height, energy.
uniform vec3 light_colors[4];
uniform float darkest = 0.62;    // Light left far from every light.
uniform float pool = 360.0;      // Px: a light's pool radius (at energy 1).
uniform vec4 flash = vec4(0.0);  // x, y, -, strength.
uniform vec3 flash_color = vec3(1.0);

void fragment() {
	vec2 p = UV * rect_size;
	vec3 light = vec3(darkest);
	for (int i = 0; i < 4; i++) {
		if (i >= light_count) {
			break;
		}
		float r = pool * (0.6 + 0.4 * lights[i].w);
		float d = length(p - lights[i].xy) / r;
		float k = 1.0 - smoothstep(0.0, 1.0, d);
		light += light_colors[i] * (1.0 - darkest) * k * k * min(lights[i].w, 1.2);
	}
	float fd = length(p - flash.xy) / 260.0;
	light += flash_color * flash.w * 0.35 * (1.0 - smoothstep(0.0, 1.0, fd));
	// Darker toward the edges.
	vec2 e = abs(UV - 0.5) * 2.0;
	light *= 1.0 - 0.25 * pow(max(e.x, e.y), 4.0);
	COLOR = vec4(clamp(light, 0.0, 1.0), 1.0);
}
