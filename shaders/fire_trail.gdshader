// The fireball's fire trail (Trail3D, Godot 4.8; FireballProjectile): a
// ribbon turned to the camera (the billboard code from the Trail3D docs),
// glowing (added), its colour from the trail's gradient (white-hot at the
// ball, orange, deep red, dark at the end), with flame noise streaming back
// along it so it licks and breaks up like fire, and thin cyan edges (Jacob's
// fire with cyan edges). UV.x runs along the trail, UV.y across.
shader_type spatial;
render_mode blend_add, depth_draw_never, unshaded, skip_vertex_transform, cull_disabled;

uniform float flow = 6.0;        // How fast the flames stream back.
uniform float edge = 0.6;        // Strength of the cyan edges.
uniform float head_is_uv0 = 1.0; // 1: UV.x = 0 at the ball.

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void vertex() {
	// Billboarding code for trails (Trail3D docs).
	// CUSTOM0 contains the tangent of the trail and the width.
	if (dot(CUSTOM0.xyz, CUSTOM0.xyz) > 0.0) {
		vec3 p = (inverse(MODELVIEW_MATRIX) * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
		p = VERTEX - p;
		vec3 t = CUSTOM0.xyz;
		vec3 binormal = normalize(cross(p, t));
		vec3 normal = normalize(cross(t, binormal));
		vec3 tangent = normalize(cross(binormal, normal));
		VERTEX += CUSTOM0.w * binormal;
		NORMAL = normal;
		TANGENT = tangent;
		BINORMAL = binormal;
	}
}

void fragment() {
	float along = mix(1.0 - UV.x, UV.x, head_is_uv0);  // 0 at the ball .. 1 at the end.
	float across = abs(UV.y - 0.5) * 2.0;              // 0 middle .. 1 edge.
	// Flames: two layers of noise streaming back, the edge eaten more toward the end.
	vec2 q = vec2(along * 5.0 - TIME * flow, UV.y * 3.0);
	float n = noise(q) * 0.65 + noise(q * 2.3 + 7.0) * 0.35;
	float body = smoothstep(1.0, 0.25 + 0.5 * along, across + (n - 0.5) * (0.5 + along));
	body *= smoothstep(1.0, 0.75, along);
	vec3 col = COLOR.rgb * body * (0.75 + 0.6 * n);
	// Thin cyan edges, strongest near the ball.
	float rim = smoothstep(0.55, 0.8, across) * smoothstep(1.0, 0.85, across);
	col += vec3(0.25, 0.85, 1.0) * rim * edge * (1.0 - along) * (0.6 + 0.4 * n);
	ALBEDO = col * COLOR.a;
	ALPHA = 1.0;
}
