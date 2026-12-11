shader_type canvas_item;
// Painted UI pieces lit by moving light (Jacob: the UI affected by light, so
// it feels alive). The texture is UiPaint's painted picture (already lit
// softly from the top left); `normals` is its surface (RGB normal, A shine).
// Everything is in canvas pixels (the screen), so one material can light many
// pieces (UiLight) and pieces may be rotated (the normals turn with them):
// up to 4 point lights (torch, lamp, candles: x, y, height, energy), a glow
// from a point that lights the faces turned toward it (a globe's liquid) and
// a flash (hits).

uniform sampler2D normals : hint_normal, filter_linear;
uniform int light_count = 0;
uniform vec4 lights[4];          // x, y (canvas px), height (px), energy.
uniform vec3 light_colors[4];
uniform float light_reach = 300.0;  // Px where a light is down to half.
uniform vec2 glow_pos = vec2(-9999.0);
uniform vec3 glow_color = vec3(0.9, 0.08, 0.05);
uniform float glow_energy = 0.0;
uniform float glow_reach = 140.0;
uniform vec3 flash_color = vec3(1.0, 0.2, 0.15);
uniform float flash = 0.0;
uniform float ambient = 0.8;     // How much of the painted picture's own light stays.

varying vec2 world;
varying vec2 axis_x;  // The texture's x and y axes on the canvas.
varying vec2 axis_y;
varying vec4 tint;    // The modulate (fragment COLOR already has the texture in it).

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
	axis_x = normalize(MODEL_MATRIX[0].xy);
	axis_y = normalize(MODEL_MATRIX[1].xy);
	tint = COLOR;
}

void fragment() {
	vec4 base = texture(TEXTURE, UV);
	vec4 nm = texture(normals, UV);
	vec3 t = nm.rgb * 2.0 - 1.0;
	vec3 n = normalize(vec3(axis_x * t.x + axis_y * t.y, t.z));
	float shine = nm.a;
	vec3 view = vec3(0.0, 0.0, 1.0);
	vec3 light = vec3(0.0);
	vec3 spec_sum = vec3(0.0);
	for (int i = 0; i < 4; i++) {
		if (i >= light_count) {
			break;
		}
		vec3 to = vec3(lights[i].xy - world, lights[i].z);
		float dist = length(to);
		vec3 l = to / dist;
		float d = length(to.xy) / light_reach;
		float fall = lights[i].w / (1.0 + d * d);
		float diff = max(dot(n, l), 0.0);
		float spec = pow(max(dot(n, normalize(l + view)), 0.0), 24.0) * shine;
		light += light_colors[i] * fall * (diff + spec * 1.6);
		spec_sum += light_colors[i] * fall * spec;
	}
	// The glow: lights the faces turned toward it.
	vec3 to_glow = vec3(glow_pos - world, glow_reach * 0.15);
	float gd = length(to_glow.xy);
	vec3 gl = normalize(to_glow);
	float gfall = smoothstep(glow_reach, 0.0, gd);
	float gdiff = max(dot(n, gl), 0.0);
	float gspec = pow(max(dot(n, normalize(gl + view)), 0.0), 16.0) * shine;
	light += glow_color * glow_energy * gfall * (gdiff * 0.9 + gspec * 1.4);
	// Flashes (hits): over everything, strongest near the glow point.
	light += flash_color * flash * (0.35 + 0.65 * gfall) * (0.5 + 0.5 * gdiff);
	vec3 col = base.rgb * (ambient + light * 1.2) + spec_sum * 0.5;
	COLOR = vec4(col, base.a) * tint;
}
