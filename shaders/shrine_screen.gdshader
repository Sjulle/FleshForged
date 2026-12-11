shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, blend_mix, depth_draw_opaque;

// The shrine's screen (ShrineProp) and the buff popup over the character
// (`popup` = 1: just the icon, facing the camera, fading with `alpha`).
// Chunky pixel icons drawn from shapes on a small grid: 0 = Rage (a fang,
// damage), 1 = Frenzy (double chevron, attack speed), 2 = Mend (a heart, regen).
// The screen flickers, drops out, tears sideways in bands, has scanlines, and
// pulses its border while it can be tapped (`hint`). `used` = 1: dead static.

uniform int icon = 0;
uniform vec4 icon_color : source_color = vec4(0.9, 0.2, 0.15, 1.0);
uniform vec4 back_color : source_color = vec4(0.05, 0.16, 0.16, 1.0);
uniform vec4 line_color : source_color = vec4(0.45, 0.95, 0.88, 1.0);
// Pixels across the screen (the height follows the quad's shape).
uniform float grid = 18.0;
uniform vec2 size = vec2(0.9, 0.7);
uniform float hint = 0.0;
uniform float used = 0.0;
uniform float popup = 0.0;
uniform float alpha = 1.0;
uniform float seed = 0.0;
uniform float fog_start = 22.0;
uniform float fog_end = 70.0;
#include "res://shaders/light.gdshaderinc"

varying vec3 world_pos;

float hash(float n) {
	return fract(sin(n * 91.7 + seed * 13.1) * 43758.5453);
}

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233)) + seed) * 43758.5453);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (popup > 0.5) {
		float s = length(MODEL_MATRIX[0].xyz);
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2] * s, MODEL_MATRIX[3]);
	}
}

// Is pixel `p` (icon space, -1..1 both ways, y up) part of the icon?
bool icon_at(int which, vec2 p) {
	if (which == 0) {
		// Fang: a curved tooth pointing down, with a dark groove.
		float w = 0.62 * (1.0 - (0.75 - p.y) / 1.6);
		float cx = 0.18 * (0.75 - p.y);
		bool tooth = p.y < 0.75 && p.y > -0.9 && abs(p.x - cx) < w;
		bool root = p.y >= 0.75 && p.y < 0.95 && abs(p.x) < 0.7;
		bool groove = abs(p.x - cx - 0.05) < 0.08 && p.y < 0.5 && p.y > -0.3;
		return (tooth || root) && !groove;
	} else if (which == 1) {
		// Two chevrons pointing right.
		bool a = abs(abs(p.y) - (0.55 - (p.x + 0.85))) < 0.22 && p.x > -0.95 && p.x < -0.25 + 0.1;
		bool b = abs(abs(p.y) - (0.55 - (p.x - 0.05))) < 0.22 && p.x > -0.15 && p.x < 0.65;
		return (a || b) && abs(p.y) < 0.8;
	}
	// Heart.
	vec2 q = vec2(abs(p.x), p.y);
	bool lobe = length(q - vec2(0.42, 0.38)) < 0.42;
	bool point = q.x < 0.84 - (0.38 - q.y) * 0.62 && q.y < 0.38 && q.y > -0.9 + q.x * 0.9;
	return lobe || point;
}

void fragment() {
	vec2 uv = UV;
	float rows = floor(grid * size.y / size.x + 0.5);
	vec2 cells = vec2(grid, rows);
	float t = TIME;

	// Tearing: now and then a band of rows slides sideways.
	float tick = floor(t * 12.0);
	float row = floor(uv.y * cells.y);
	if (popup < 0.5 && hash(tick + row * 0.37) > 0.93) {
		uv.x += (hash(tick * 1.7 + row) - 0.5) * 0.25;
	}
	vec2 px = floor(uv * cells);
	vec2 c = (px + 0.5) / cells;
	// Icon space: square, centred, y up.
	vec2 p = (c - 0.5) * vec2(cells.x / cells.y, -1.0) * 2.0 / 0.72;
	if (popup > 0.5) {
		p = (c - 0.5) * vec2(1.0, -1.0) * 2.0 / 0.8;
	}
	bool on = icon_at(icon, p);

	if (popup > 0.5) {
		bool rim = !on && (icon_at(icon, p + vec2(0.13, 0.0)) || icon_at(icon, p - vec2(0.13, 0.0))
				|| icon_at(icon, p + vec2(0.0, 0.13)) || icon_at(icon, p - vec2(0.0, 0.13)));
		if (!on && !rim) {
			discard;
		}
		ALBEDO = on ? icon_color.rgb : vec3(0.05, 0.02, 0.02);
		ALPHA = alpha;
	} else {
		vec3 col = back_color.rgb;
		if (used > 0.5) {
			// Dead: grey static, a dim cyan line rolling down.
			float n = hash2(px + floor(t * 15.0));
			col = vec3(0.12 + n * 0.25);
			if (abs(c.y - fract(t * 0.4)) < 0.06) col = line_color.rgb * 0.35;
		} else {
			// Scanlines, the icon, a blinking border while it can be tapped.
			if (mod(px.y, 2.0) < 1.0) col *= 0.7;
			if (on) col = icon_color.rgb;
			bool border = px.x < 1.0 || px.y < 1.0 || px.x > cells.x - 2.0 || px.y > cells.y - 2.0;
			if (border) col = line_color.rgb * (0.35 + 0.65 * hint * (0.5 + 0.5 * sin(t * 6.0)));
			// Bright sweep line.
			if (abs(c.y - fract(t * 0.25)) < 0.04) col += line_color.rgb * 0.15;
		}
		// Flicker: a quick dip now and then, and rare full dropouts.
		float f = hash(floor(t * 20.0));
		if (f > 0.9) col *= 0.45;
		if (hash(floor(t * 4.0) + 3.0) > 0.94 && f > 0.5) col *= 0.08;
		ALBEDO = edge_fogged(col, world_pos, 0.0);
	}
}
