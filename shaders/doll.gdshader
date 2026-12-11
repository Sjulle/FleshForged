shader_type spatial;
render_mode unshaded, cull_back;

// The 3D character (Doll3D), drawn into the doll's viewport. High fidelity
// (Phase 2): smooth light from the screen's upper left through the part's
// tones, fine pores and grime with bumps, a soft sheen on skin, wet shine on
// blood and open cuts. The light is fixed in the doll's world (it has its own,
// without the light map), so turning the body changes its shading the right way.
//
// Wear (Jacob: dirty, battered, bony), in each part's own space so it moves
// with the part (`seed` varies it per part): grime that gets heavier toward the
// feet, smudges, bruises, spots of dried blood, an optional stitched scar or a
// fresh cut, and bandage wraps (`stripes`).

uniform vec4 light_color : source_color = vec4(0.93, 0.81, 0.73, 1.0);
uniform vec4 mid_color : source_color = vec4(0.86, 0.71, 0.63, 1.0);
uniform vec4 dark_color : source_color = vec4(0.62, 0.46, 0.41, 1.0);
// Toward the light (doll world): left, up, toward the camera.
uniform vec3 light_dir = vec3(-0.55, 0.65, 0.5);

// 0 = clean (metal, wood), 1 = full wear.
uniform float wear = 0.0;
uniform float seed = 0.0;
uniform vec4 dirt_color : source_color = vec4(0.30, 0.22, 0.16, 1.0);
uniform vec4 bruise_color : source_color = vec4(0.45, 0.30, 0.40, 1.0);
uniform vec4 blood_color : source_color = vec4(0.40, 0.07, 0.07, 1.0);
uniform vec4 scar_color : source_color = vec4(0.80, 0.48, 0.45, 1.0);
uniform vec4 stitch_color : source_color = vec4(0.22, 0.09, 0.09, 1.0);
// Grime: full below this height (doll world, metres), none above the second.
uniform vec2 grime_height = vec2(0.15, 0.75);
// A scar along the part (local y from x to y; z = 1 for a stitched scar, 2 for
// an open cut with blood; w = which way round the part it sits, radians).
uniform vec4 scar = vec4(0.0, 0.0, 0.0, 0.0);
// > 0: bandage wraps, this many per metre.
uniform float stripes = 0.0;

varying vec3 world_normal;
varying vec3 world_pos;
varying vec3 local_pos;

void vertex() {
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	local_pos = VERTEX;
}

float hash31(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float vnoise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	vec3 u = f * f * (3.0 - 2.0 * f);
	float a = mix(mix(hash31(i), hash31(i + vec3(1, 0, 0)), u.x), mix(hash31(i + vec3(0, 1, 0)), hash31(i + vec3(1, 1, 0)), u.x), u.y);
	float b = mix(mix(hash31(i + vec3(0, 0, 1)), hash31(i + vec3(1, 0, 1)), u.x), mix(hash31(i + vec3(0, 1, 1)), hash31(i + vec3(1, 1, 1)), u.x), u.y);
	return mix(a, b, u.z);
}

// A bumped normal from a height (metres) via screen-space derivatives.
vec3 bumped(vec3 n, vec3 wp, float h) {
	vec3 dpdx = dFdx(wp);
	vec3 dpdy = dFdy(wp);
	vec3 r1 = cross(dpdy, n);
	vec3 r2 = cross(n, dpdx);
	float det = dot(dpdx, r1);
	vec3 grad = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
	return normalize(abs(det) * n - grad);
}

void fragment() {
	vec3 n = normalize(world_normal);
	vec3 base = mid_color.rgb;
	float h = 0.0;
	float gloss = 18.0;  // Skin: a soft sheen.
	float shine = wear > 0.0 ? 0.12 : 0.35;  // Clean parts (metal, wood) shine more.
	float px = max(length(dFdx(world_pos)), length(dFdy(world_pos)));  // Metres per pixel.
	float fine = 1.0 - smoothstep(0.15, 0.35, px * 60.0);

	if (stripes > 0.0) {
		// Bandage: the wraps' edges as dark grooves, slanting round the limb.
		float a = atan(local_pos.x, local_pos.z);
		float wrap = fract(local_pos.y * stripes + a * 0.08);
		float groove = 1.0 - smoothstep(0.12, 0.24, wrap);
		base = mix(base, dark_color.rgb, groove);
		h -= groove * 0.004;
		shine = 0.04;
	}

	if (wear > 0.0) {
		vec3 q = local_pos + vec3(seed * 1.7, seed * 3.1, seed * 2.3);
		// Pores and fine skin texture.
		float pore = vnoise3(q * 60.0);
		h += pore * 0.0015 * fine;
		base *= 1.0 + (pore - 0.5) * 0.12 * fine;
		// Grime, heavier toward the feet, blotchy and a little crusted.
		float low = 1.0 - smoothstep(grime_height.x, grime_height.y, world_pos.y);
		float g = vnoise3(q * 14.0) * 0.6 + vnoise3(q * 40.0) * 0.4;
		float grime = (1.0 - smoothstep(low * 0.95 - 0.06, low * 0.95 + 0.04, g)) * 0.75;
		// Smudges anywhere.
		grime = max(grime, smoothstep(0.7, 0.78, vnoise3(q * 9.0 + 7.0)) * 0.55);
		base = mix(base, dirt_color.rgb, grime);
		h += grime * 0.002;
		shine *= 1.0 - grime * 0.8;
		// Bruises.
		base = mix(base, bruise_color.rgb, smoothstep(0.72, 0.8, vnoise3(q * 6.0 + 21.0)) * 0.7);
		// Spots of dried blood (a little glossy).
		float spot = smoothstep(0.86, 0.9, vnoise3(q * 22.0 + 40.0));
		base = mix(base, blood_color.rgb, spot);
		gloss = mix(gloss, 40.0, spot);
		shine = mix(shine, 0.3, spot);
	}

	if (scar.z > 0.0 && local_pos.y > scar.x && local_pos.y < scar.y) {
		// A line round the part at angle scar.w, running along it.
		float a = atan(local_pos.x, local_pos.z);
		float off = abs(mod(a - scar.w + 3.14159, 6.28318) - 3.14159);
		if (scar.z < 1.5) {
			float s = 1.0 - smoothstep(0.26, 0.34, off);
			base = mix(base, scar_color.rgb, s);
			h += s * 0.002;  // A raised scar.
			float stitch = (1.0 - smoothstep(0.3, 0.4, fract(local_pos.y * 30.0))) * (1.0 - smoothstep(0.4, 0.5, off));
			base = mix(base, stitch_color.rgb, stitch);
		} else {
			// An open cut: dark in the middle, wet blood round it.
			float cut = 1.0 - smoothstep(0.26, 0.34, off);
			vec3 cc = mix(blood_color.rgb, vec3(0.25, 0.03, 0.04), 1.0 - smoothstep(0.12, 0.18, off));
			float smear = (1.0 - smoothstep(0.6, 0.75, off)) * smoothstep(0.4, 0.5, vnoise3(local_pos * 30.0));
			base = mix(base, blood_color.rgb, smear);
			base = mix(base, cc, cut);
			h -= cut * 0.003;
			float wet = max(cut, smear);
			gloss = mix(gloss, 90.0, wet);
			shine = mix(shine, 1.0, wet);
		}
	}

	// Light: fixed in the doll's world (its picture goes on a billboard), smooth,
	// with the skin tones from dark to light, and a shine on wet or clean parts.
	n = bumped(n, world_pos, h);
	vec3 l = normalize(light_dir);
	float d = dot(n, l);
	float tone = smoothstep(-0.35, 0.8, d);
	vec3 lit = mix(dark_color.rgb, light_color.rgb, tone) / max(mid_color.rgb, vec3(0.05));
	vec3 c = base * lit;
	vec3 view = normalize(CAMERA_POSITION_WORLD - world_pos);
	float spec = pow(max(dot(n, normalize(l + view)), 0.0), gloss) * shine * (gloss + 8.0) / 40.0;
	ALBEDO = c + vec3(1.0, 0.92, 0.85) * spec;
}
