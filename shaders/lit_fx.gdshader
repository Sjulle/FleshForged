// Small effects lit like the world (Jacob: the blood was still bright red in the
// dark): blood drops, gore bits and blood splats. Unshaded; the light map and
// the haze (shaders/light.gdshaderinc) darken them away from any light. Things
// that glow by themselves (fire, sparks, flashes) keep their own materials.
// `billboard` = a particle quad facing the camera (colour from the particle);
// else a flat mesh with `splat_texture` (blood splats on the ground).
shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix;

#include "res://shaders/light.gdshaderinc"

uniform bool billboard = false;
uniform bool use_texture = false;
uniform sampler2D splat_texture : source_color, filter_linear;
uniform vec4 tint : source_color = vec4(1.0);

varying vec3 world_pos;

void vertex() {
	if (billboard) {
		// Same as the standard material's billboard: face the camera, keep the
		// particle's place (its size comes from the mesh).
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
		world_pos = MODEL_MATRIX[3].xyz;  // One light value per drop.
	} else {
		world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	}
}

void fragment() {
	vec4 col = tint;
	if (use_texture) {
		col *= texture(splat_texture, UV);
	} else {
		col *= COLOR;
		if (billboard) {
			// A round drop, soft edged, a little lighter toward the top left (wet).
			vec2 d = UV * 2.0 - 1.0;
			float r = length(d);
			col.a *= 1.0 - smoothstep(0.7, 1.0, r);
			col.rgb *= 0.8 + 0.45 * clamp(-(d.x + d.y) * 0.5 + 0.3, 0.0, 1.0) * (1.0 - r);
		}
	}
	if (col.a < 0.01) {
		discard;
	}
	vec3 c = col.rgb * light_at(world_pos, 0.0);
	ALBEDO = fogged(c, world_pos, 0.0);
	ALPHA = col.a;
}
