shader_type spatial;
render_mode unshaded;

// The ground never moves. `offset` (metres marched, set by World) slides the
// pattern toward the camera so the character looks like it walks forward.
uniform float offset = 0.0;
uniform float tile_length = 2.0;
uniform float path_half_width = 30.0;
uniform vec4 path_color : source_color = vec4(0.30, 0.12, 0.11, 1.0);
uniform vec4 path_dark : source_color = vec4(0.22, 0.08, 0.08, 1.0);
uniform vec4 side_color : source_color = vec4(0.10, 0.04, 0.05, 1.0);
uniform vec4 fog_color : source_color = vec4(0.20, 0.07, 0.07, 1.0);
uniform float fog_start = 25.0;
uniform float fog_end = 75.0;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Pattern coordinate along the road; subtracting the offset moves it toward +z (the camera).
	float along = (world_pos.z - offset) / tile_length;
	float stripe = step(0.5, fract(along));
	vec3 path = mix(path_color.rgb, path_dark.rgb, stripe);

	// Soft edge between the path and the dark ground beside it.
	float edge = smoothstep(path_half_width, path_half_width + 0.6, abs(world_pos.x));
	vec3 col = mix(path, side_color.rgb, edge);

	// Simple distance fade into the horizon colour.
	float dist = -world_pos.z;
	float fog = smoothstep(fog_start, fog_end, dist);
	ALBEDO = mix(col, fog_color.rgb, fog);
}
