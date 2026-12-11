class_name UiLight
extends Control
## The light of one UI screen (Jacob: the UI lit, more alive, but subtle).
## Up to 4 point lights (a lamp, a torch, candles), each flickering on its
## own and drifting or swinging a little, in this control's local pixels.
## It drives:
## - `lit`, one shared ShaderMaterial (shaders/ui_lit.gdshader) for painted
##   pieces with normals (BoneFrame bones, the skill menu's skull); their
##   normals are set per piece, so `lit_for(normals)` hands out copies that
##   all get the same light each frame;
## - optionally a shade over a rect (`shade_over`): the light pools multiplied
##   over what is under it, dark in between (shaders/ui_shade.gdshader);
## - flashes (`flash`): a short burst of light at a point (a node taken).
## Also makes the drifting dust in the light (`add_dust`).
## Full rect, never catches taps; add it to the screen before what it lights.

const MAX_LIGHTS := 4

## [{pos, z, color, energy, flicker, drift, swing, phase}]
var lights: Array[Dictionary] = []
var ambient := 0.78
var reach := 340.0
## Each light now: local x, y, height, energy (after flicker; set each frame).
var current: Array[Vector4] = []

var _materials: Array[ShaderMaterial] = []
var _shade: ColorRect
var _shade_mat: ShaderMaterial
var _time := 0.0
var _flash_at := Vector2.ZERO
var _flash_color := Color.WHITE
var _flash := 0.0
var _flicker: Array[float] = []
var _flicker_target: Array[float] = []
var _flicker_wait: Array[float] = []


func _init() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE


## Adds a light at `pos` (local px), `z` px above the screen. `flicker` 0..1
## (a candle ~0.5, a lamp ~0.15); `drift` px it wanders; `swing` px it swings
## side to side (a hanging lamp). Returns its index.
func add_light(pos: Vector2, color: Color, energy: float, z: float = 220.0, flicker: float = 0.2,
		drift: float = 0.0, swing: float = 0.0) -> int:
	lights.append({pos = pos, z = z, color = color, energy = energy, flicker = flicker,
			drift = drift, swing = swing, phase = randf() * 100.0})
	_flicker.append(1.0)
	_flicker_target.append(1.0)
	_flicker_wait.append(0.0)
	return lights.size() - 1


## A material for a painted piece with these normals, lit by this rig.
func lit_for(normals: Texture2D) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/ui_lit.gdshader")
	mat.set_shader_parameter(&"normals", normals)
	_materials.append(mat)
	return mat


## A shade over `target` (added as its last child, full rect): the light pools
## on it, darker between them. `darkest`: light left far from every light.
func shade_over(target: Control, darkest: float = 0.62) -> ColorRect:
	_shade = ColorRect.new()
	_shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_shade.mouse_filter = MOUSE_FILTER_IGNORE
	_shade_mat = ShaderMaterial.new()
	_shade_mat.shader = preload("res://shaders/ui_shade.gdshader")
	_shade_mat.set_shader_parameter(&"darkest", darkest)
	_shade.material = _shade_mat
	target.add_child(_shade)
	return _shade


## The flash now: global x, y, strength, and its colour.
func flash_state() -> Array:
	return [Vector3(_flash_at.x, _flash_at.y, _flash), _flash_color]


## A short burst of light at a global point (fades in ~0.5 s).
func flash(at: Vector2, color: Color, strength: float = 1.0) -> void:
	_flash_at = at
	_flash_color = color
	_flash = strength


## Dust drifting slowly in the light over `target` (tiny, faint, few).
func add_dust(target: Control, amount: int = 16) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.texture = FX.soft_dot_texture()
	p.amount = amount
	p.lifetime = 9.0
	p.preprocess = 9.0
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.direction = Vector2(0.3, -1)
	p.spread = 180.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 7.0
	p.gravity = Vector2(0, 1.5)
	p.scale_amount_min = 0.012
	p.scale_amount_max = 0.03
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.85, 0.6, 0.0))
	ramp.add_point(0.3, Color(1.0, 0.85, 0.6, 0.35))
	ramp.add_point(0.7, Color(1.0, 0.85, 0.6, 0.3))
	ramp.set_color(ramp.get_point_count() - 1, Color(1.0, 0.85, 0.6, 0.0))
	p.color_ramp = ramp
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	p.material = add
	target.add_child(p)
	var place := func() -> void:
		p.position = target.size * 0.5
		p.emission_rect_extents = target.size * 0.5
	target.resized.connect(place)
	place.call_deferred()
	return p


## Where light `i` is now (local px), with its drift and swing.
func light_pos(i: int) -> Vector2:
	var l := lights[i]
	var t: float = _time + l.phase
	var at: Vector2 = l.pos
	at += Vector2(sin(t * 0.21) + 0.5 * sin(t * 0.53), cos(t * 0.17) + 0.4 * sin(t * 0.61)) * l.drift * 0.7
	at.x += sin(t * 0.9) * l.swing
	return at


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_time += delta
	_flash = maxf(0.0, _flash - delta * 2.2)
	var positions: Array[Vector4] = []
	var colors: Array[Vector3] = []
	var to_global := get_global_transform()
	current.clear()
	for i in mini(lights.size(), MAX_LIGHTS):
		var l := lights[i]
		# Flicker: hops to a new level now and then, eases there; a rare dip.
		_flicker_wait[i] -= delta
		if _flicker_wait[i] <= 0.0:
			_flicker_wait[i] = randf_range(0.05, 0.22)
			var f: float = l.flicker
			_flicker_target[i] = randf_range(1.0 - 0.25 * f, 1.0 + 0.15 * f) if randf() < 0.93 else 1.0 - 0.6 * f
		_flicker[i] = lerpf(_flicker[i], _flicker_target[i], minf(delta * 14.0, 1.0))
		var at := light_pos(i)
		var g := to_global * at
		var energy: float = l.energy * _flicker[i]
		current.append(Vector4(at.x, at.y, l.z, energy))
		positions.append(Vector4(g.x, g.y, l.z, energy))
		var c: Color = l.color
		colors.append(Vector3(c.r, c.g, c.b))
	for mat in _materials:
		mat.set_shader_parameter(&"light_count", positions.size())
		mat.set_shader_parameter(&"lights", positions)
		mat.set_shader_parameter(&"light_colors", colors)
		mat.set_shader_parameter(&"light_reach", reach)
		mat.set_shader_parameter(&"ambient", ambient)
		mat.set_shader_parameter(&"glow_pos", _flash_at)
		mat.set_shader_parameter(&"glow_reach", 220.0)
		mat.set_shader_parameter(&"glow_color", Vector3(_flash_color.r, _flash_color.g, _flash_color.b))
		mat.set_shader_parameter(&"glow_energy", _flash * 1.5)
	if _shade_mat != null and _shade.is_visible_in_tree():
		# The shade works in its own pixels.
		var into := _shade.get_global_transform().affine_inverse()
		var shade_lights: Array[Vector4] = []
		for i in positions.size():
			var p := into * Vector2(positions[i].x, positions[i].y)
			shade_lights.append(Vector4(p.x, p.y, positions[i].z, positions[i].w))
		var fp := into * _flash_at
		_shade_mat.set_shader_parameter(&"rect_size", _shade.size)
		_shade_mat.set_shader_parameter(&"light_count", shade_lights.size())
		_shade_mat.set_shader_parameter(&"lights", shade_lights)
		_shade_mat.set_shader_parameter(&"light_colors", colors)
		_shade_mat.set_shader_parameter(&"flash", Vector4(fp.x, fp.y, 0.0, _flash))
		_shade_mat.set_shader_parameter(&"flash_color", Vector3(_flash_color.r, _flash_color.g, _flash_color.b))
