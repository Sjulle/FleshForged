shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

// The inside of the giant vent's shaft (GiantVent): rusted metal ribs going down
// into the dark, a dim orange heat glow far below that flares when the fan spins
// up (`glow`). Dithered bands, world pixel grid, the Mood light and fog.

#include "res://shaders/light.gdshaderinc"

uniform float depth = 12.0;
uniform float glow = 0.3;
uniform vec4 rust : source_color = vec4(0.32, 0.17, 0.09, 1.0);
uniform vec4 metal : source_color = vec4(0.2, 0.19, 0.17, 1.0);
uniform vec4 heat : source_color = vec4(1.0, 0.42, 0.12, 1.0);
uniform float pixels_per_metre = 1000.0;  // Was 20 (the old pixel grid); now finer than a screen pixel.
uniform float fog_start = 22.0;
uniform float fog_end = 70.0;

varying vec3 world_pos;
varying vec3 obj;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float bayer4(vec2 px) {
	int x = int(mod(px.x, 4.0));
	int y = int(mod(px.y, 4.0));
	float m[16] = float[16](0.0, 8.0, 2.0, 10.0, 12.0, 4.0, 14.0, 6.0,
			3.0, 11.0, 1.0, 9.0, 15.0, 7.0, 13.0, 5.0);
	return (m[x + y * 4] + 0.5) / 16.0;
}

void vertex() {
	obj = VERTEX;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 px = floor(vec2(atan(obj.z, obj.x) * 4.5, obj.y) * pixels_per_metre);
	float dith = 0.0;  // No dither any more (high fidelity, not pixel art).
	float down = clamp(-(obj.y - depth * 0.5) / depth, 0.0, 1.0);  // 0 at the rim, 1 at the bottom.
	// Ribs every 0.8 m, vertical seams, rust streaks.
	float rib = fract(obj.y / 0.8);
	float seam = fract(atan(obj.z, obj.x) / 6.2832 * 24.0);
	vec3 col = hash21(floor(vec2(atan(obj.z, obj.x) * 4.5, obj.y) / vec2(0.3, 1.5))) + dith * 0.3 > 0.55 ? rust.rgb : metal.rgb;
	if (rib < 0.12) col *= 1.5;
	if (rib > 0.12 && rib < 0.2) col *= 0.45;
	if (seam < 0.04) col *= 0.5;
	// Into the dark with depth.
	float dark = 1.0 - pow(down, 0.5);
	col *= clamp(dark, 0.0, 1.0);
	// The heat glow from far below, flaring with the fan.
	float h = smoothstep(0.3, 1.0, down) * (0.55 + 0.45 * glow);
	col = mix(col, heat.rgb * (0.5 + 0.5 * glow), clamp(h, 0.0, 1.0) * 0.85);
	if (obj.y < -depth * 0.49) col = heat.rgb * (0.4 + 0.6 * glow);  // The bottom.
	col *= mix(light_at(world_pos, 0.0), vec3(1.0), h);
	ALBEDO = mix(fogged(col, world_pos, 0.0), edge_fogged(col, world_pos, 0.0), h);
}
