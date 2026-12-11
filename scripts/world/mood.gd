class_name Mood
extends RefCounted
## The scene's darkness and light (Jacob: Scorn and SOMA live in the dark; light
## like other ARPGs, coming from the character, torches and other sources and
## lighting up the fog). All set together by a preset:
## - the dark: what's left where no light falls (`light_ambient`), a thin haze
##   of `fog_tint` filling the dark that lights cut through (`light_haze`), and a
##   fog at the far edge (`fog_range`, metres from the character) hiding where
##   the scenery stops. Same in every direction (no more fog stuck to the top of
##   the screen).
## - the light: every LightSource (the character's own, torches, fireballs) is
##   drawn into the light map (LightMap) that the world shaders read
##   (`shaders/light.gdshaderinc`). `light` scales the character's light radius.
## - a screen filter (`shaders/mood_filter.gdshader`): a mild vignette, less
##   saturation, deeper blacks, cold shadows / warm lights, a little grain.
## Debug key 7 cycles the presets.

enum Preset { OFF, MOODY, DARK }

const PRESETS := {
	Preset.OFF: {
		"ambient": 1.0, "haze": 0.0, "fog": Color(0.24, 0.2, 0.15), "fog_range": Vector2(200, 300), "light": 1.0,
		"sky_top": Color(0.1, 0.08, 0.06), "sky_horizon": Color(0.24, 0.2, 0.15),
		"filter": 0.0, "vignette": 0.0, "top": 0.0, "saturation": 1.0, "black": 0.0, "grain": 0.0,
	},
	Preset.MOODY: {
		"ambient": 0.22, "haze": 0.45, "fog": Color(0.075, 0.06, 0.05), "fog_range": Vector2(30, 44), "light": 1.0,
		"sky_top": Color(0.02, 0.017, 0.015), "sky_horizon": Color(0.075, 0.06, 0.05),
		"filter": 1.0, "vignette": 0.3, "top": 0.0, "saturation": 0.8, "black": 0.04, "grain": 0.035,
	},
	Preset.DARK: {
		"ambient": 0.1, "haze": 0.6, "fog": Color(0.03, 0.025, 0.022), "fog_range": Vector2(26, 38), "light": 0.8,
		"sky_top": Color(0.01, 0.008, 0.008), "sky_horizon": Color(0.03, 0.025, 0.022),
		"filter": 1.0, "vignette": 0.45, "top": 0.0, "saturation": 0.7, "black": 0.06, "grain": 0.05,
	},
}

static var current: Preset = Preset.MOODY
static var _p: Dictionary = PRESETS[Preset.MOODY]
## Where the character is (World sets it every frame): the light map, the edge
## fog and the heartbeat wave are measured from here.
static var focus := Vector3.ZERO


## Moves everything measured from the character to `at`.
static func set_focus(at: Vector3) -> void:
	focus = at
	RenderingServer.global_shader_parameter_set("light_center", at + Vector3(0, 0, -1.5))


## How much the preset scales the character's light radius.
static func light_scale() -> float:
	return _p.light


## Sets everything for `preset`. `environment` = the world's (sky colours);
## `filter` = the screen filter's material.
static func apply(preset: Preset, environment: Environment, filter: ShaderMaterial) -> void:
	current = preset
	_p = PRESETS[preset]
	RenderingServer.global_shader_parameter_set("light_ambient", _p.ambient)
	RenderingServer.global_shader_parameter_set("light_haze", _p.haze)
	RenderingServer.global_shader_parameter_set("fog_range", _p.fog_range)
	RenderingServer.global_shader_parameter_set("fog_tint", _p.fog)
	if environment != null and environment.sky != null:
		var sky := environment.sky.sky_material as ProceduralSkyMaterial
		if sky != null:
			sky.sky_top_color = _p.sky_top
			sky.sky_horizon_color = _p.sky_horizon
			sky.ground_horizon_color = _p.sky_horizon
			sky.ground_bottom_color = _p.sky_top
	if filter != null:
		filter.set_shader_parameter("strength", _p.filter)
		for key in ["vignette", "top", "saturation", "black", "grain"]:
			filter.set_shader_parameter(key, _p[key])


## The light falling on a point (all LightSources added up, unbanded, 0..1 per
## channel): the same as the light map, for things the shaders don't draw.
static func light_raw(world_pos: Vector3) -> Color:
	var c := Color(0, 0, 0, 1)
	for light in LightSource.all:
		var f := light.falloff(world_pos)
		if f > 0.0:
			var lc := light.current_color()
			c.r += lc.r * f
			c.g += lc.g * f
			c.b += lc.b * f
	return Color(minf(c.r, 1.0), minf(c.g, 1.0), minf(c.b, 1.0), 1.0)


## The tint for a sprite standing at `world_pos`: lit like the ground, sinking
## into the haze in the dark and into the fog at the far edge.
static func sprite_tint(world_pos: Vector3) -> Color:
	var l := light_raw(world_pos)
	var a: float = _p.ambient
	var lit := Color(a + (1.0 - a) * l.r, a + (1.0 - a) * l.g, a + (1.0 - a) * l.b, 1.0)
	var brightest := maxf(l.r, maxf(l.g, l.b))
	var fog := maxf(_p.haze * (1.0 - brightest), smoothstep(_p.fog_range.x, _p.fog_range.y,
			Vector2(world_pos.x - focus.x, world_pos.z - focus.z).length()))
	var k := 1.0 - 0.8 * fog
	return Color(lit.r * k, lit.g * k, lit.b * k, 1.0)
