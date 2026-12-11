shader_type spatial;
render_mode unshaded, cull_front;

// Outline pass for Doll3D parts (inverted hull): the back faces pushed out
// along the normals, in a dark warm brown (like the old pixel art's outline).

uniform vec4 color : source_color = vec4(0.17, 0.07, 0.06, 1.0);
uniform float width = 0.03;

void vertex() {
	VERTEX += NORMAL * width;
}

void fragment() {
	ALBEDO = color.rgb;
}
