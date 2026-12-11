class_name HudGlobe
extends Control
## A HUD globe (Jacob: life and mana globes at the bottom, like the ZSS dark
## fantasy kit's): the painted iron spike-crowned frame (GlobeArt) under a
## glass-and-liquid shader (shaders/globe.gdshader), the numbers on the glass,
## and something hanging off a spike, swaying: a corpse impaled on it (life),
## a cage with a skull on a chain (mana). LIFE also shows the force field (a
## bar round the glass's edge, its number above the life number).
## Frame and hanging piece are lit live (shaders/ui_lit.gdshader): the HUD's
## shared flickering torch, the globe's own glow, hit flashes.
## Juice: the shown level eases after the real one with a slosh; a hit leaves
## a sludge film on the glass that creeps down; flash, shake, pop, blood drops
## flung out, the hanging piece swings; the FF bar flares on hits and shatters
## when it runs out; mana marbles faster when spent; at low life the globe
## throbs on the heartbeat. Reads Player.life / mana / ff each frame.

enum Kind { LIFE, MANA }

const BONE := Color(0.93, 0.88, 0.75)
const FF_TEXT := Color(0.55, 0.95, 1.0)
## Numbers sit toward the inner side (the outer third of the globe is off screen).
const TEXT_SHIFT := 0.12

## The shared torchlight over the bottom of the screen, set by the HUD each frame:
## global position (x, y) and height (z), in pixels, and its energy.
static var torch := Vector3(360, 1000, 260)
static var torch_energy := 0.6

var kind := Kind.LIFE
var player: Player

var _mat: ShaderMaterial
var _value: Label
var _ff_label: Label
var _shown := 1.0      # Shown fill, eases after the real one.
var _stain := 1.0      # Top of the sticky film.
var _slosh := 0.0
var _slosh_v := 0.0
var _wave := 0.0
var _flash := 0.0
var _shake := 0.0
var _stir := 0.0
var _thrash := 0.0
var _ff_shown := 0.0
var _ff_flash := 0.0
var _ff_break := 0.0
var _last_text := ""
var _drops: CPUParticles2D
var _shards: CPUParticles2D
var _body: Control  # Everything that shakes and pops (the frame and the glass).
var _frame: TextureRect
var _hang: TextureRect  # The corpse (life) or the cage (mana), swaying.
var _swing := 0.0      # Its angle (radians) and speed.
var _swing_v := 0.0
var _twitch := 2.0     # Seconds to its next twitch.
var _light_flash := 0.0
var _light_flash_color := Color(1.0, 0.2, 0.15)


func _ready() -> void:
	var s := float(GlobeArt.SIZE)
	custom_minimum_size = Vector2(s, s)
	size = Vector2(s, s)
	mouse_filter = MOUSE_FILTER_IGNORE
	_body = Control.new()
	_body.size = size
	_body.pivot_offset = size * 0.5
	_body.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_body)
	_frame = _lit_rect(GlobeArt.frame(kind == Kind.MANA), Vector2(s, s))  # Painted at 2x, shown at SIZE.
	_body.add_child(_frame)
	var glass := ColorRect.new()
	glass.size = size
	glass.mouse_filter = MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://shaders/globe.gdshader")
	_mat.set_shader_parameter(&"mode", int(kind))
	_mat.set_shader_parameter(&"radius", GlobeArt.GLASS)
	_mat.set_shader_parameter(&"bezel", GlobeArt.BEZEL_OUT)
	glass.material = _mat
	_body.add_child(glass)
	# The hanging piece, in front of the glass (it hangs beside it).
	var hang_size := GlobeArt.CORPSE_SIZE if kind == Kind.LIFE else GlobeArt.CAGE_SIZE
	var hook := GlobeArt.CORPSE_HOOK if kind == Kind.LIFE else GlobeArt.CAGE_HOOK
	_hang = _lit_rect(GlobeArt.corpse() if kind == Kind.LIFE else GlobeArt.cage(), hang_size)
	_hang.pivot_offset = hook * hang_size
	_hang.position = GlobeArt.hang_point(kind == Kind.MANA) - _hang.pivot_offset
	_body.add_child(_hang)
	_value = _number(28, BONE)
	_value.position = Vector2(_text_x(), s * 0.56)
	_body.add_child(_value)
	if kind == Kind.LIFE:
		_ff_label = _number(20, FF_TEXT)
		_ff_label.position = Vector2(_text_x(), s * 0.43)
		_body.add_child(_ff_label)
	_drops = _particles(Color(0.45, 0.02, 0.03), 28, 6.0)
	_shards = _particles(Color(0.5, 1.0, 1.0), 22, 4.0)
	if player != null:
		player.hurt.connect(_on_hurt)
		player.mana_spent.connect(_on_mana_spent)
		_shown = _fraction()
		_stain = _shown
		_ff_shown = _ff_fraction()


func _process(delta: float) -> void:
	if player == null:
		return
	var target := _fraction()
	# Falls fast (with a slosh), rises slower (thick liquid).
	var rate := 9.0 if target < _shown else 3.0
	_shown = lerpf(_shown, target, 1.0 - exp(-rate * delta))
	_stain = maxf(_shown, _stain - 0.025 * delta)  # The sludge film creeps down.
	# The slosh: a damped spring back to level.
	_slosh_v += (-_slosh * 60.0 - _slosh_v * 5.0) * delta
	_slosh += _slosh_v * delta
	_wave = lerpf(_wave, 0.0, 1.0 - exp(-3.0 * delta))
	_flash = maxf(0.0, _flash - delta * 4.0)
	_stir = maxf(0.0, _stir - delta * 0.8)
	_thrash = maxf(0.0, _thrash - delta * 0.35)
	_ff_flash = maxf(0.0, _ff_flash - delta * 3.0)
	_ff_break = maxf(0.0, _ff_break - delta * 1.4)
	_ff_shown = lerpf(_ff_shown, _ff_fraction(), 1.0 - exp(-8.0 * delta))
	var low := clampf(1.0 - target / 0.35, 0.0, 1.0) if kind == Kind.LIFE else 0.0
	var beat := Heartbeat.pulse()
	_mat.set_shader_parameter(&"fill", _shown)
	_mat.set_shader_parameter(&"stain", _stain)
	_mat.set_shader_parameter(&"slosh", _slosh)
	_mat.set_shader_parameter(&"wave", _wave)
	_mat.set_shader_parameter(&"flash", _flash)
	_mat.set_shader_parameter(&"beat", beat)
	_mat.set_shader_parameter(&"low", low)
	_mat.set_shader_parameter(&"stir", _stir)
	_mat.set_shader_parameter(&"thrash", _thrash)
	_mat.set_shader_parameter(&"ff", _ff_shown)
	_mat.set_shader_parameter(&"ff_flash", _ff_flash)
	_mat.set_shader_parameter(&"ff_break", _ff_break)
	# Shake and the low-life throb.
	_shake = maxf(0.0, _shake - delta * 3.0)
	var k := _shake * _shake * 9.0
	_body.position = Vector2(randf_range(-k, k), randf_range(-k, k))
	var throb := 1.0 + low * beat * 0.045
	if _body.get_meta(&"popping", false) == false:
		_body.scale = Vector2(throb, throb)
	# Numbers (pop when they change).
	var text := ""
	if kind == Kind.LIFE:
		text = "%d / %d" % [ceili(player.life), roundi(player.stats.total(&"max_life"))]
		var max_ff := player.stats.total(&"max_ff")
		_ff_label.visible = max_ff > 0.0
		_ff_label.text = "%d" % ceili(player.ff)
	else:
		text = "%d / %d" % [floori(player.mana), roundi(player.stats.total(&"max_mana"))]
	if text != _last_text:
		if _last_text != "":
			_pop(_value, 1.25)
		_last_text = text
		_value.text = text
	_value.add_theme_color_override("font_color", BONE.lerp(Color(1.0, 0.35, 0.3), low * (0.5 + 0.5 * beat)))
	_sway(delta)
	_update_light(low, beat, delta)


func _fraction() -> float:
	var max_value := player.stats.total(&"max_life" if kind == Kind.LIFE else &"max_mana")
	var now := player.life if kind == Kind.LIFE else player.mana
	return clampf(now / maxf(max_value, 1.0), 0.0, 1.0)


func _ff_fraction() -> float:
	if kind != Kind.LIFE:
		return 0.0
	return clampf(player.ff / maxf(player.stats.total(&"max_ff"), 1.0), 0.0, 1.0)


func _on_hurt(life_lost: float, ff_lost: float, ff_broke: bool) -> void:
	if kind != Kind.LIFE:
		return
	var max_life := maxf(player.stats.total(&"max_life"), 1.0)
	if ff_lost > 0.0:
		_ff_flash = 1.0
		_shake = maxf(_shake, 0.35)
		_flash_light(Color(0.3, 0.7, 1.0), 0.8)
	if ff_broke:
		_ff_break = 1.0
		_burst(_shards, 22)
		_pop(_body, 1.1)
	if life_lost > 0.0:
		var hit := clampf(life_lost / max_life * 4.0, 0.25, 1.0)
		_stain = maxf(_stain, _shown + 0.12 * hit)  # Blood thrown up the glass.
		_slosh_v += randf_range(-1.0, 1.0) * 6.0 * hit + 3.0 * hit
		_wave = maxf(_wave, 0.03 * hit)
		_flash = 1.0
		_shake = maxf(_shake, 0.4 + 0.5 * hit)
		_thrash = 1.0  # The things in the blood thrash.
		_pop(_body, 1.0 + 0.1 * hit)
		_burst(_drops, int(8 + 20 * hit))
		_flash_light(Color(1.0, 0.18, 0.12), 0.6 + 0.6 * hit)
		_swing_v += randf_range(0.6, 1.0) * signf(randf() - 0.5) * 2.2 * hit


func _on_mana_spent(amount: float) -> void:
	if kind != Kind.MANA:
		return
	var max_mana := maxf(player.stats.total(&"max_mana"), 1.0)
	var k := clampf(amount / max_mana * 4.0, 0.25, 1.0)
	_stir = minf(1.0, _stir + 0.7 * k)
	_slosh_v += randf_range(-1.0, 1.0) * 4.0 * k
	_wave = maxf(_wave, 0.02 * k)
	_pop(_body, 1.0 + 0.06 * k)
	_flash_light(Color(0.25, 0.45, 1.0), 0.4 * k)
	_swing_v += randf_range(-1.0, 1.0) * 2.5 * k


## The Life Flask pours into the globe (HudFlask): the liquid churns and
## splashes, a few drops fly, the light flashes in the flask's colour.
## `strength` 0..1 (a splash per pour step).
func pour(color: Color, strength: float = 1.0) -> void:
	_slosh_v += randf_range(-1.0, 1.0) * 3.0 * strength + 2.0 * strength
	_wave = maxf(_wave, 0.025 * strength)
	_stir = minf(1.0, _stir + 0.5 * strength)
	_pop(_body, 1.0 + 0.05 * strength)
	_burst(_drops, int(4 + 8 * strength))
	_flash_light(color, 0.5 * strength)


func _burst(particles: CPUParticles2D, amount: int) -> void:
	particles.amount = maxi(amount, 1)
	particles.restart()
	particles.emitting = true


## One-shot spray from the glass: blood drops (life) or cyan shards / motes.
func _particles(color: Color, amount: int, size_px: float) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.one_shot = true
	p.emitting = false
	p.amount = amount
	p.lifetime = 0.9
	p.explosiveness = 0.95
	p.position = size * 0.5
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE_SURFACE
	p.emission_sphere_radius = GlobeArt.GLASS * GlobeArt.SIZE * 0.85
	p.direction = Vector2(0, -1)
	p.spread = 70.0
	p.initial_velocity_min = 120.0
	p.initial_velocity_max = 320.0
	p.gravity = Vector2(0, 900)
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1))
	curve.add_point(Vector2(1, 0.2))
	p.scale_amount_curve = curve
	var ramp := Gradient.new()
	ramp.set_color(0, color.lightened(0.25))
	ramp.set_color(1, Color(color, 0.0))
	p.color_ramp = ramp
	var dot := GradientTexture2D.new()  # A soft round drop, not a square.
	dot.width = 16
	dot.height = 16
	dot.fill = GradientTexture2D.FILL_RADIAL
	dot.fill_from = Vector2(0.5, 0.5)
	dot.fill_to = Vector2(1.0, 0.5)
	var fade := Gradient.new()
	fade.set_color(0, Color.WHITE)
	fade.set_color(1, Color(1, 1, 1, 0))
	fade.add_point(0.6, Color.WHITE)
	dot.gradient = fade
	p.texture = dot
	p.scale_amount_min = size_px * 0.4 / 16.0 * 2.0
	p.scale_amount_max = size_px / 16.0 * 2.0
	add_child(p)
	return p


func _number(font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.size = Vector2(GlobeArt.SIZE, font_size + 8)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", UiFonts.header())
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0.02, 0.0, 0.0))
	label.add_theme_constant_override("outline_size", 8)
	label.pivot_offset = label.size * 0.5
	label.mouse_filter = MOUSE_FILTER_IGNORE
	return label


func _pop(control: Control, to: float) -> void:
	control.set_meta(&"popping", true)
	var tween := control.create_tween()
	tween.tween_property(control, "scale", Vector2(to, to), 0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(control, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func() -> void: control.set_meta(&"popping", false))


func _text_x() -> float:
	return GlobeArt.SIZE * TEXT_SHIFT * (1.0 if kind == Kind.LIFE else -1.0)


## A painted piece drawn with moving light ([colour, normals] from GlobeArt).
func _lit_rect(art: Array, rect_size: Vector2) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = art[0]
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.size = rect_size
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	rect.mouse_filter = MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/ui_lit.gdshader")
	mat.set_shader_parameter(&"normals", art[1])
	rect.material = mat
	return rect


## The hanging piece: a heavy pendulum. The corpse barely sways on its spike
## and twitches now and then; the cage swings on its chain. Hits swing them.
func _sway(delta: float) -> void:
	var life := kind == Kind.LIFE
	var stiff := 14.0 if life else 7.0
	var drag := 2.2 if life else 0.9
	# A slow breeze, so it never hangs dead still.
	var breeze := sin(Time.get_ticks_msec() * 0.00041 + float(kind)) * (0.025 if life else 0.06)
	_swing_v += (-(_swing - breeze) * stiff - _swing_v * drag) * delta
	_twitch -= delta
	if _twitch <= 0.0:
		_twitch = randf_range(2.5, 7.0) if life else randf_range(4.0, 9.0)
		_swing_v += randf_range(-1.0, 1.0) * (0.9 if life else 0.4)
	_swing += _swing_v * delta
	_swing = clampf(_swing, -0.6, 0.6)
	_hang.rotation = _swing


func _flash_light(color: Color, strength: float) -> void:
	_light_flash_color = color
	_light_flash = maxf(_light_flash, strength)


## Lights the frame and the hanging piece: the shared torch, the globe's own
## glow (dimmer as it empties; pulses with the heartbeat at low life), flashes.
func _update_light(low: float, beat: float, delta: float) -> void:
	_light_flash = maxf(0.0, _light_flash - delta * 3.0)
	var glow_color := Color(0.95, 0.1, 0.05) if kind == Kind.LIFE else Color(0.15, 0.3, 1.0)
	var glow := (0.2 + 0.55 * _shown) * (1.0 + low * beat * 1.2)
	var centre := get_global_transform() * (size * 0.5)
	for rect: TextureRect in [_frame, _hang]:
		var mat := rect.material as ShaderMaterial
		mat.set_shader_parameter(&"light_count", 1)
		mat.set_shader_parameter(&"lights", [Vector4(torch.x, torch.y, torch.z, torch_energy)])
		mat.set_shader_parameter(&"light_colors", [Vector3(1.0, 0.62, 0.32)])
		mat.set_shader_parameter(&"light_reach", 260.0)
		mat.set_shader_parameter(&"glow_pos", centre)
		mat.set_shader_parameter(&"glow_reach", 140.0)
		mat.set_shader_parameter(&"glow_color", Vector3(glow_color.r, glow_color.g, glow_color.b))
		mat.set_shader_parameter(&"glow_energy", glow)
		mat.set_shader_parameter(&"flash_color", Vector3(_light_flash_color.r, _light_flash_color.g, _light_flash_color.b))
		mat.set_shader_parameter(&"flash", _light_flash)
