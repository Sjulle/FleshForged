// Shared lighting (Jacob: light like other ARPGs, coming from the character and
// from torches and other light sources, lighting up the fog). The world is dark
// (`light_ambient` is what's left); light comes only from the light map, a small
// top-down texture round the character that every light source (LightSource) is
// drawn into as a soft coloured circle (scripts/world/light_map.gd). A thin haze
// (`light_haze`, the colour `fog_tint`) fills the dark and the lights cut through
// it; a fog at the far edge (`fog_range`, metres from the character) hides where
// the scenery stops. Smooth (the game left pixel art); `dith` is kept in the
// signatures but no longer used.

global uniform sampler2D light_map : filter_linear;
// xy = world x/z of the map's corner, z = its size in metres.
global uniform vec4 light_map_rect;
global uniform float light_ambient;
global uniform float light_haze;
global uniform vec2 fog_range;
// Mood.set_focus: 1.5 m ahead (-z) of the character.
global uniform vec3 light_center;
global uniform vec4 fog_tint : source_color;
// Quality (Phase 5): 1 = full detail, 0 = the finest noise layers off (Low).
global uniform float detail_level;

// The light falling on a point (0..1 per channel, unbanded).
vec3 light_raw(vec3 wp) {
	vec2 uv = (wp.xz - light_map_rect.xy) / light_map_rect.z;
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) {
		return vec3(0.0);
	}
	return texture(light_map, uv).rgb;
}

// How lit a point is: a colour to multiply by.
vec3 light_at(vec3 wp, float dith) {
	vec3 l = vec3(light_ambient) + (1.0 - light_ambient) * light_raw(wp);
	return clamp(l, vec3(light_ambient), vec3(1.0));
}

// (Names in these helpers are prefixed `p_`/`s_`: shaders that include this
// file have uniforms like `shine` and `light`, and clashes are errors.)

float light_lum(vec3 p_wp) {
	vec3 s_l = light_raw(p_wp);
	return max(s_l.r, max(s_l.g, s_l.b));
}

// Where the light at a point comes from (a unit vector toward it), worked out
// from the light map: light comes from where it is brighter. Right under a lamp
// it comes from straight above; off to the side it slants in low.
vec3 light_dir_at(vec3 p_wp) {
	const float S_STEP = 0.5;
	float s_gx = light_lum(p_wp + vec3(S_STEP, 0.0, 0.0)) - light_lum(p_wp - vec3(S_STEP, 0.0, 0.0));
	float s_gz = light_lum(p_wp + vec3(0.0, 0.0, S_STEP)) - light_lum(p_wp - vec3(0.0, 0.0, S_STEP));
	vec2 s_g = vec2(s_gx, s_gz) / (2.0 * S_STEP) / (light_lum(p_wp) + 0.04);
	return normalize(vec3(s_g.x * 1.6, 1.0, s_g.y * 1.6));
}

// A bumped normal from a height (metres) computed in the fragment, using
// screen-space derivatives (cheap: no extra height samples). `p_n` is the
// surface's world normal.
vec3 bump_normal(vec3 p_n, vec3 p_wp, float p_h) {
	vec3 s_dpdx = dFdx(p_wp);
	vec3 s_dpdy = dFdy(p_wp);
	float s_dhx = dFdx(p_h);
	float s_dhy = dFdy(p_h);
	vec3 s_r1 = cross(s_dpdy, p_n);
	vec3 s_r2 = cross(p_n, s_dpdx);
	float s_det = dot(s_dpdx, s_r1);
	vec3 s_grad = sign(s_det) * (s_dhx * s_r1 + s_dhy * s_r2);
	return normalize(abs(s_det) * p_n - s_grad);
}

// How much fine detail of `p_freq` (cycles per metre) can show at this pixel:
// 1 when it's well resolved, fading to 0 before it would alias (break into a
// maze). Multiply a detail's strength by it.
float detail_fade(vec3 p_wp, float p_freq) {
	float s_px = max(length(dFdx(p_wp)), length(dFdy(p_wp)));  // Metres per screen pixel.
	return (1.0 - smoothstep(0.15, 0.35, s_px * p_freq)) * step(0.5, detail_level);
}

// Full shading (Phase 2): `p_albedo` lit by the light map from its direction,
// with the surface normal `p_n` (bumps catch the light on one side), a fill
// from above in the dark, and a shine: `p_gloss` = shininess (8 dull .. 120
// wet), `p_shine` = its strength (0 = matte). The haze and fog are applied
// after (fogged()). `p_view`: unit vector from the point to the camera
// (normalize(CAMERA_POSITION_WORLD - wp) in the fragment).
vec3 shade(vec3 p_albedo, vec3 p_n, vec3 p_wp, vec3 p_view, float p_gloss, float p_shine) {
	vec3 s_l = light_raw(p_wp);
	vec3 s_ld = light_dir_at(p_wp);
	// Relative to a flat floor, so flat ground keeps its old brightness.
	float s_flat = max(s_ld.y, 0.3);
	float s_d = clamp(dot(p_n, s_ld), 0.0, 1.0) / s_flat;
	vec3 s_lit = vec3(light_ambient) * (0.75 + 0.25 * p_n.y) + (1.0 - light_ambient) * s_l * mix(1.0, s_d, 0.85);
	// Where the normal changes fast between pixels (fine bumps, far away) the
	// shine is broadened, so it doesn't break into sparkles.
	vec3 s_dn = fwidth(p_n);
	float s_gloss = p_gloss / (1.0 + p_gloss * dot(s_dn, s_dn) * 3.0);
	vec3 s_h = normalize(s_ld + p_view);
	float s_s = pow(max(dot(p_n, s_h), 0.0), s_gloss) * p_shine * (s_gloss + 8.0) / 40.0;
	return p_albedo * min(s_lit, vec3(1.1)) + s_l * s_s;
}

float edge_fog(vec3 wp) {
	vec2 me = light_center.xz + vec2(0.0, 1.5);
	return smoothstep(fog_range.x, fog_range.y, length(wp.xz - me));
}

// The haze in the dark (lights cut through it) and the far edge fog.
vec3 fogged(vec3 col, vec3 wp, float dith) {
	vec3 l = light_raw(wp);
	float lit = max(l.r, max(l.g, l.b));
	float fog = max(light_haze * (1.0 - lit), edge_fog(wp));
	fog = clamp(fog, 0.0, 1.0);
	return mix(col, fog_tint.rgb, fog);
}

// Only the far edge fog (things that glow by themselves).
vec3 edge_fogged(vec3 col, vec3 wp, float dith) {
	float fog = clamp(edge_fog(wp), 0.0, 1.0);
	return mix(col, fog_tint.rgb, fog);
}
