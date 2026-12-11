shader_type spatial;
// Frost Bloom's icy spikes (FrostBloomFx): one MultiMesh per burst. Each spike
// shoots up out of the ground (a small overshoot), holds, then sinks back in.
// Glassy ice with a dark void core: dark where it faces you, bright cold
// edges and tips (the design doc: cold has a void theme, "space feels cold").
// INSTANCE_CUSTOM: x = delay (s, outer spikes later: the bloom opens), y = random.
render_mode cull_back;

uniform float t = 0.0;  // Seconds since the burst.
uniform float grow = 0.12;
uniform float hold = 0.45;
uniform float sink = 0.3;
uniform vec3 rim_color : source_color = vec3(0.45, 0.85, 1.0);
uniform vec3 body_color : source_color = vec3(0.22, 0.42, 0.6);
uniform vec3 core_color : source_color = vec3(0.01, 0.02, 0.06);

varying float h;
varying float rnd;

void vertex() {
	float lt = t - INSTANCE_CUSTOM.x;
	rnd = INSTANCE_CUSTOM.y;
	float up = smoothstep(0.0, grow, lt);
	float over = 0.15 * sin(clamp(lt / (grow * 1.8), 0.0, 1.0) * 3.14159);
	float down = smoothstep(grow + hold, grow + hold + sink, lt);
	float k = max((up + over) * (1.0 - down), 0.001);
	h = UV.y;
	VERTEX.y *= k;
	VERTEX.xz *= mix(0.5, 1.0, clamp(k, 0.0, 1.0));
}

void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fres = pow(1.0 - facing, 2.2);
	float flash = 1.6 * exp(-max(t, 0.0) * 9.0);
	// The facets: a little variation per face (UV.x) and per spike.
	float facet = 0.75 + 0.5 * fract(UV.x * 7.31 + rnd * 3.7);
	ALBEDO = mix(body_color * facet, core_color, facing * 0.85);
	ROUGHNESS = 0.12;
	SPECULAR = 0.9;
	EMISSION = rim_color * (fres * 1.5 + pow(h, 4.0) * 1.4 + flash) * facet;
}
