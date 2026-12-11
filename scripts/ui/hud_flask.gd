class_name HudFlask
extends Control
## The Life Flask on the HUD (Jacob, 2026-12-11): a small corked glass flask
## standing over the life globe while the Life Flask is equipped. Every kill
## sends a stream of blood flying from the corpse into it (`stream_from`, World
## -> Hud); when it arrives the flask fills a step (Player.drain_blood), the
## blood sloshes and the light flashes. Full, it glows on the heartbeat. Drunk
## (Player.flask_drunk), it lifts, pops its cork, tips over the globe and pours
## itself in (the globe splashes, HudGlobe.pour), then rights itself. A mana
## flask flies over to the mana globe and pours there.
## Juice pass (Jacob: lit like the UI, the blood like the orb's, higher
## fidelity): painted pieces (FlaskArt: back glass, front glass, cork) lit by
## the HUD torch, the flask's own red glow and flashes (shaders/ui_lit); the
## blood is the life globe's shader (shaders/globe, `tilt` so it settles to
## the screen's down as the flask tips).
## Set `player`, `life_globe` and `mana_globe` before adding it.

const SIZE := FlaskArt.SIZE
const BODY := FlaskArt.BODY  # The round body's middle (and the pivot).
const BODY_RADIUS := FlaskArt.BODY_RADIUS
const NECK_TOP := FlaskArt.NECK_TOP
const BLOOD_RADIUS := 0.45  # The globe shader's glass radius (UV) in the blood rect.
const BLOOD_INSET := 5.0  # Px from the body's outline to the blood (the glass is thick).
const STREAM_TIME := 0.5  # A kill's blood flies this long.
const TRAIL := 9  # Points in a stream's tail.
const GLOW := Color(0.95, 0.1, 0.05)

var player: Player
var life_globe: HudGlobe
var mana_globe: HudGlobe

var _home := Vector2.ZERO  # Where it stands (set once laid out).
var _level := 0.0  # Shown fill, easing after the real one.
var _wobble := 0.0  # Set to 1 by a fill: a slosh and a ripple.
var _slosh := 0.0
var _slosh_v := 0.0
var _wave := 0.0
var _flash := 0.0  # Light flash 0..1 (a fill, the drink).
var _cork := Vector2.ZERO  # The cork's offset when popped (zero: in).
var _cork_alpha := 1.0
var _pouring := false
var _pour_drain := 0.0  # While pouring: the level runs down from here.
var _blood_mat: ShaderMaterial
var _lit: Array[TextureRect] = []
var _cork_rect: TextureRect


func _ready() -> void:
	size = SIZE
	custom_minimum_size = SIZE
	pivot_offset = BODY
	mouse_filter = MOUSE_FILTER_IGNORE
	_home = position
	_lit.append(_lit_rect(FlaskArt.back(), Vector2.ZERO, SIZE))
	var blood := ColorRect.new()  # The life globe's blood, in the body.
	var side := (BODY_RADIUS - BLOOD_INSET) * 2.0 / (BLOOD_RADIUS * 2.0)
	blood.size = Vector2(side, side)
	blood.position = BODY - blood.size * 0.5
	blood.mouse_filter = MOUSE_FILTER_IGNORE
	_blood_mat = ShaderMaterial.new()
	_blood_mat.shader = preload("res://shaders/globe.gdshader")
	_blood_mat.set_shader_parameter(&"mode", 0)
	_blood_mat.set_shader_parameter(&"radius", BLOOD_RADIUS)
	_blood_mat.set_shader_parameter(&"bezel", BLOOD_RADIUS + 0.02)
	blood.material = _blood_mat
	add_child(blood)
	_lit.append(_lit_rect(FlaskArt.front(), Vector2.ZERO, SIZE))
	_cork_rect = _lit_rect(FlaskArt.cork(), Vector2(BODY.x - FlaskArt.CORK_SIZE.x * 0.5, NECK_TOP - FlaskArt.CORK_SIZE.y + 4.0), FlaskArt.CORK_SIZE)
	_lit.append(_cork_rect)
	player.flask_drunk.connect(_on_drunk)
	player.loadout_changed.connect(_update_shown)
	_level = player.flask_fill
	_update_shown()


func _lit_rect(art: Array, at: Vector2, rect_size: Vector2) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = art[0]
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.position = at
	rect.size = rect_size
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	rect.mouse_filter = MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/ui_lit.gdshader")
	mat.set_shader_parameter(&"normals", art[1])
	rect.material = mat
	add_child(rect)
	return rect


func _update_shown() -> void:
	visible = player.has_support(&"life_flask")


func _process(delta: float) -> void:
	if not visible:
		return
	if not _pouring:
		_level = move_toward(_level, player.flask_fill, delta * 1.5)
	if _wobble > 0.0:  # A fill landed: kick the surface.
		_slosh_v += randf_range(-1.0, 1.0) * 5.0 + 2.5
		_wave = maxf(_wave, 0.05)
		_flash = maxf(_flash, 0.8)
		_wobble = 0.0
	_slosh_v += (-_slosh * 30.0 - _slosh_v * 3.5) * delta  # A spring, like the globes'.
	_slosh = clampf(_slosh + _slosh_v * delta, -1.0, 1.0)
	_wave = maxf(0.0, _wave - delta * 0.08)
	_flash = maxf(0.0, _flash - delta * 2.5)
	var beat := Heartbeat.pulse()
	var full := not _pouring and player.flask_fill >= 1.0
	_blood_mat.set_shader_parameter(&"fill", _level)
	_blood_mat.set_shader_parameter(&"stain", minf(1.0, _level + 0.04))
	_blood_mat.set_shader_parameter(&"slosh", _slosh)
	_blood_mat.set_shader_parameter(&"wave", _wave)
	_blood_mat.set_shader_parameter(&"flash", _flash * 0.6)
	_blood_mat.set_shader_parameter(&"beat", beat if full else beat * 0.3)
	_blood_mat.set_shader_parameter(&"tilt", rotation)
	_cork_rect.position = Vector2(BODY.x - FlaskArt.CORK_SIZE.x * 0.5, NECK_TOP - FlaskArt.CORK_SIZE.y + 4.0) + _cork
	_cork_rect.modulate.a = _cork_alpha
	_update_light(beat, full)
	queue_redraw()


## The torch the globes use, the flask's own red glow (stronger the fuller,
## throbbing when full) and flashes on the painted glass and cork.
func _update_light(beat: float, full: bool) -> void:
	var glow := 0.12 + 0.45 * _level + (0.5 * beat if full else 0.0)
	var centre := get_global_transform() * BODY
	for rect in _lit:
		var mat := rect.material as ShaderMaterial
		mat.set_shader_parameter(&"light_count", 1)
		mat.set_shader_parameter(&"lights", [Vector4(HudGlobe.torch.x, HudGlobe.torch.y, HudGlobe.torch.z, HudGlobe.torch_energy)])
		mat.set_shader_parameter(&"light_colors", [Vector3(1.0, 0.62, 0.32)])
		mat.set_shader_parameter(&"light_reach", 260.0)
		mat.set_shader_parameter(&"glow_pos", centre)
		mat.set_shader_parameter(&"glow_reach", 60.0)
		mat.set_shader_parameter(&"glow_color", Vector3(GLOW.r, GLOW.g, GLOW.b))
		mat.set_shader_parameter(&"glow_energy", glow)
		mat.set_shader_parameter(&"flash_color", Vector3(1.0, 0.2, 0.15))
		mat.set_shader_parameter(&"flash", _flash)


func _draw() -> void:
	if not _pouring and player.flask_fill >= 1.0:  # A glow behind it on the heartbeat: ready.
		var beat := Heartbeat.pulse()
		draw_circle(BODY, BODY_RADIUS + 10.0 + 3.0 * beat, Color(0.9, 0.08, 0.05, 0.12 + 0.12 * beat))
		draw_circle(BODY, BODY_RADIUS + 4.0, Color(1.0, 0.15, 0.08, 0.1 + 0.1 * beat))


## A kill's blood flies from `at` (screen) into the flask's mouth; the flask
## fills a step when it lands.
func stream_from(at: Vector2) -> void:
	if not visible:
		player.drain_blood()  # Hidden (e.g. mid-pour layout): still fills.
		return
	var line := Line2D.new()
	line.width = 11.0
	_blood_line(line)
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 0.15))
	curve.add_point(Vector2(1.0, 1.0))
	line.width_curve = curve
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1, 1, 1, 0.0))
	gradient.set_color(1, Color(1, 1, 1, 1.0))
	line.gradient = gradient
	line.joint_mode = Line2D.LINE_JOINT_ROUND
	line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	line.end_cap_mode = Line2D.LINE_CAP_ROUND
	get_parent().add_child(line)
	var parent := get_parent() as CanvasItem
	var from := parent.get_global_transform().affine_inverse() * at
	var rise := from + Vector2(randf_range(-60.0, 60.0), -randf_range(120.0, 220.0))
	var trail: Array[Vector2] = []
	var fly := func(t: float) -> void:
		var to := parent.get_global_transform().affine_inverse() * _mouth()
		var a := from.lerp(rise, t)
		var b := rise.lerp(to, t)
		trail.append(a.lerp(b, t))
		if trail.size() > TRAIL:
			trail.pop_front()
		line.points = PackedVector2Array(trail)
	var tween := line.create_tween()
	tween.tween_method(fly, 0.0, 1.0, STREAM_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void:
		if is_instance_valid(player) and not player.dead:
			player.drain_blood()
		_wobble = 1.0
		_splash(_mouth(), Color(0.55, 0.02, 0.03), 6)
		_squish())
	tween.tween_method(func(t: float) -> void:  # The tail runs in after it.
		while trail.size() > maxi(1, int(TRAIL * (1.0 - t))):
			trail.pop_front()
		line.points = PackedVector2Array(trail), 0.0, 1.0, 0.12)
	tween.tween_callback(line.queue_free)


## The flask's mouth in screen space (where streams go in and pours come out).
func _mouth() -> Vector2:
	return get_global_transform() * Vector2(BODY.x, NECK_TOP - 2.0)


func _squish() -> void:
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector2(1.12, 0.9), 0.06)
	tween.tween_property(self, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Drunk: lift, pop the cork, tip over the globe and pour, then right itself.
func _on_drunk(to_mana: bool) -> void:
	if not visible or _pouring:
		_level = 0.0
		return
	var globe := mana_globe if to_mana else life_globe
	_pouring = true
	_pour_drain = maxf(_level, 1.0)
	var parent := get_parent() as CanvasItem
	var globe_top := parent.get_global_transform().affine_inverse() * globe.get_global_transform() * Vector2(GlobeArt.SIZE * 0.5, GlobeArt.SIZE * (0.5 - GlobeArt.GLASS * 0.75))
	var tip := -2.5 if globe_top.x < _home.x + BODY.x else 2.5  # Tip toward the globe.
	var over := globe_top - BODY + Vector2(0, -BODY_RADIUS - 46.0)
	var tween := create_tween()
	tween.tween_property(self, "position", _home + Vector2(0, -14), 0.12).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_method(_pop_cork, 0.0, 1.0, 0.3)
	tween.tween_property(self, "position", over, 0.25).set_trans(Tween.TRANS_SINE)
	tween.parallel().tween_property(self, "rotation", tip, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_callback(_pour.bind(globe, globe_top))
	tween.tween_method(func(t: float) -> void: _level = _pour_drain * (1.0 - t), 0.0, 1.0, 0.42)
	tween.tween_property(self, "rotation", 0.0, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(self, "position", _home, 0.3).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(func() -> void:
		_cork = Vector2.ZERO
		_pouring = false)
	tween.tween_property(self, "_cork_alpha", 1.0, 0.15)


func _pop_cork(t: float) -> void:
	_cork = Vector2(18.0 * t, -40.0 * t + 50.0 * t * t)
	_cork_alpha = 1.0 - t


## The stream of blood from the mouth down into the globe, with splashes.
func _pour(globe: HudGlobe, into: Vector2) -> void:
	var line := Line2D.new()
	line.width = 13.0
	_blood_line(line)
	line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	line.end_cap_mode = Line2D.LINE_CAP_ROUND
	get_parent().add_child(line)
	var parent := get_parent() as CanvasItem
	var color := Color(0.3, 0.45, 1.0) if globe == mana_globe else LifeFlask.COLOR
	if globe == mana_globe:
		line.default_color = Color(0.45, 0.7, 2.2)  # Tints the blood texture blue.
	var land := into + Vector2(0, GlobeArt.SIZE * GlobeArt.GLASS * 0.5)
	var flow := func(t: float) -> void:
		var mouth := parent.get_global_transform().affine_inverse() * _mouth()
		var wiggle := Vector2(sin(t * 40.0) * 1.5, 0)
		line.points = PackedVector2Array([mouth, mouth.lerp(land, 0.5) + wiggle, land])
		line.width = 13.0 * (1.0 - smoothstep(0.75, 1.0, t)) + 2.0
	var tween := line.create_tween()
	tween.tween_method(flow, 0.0, 1.0, 0.42)
	tween.tween_callback(line.queue_free)
	for k in 4:
		get_tree().create_timer(0.04 + k * 0.1).timeout.connect(func() -> void:
			if is_instance_valid(globe):
				globe.pour(color, 0.8 if k == 0 else 0.45))


static var _stream_texture: GradientTexture2D


## Streams of blood: dark edges, a wet bright core (a texture across the
## line's width, like thick blood catching the light).
func _blood_line(line: Line2D) -> void:
	if _stream_texture == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.3, 0.45, 0.62, 1.0])
		g.colors = PackedColorArray([Color(0.12, 0.0, 0.01, 0.0), Color(0.3, 0.01, 0.02), Color(0.75, 0.08, 0.06),
				Color(0.42, 0.02, 0.03), Color(0.12, 0.0, 0.01, 0.0)])
		_stream_texture = GradientTexture2D.new()
		_stream_texture.gradient = g
		_stream_texture.fill_from = Vector2(0, 0)
		_stream_texture.fill_to = Vector2(0, 1)
		_stream_texture.width = 4
		_stream_texture.height = 32
	line.texture = _stream_texture
	line.texture_mode = Line2D.LINE_TEXTURE_STRETCH
	line.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	line.default_color = Color.WHITE


## A few drops flicked out where blood lands (`at`: screen).
func _splash(at: Vector2, color: Color, amount: int) -> void:
	var drops := CPUParticles2D.new()
	drops.one_shot = true
	drops.emitting = false
	drops.amount = amount
	drops.lifetime = 0.45
	drops.explosiveness = 1.0
	drops.direction = Vector2.UP
	drops.spread = 70.0
	drops.initial_velocity_min = 40.0
	drops.initial_velocity_max = 90.0
	drops.gravity = Vector2(0, 420)
	drops.scale_amount_min = 1.5
	drops.scale_amount_max = 3.0
	drops.color = color
	var parent := get_parent() as CanvasItem
	drops.position = parent.get_global_transform().affine_inverse() * at
	get_parent().add_child(drops)
	drops.emitting = true
	get_tree().create_timer(0.6).timeout.connect(drops.queue_free)
