shader_type canvas_item;

// Full-screen mood filter over the 3D view (under the HUD). Set by Mood presets.
// Vignette round the character (darker corners and sides), the top of the
// screen (the far road and the horizon) darker still, less saturation, deeper
// blacks, cold shadows and warm lights (SOMA darks, Scorn ochre), and a little
// flickering grain (per screen pixel, smooth: the game left pixel art).

uniform sampler2D screen : hint_screen_texture, filter_nearest;
// 0 = off (the image passes through untouched).
uniform float strength = 1.0;
uniform float vignette = 0.55;
uniform float top = 0.4;
uniform float saturation = 0.8;
uniform float black = 0.04;
uniform float grain = 0.035;
// Where the character stands on screen (UV); the vignette centres on it.
uniform vec2 centre = vec2(0.5, 0.66);
uniform vec3 shadow_tint = vec3(0.82, 0.92, 0.98);
uniform vec3 light_tint = vec3(1.06, 1.0, 0.9);

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float bayer4(vec2 px) {
	int x = int(mod(px.x, 4.0));
	int y = int(mod(px.y, 4.0));
	int idx = x + y * 4;
	float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0,
			3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return (m[idx] + 0.5) / 16.0;
}

void fragment() {
	vec3 c = texture(screen, SCREEN_UV).rgb;
	if (strength > 0.0) {
		vec2 px = floor(SCREEN_UV / SCREEN_PIXEL_SIZE);

		float lum = dot(c, vec3(0.299, 0.587, 0.114));
		c = mix(vec3(lum), c, saturation);
		c = max(c - black, 0.0) / (1.0 - black);
		c *= mix(shadow_tint, light_tint, smoothstep(0.08, 0.5, lum));

		// Vignette (an oval round the character) and the darker top.
		vec2 d = (SCREEN_UV - centre) * vec2(1.25, 0.85);
		float v = smoothstep(0.25, 0.75, length(d)) * vignette;
		float t = (1.0 - smoothstep(0.0, 0.45, SCREEN_UV.y)) * top;
		float dark = clamp(1.0 - v - t, 0.0, 1.0);
		c *= dark;

		float n = hash21(px + floor(TIME * 12.0) * 13.7) - 0.5;
		c += n * grain * (0.4 + lum);
		c = mix(texture(screen, SCREEN_UV).rgb, c, strength);
	}
	COLOR = vec4(max(c, 0.0), 1.0);
}
