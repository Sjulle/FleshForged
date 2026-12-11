shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

// Drifting ash flakes (AshField's MultiMesh): tiny soft flakes facing the
// camera, tinted per flake (instance colour; alpha > 0.9 marks a glowing ember),
// brighter in the character's light, fading into the dark fog.

#include "res://shaders/light.gdshaderinc"

uniform float fog_start = 22.0;
uniform float fog_end = 70.0;

varying vec3 world_pos;
varying vec4 tint;

void vertex() {
	world_pos = MODEL_MATRIX[3].xyz;
	tint = COLOR;
	// Billboard: keep the flake's position, face the camera.
	float s = length(MODEL_MATRIX[0].xyz);  // Keep the flake's own size.
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2] * s, MODEL_MATRIX[3]);
}

void fragment() {
	bool ember = tint.a > 0.9;
	vec3 col = ember ? tint.rgb : tint.rgb * light_at(world_pos, 0.0);
	ALBEDO = ember ? edge_fogged(col, world_pos, 0.0) : fogged(col, world_pos, 0.0);
	ALPHA = 1.0 - smoothstep(0.5, 1.0, length(UV * 2.0 - 1.0));  // Round, soft edged.
	if (ALPHA < 0.01) {
		discard;
	}
}
