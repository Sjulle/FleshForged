shader_type spatial;
// The rune the Archivist draws in the air before Frost Bloom (FrostBloomFx):
// a billboard. The texture holds the glow in red and how far along the
// strokes each pixel is in green, so the rune is drawn stroke by stroke as
// `progress` goes 0 -> 1 (a bright pen tip at the front), then flares and fades.
render_mode unshaded, cull_disabled, depth_draw_never, blend_add, shadows_disabled;

uniform sampler2D rune : filter_linear;
uniform float progress = 0.0;
uniform float flare = 0.0;
uniform float fade = 1.0;
uniform vec3 color : source_color = vec3(0.45, 0.85, 1.0);
uniform vec3 hot : source_color = vec3(0.85, 0.98, 1.0);

void vertex() {
	// Face the camera.
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
			vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0), vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
}

void fragment() {
	vec4 s = texture(rune, UV);
	float drawn = smoothstep(progress + 0.02, progress - 0.02, s.g);
	float tip = smoothstep(0.06, 0.0, abs(s.g - progress)) * step(progress, 0.99);
	float glow = s.r * (drawn * (1.6 + flare * 2.5) + tip * 1.8);
	ALBEDO = mix(color, hot, clamp(s.r * s.r + flare * 0.6 + tip, 0.0, 1.0)) * glow * fade;
}
