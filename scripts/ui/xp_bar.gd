class_name XpBar
extends Control
## The XP bar (Jacob: add XP): a thin groove between the globes, just over the
## bar's bone, filling with a warm glowing ember-light toward the next level
## (Player.xp / Progression.xp_to_next). The level number on a small bone
## plate in the middle. Juice: the fill eases up after the real value with a
## bright leading edge; XP coming in flares it; a level fills it white-hot,
## then it drains back to empty. Reads the player every frame.

const HEIGHT := 9.0
const FILL := Color(1.0, 0.62, 0.22)
const FILL_DEEP := Color(0.55, 0.16, 0.04)
const GROOVE := Color(0.04, 0.025, 0.02, 0.92)

var player: Player

var _shown := 0.0
var _flare := 0.0
var _level_flash := 0.0
var _seen_level := 1
var _time := 0.0
var _plate: Label


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_plate = Label.new()
	_plate.add_theme_font_override("font", UiFonts.header())
	_plate.add_theme_font_size_override("font_size", 18)
	_plate.add_theme_color_override("font_color", SkillPicker.PLAQUE_TEXT)
	_plate.add_theme_stylebox_override("normal", UiFrames.style(&"plaque"))
	_plate.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_plate.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_plate.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_plate)
	if player != null:
		_seen_level = player.level
		_shown = _fraction()
		player.xp_gained.connect(func(_a: float) -> void: _flare = 1.0)


func _fraction() -> float:
	if player.level >= Progression.MAX_LEVEL:
		return 1.0
	return clampf(player.xp / Progression.xp_to_next(player.level), 0.0, 1.0)


func _process(delta: float) -> void:
	if player == null:
		return
	_time += delta
	_flare = maxf(0.0, _flare - delta * 2.5)
	_level_flash = maxf(0.0, _level_flash - delta * 0.9)
	if player.level != _seen_level:  # A level: fill to the end, then drain to the new value.
		_seen_level = player.level
		_level_flash = 1.0
		_shown = 1.0
	var target := _fraction()
	if _level_flash > 0.55:
		target = 1.0
	_shown = lerpf(_shown, target, 1.0 - exp(-(6.0 if target > _shown else 3.0) * delta))
	_plate.text = str(player.level)
	_plate.size = Vector2(maxf(40.0, 14.0 * _plate.text.length() + 22.0), 26.0)
	_plate.position = Vector2(size.x * 0.5 - _plate.size.x * 0.5, HEIGHT * 0.5 - 13.0)
	_plate.pivot_offset = _plate.size * 0.5
	_plate.scale = Vector2.ONE * (1.0 + 0.35 * _level_flash * _level_flash)
	queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2(0, 0), Vector2(size.x, HEIGHT))
	draw_rect(r.grow(2.0), Color(0, 0, 0, 0.55))
	draw_rect(r, GROOVE)
	var w := r.size.x * _shown
	if w > 0.5:
		var hot := clampf(_flare * 0.5 + _level_flash, 0.0, 1.0)
		var top := FILL.lerp(Color(1.0, 0.95, 0.8), hot)
		var deep := FILL_DEEP.lerp(FILL, hot)
		# The fill: dark at the bottom, bright on top, a slow shimmer along it.
		var steps := maxi(int(w / 6.0), 1)
		for i in steps:
			var x0 := w * i / steps
			var x1 := w * (i + 1) / steps
			var shimmer := 0.85 + 0.15 * sin(_time * 2.2 - x0 * 0.05)
			draw_rect(Rect2(x0, 0, x1 - x0, HEIGHT), deep * shimmer)
			draw_rect(Rect2(x0, 0, x1 - x0, HEIGHT * 0.45), Color(top * shimmer, 0.9))
		draw_rect(Rect2(maxf(w - 3.0, 0.0), -1.0, 3.0, HEIGHT + 2.0), Color(1.0, 0.92, 0.75, 0.9))  # The leading edge.
	# Notches at every tenth.
	for i in range(1, 10):
		var x := r.size.x * i / 10.0
		draw_line(Vector2(x, 1), Vector2(x, HEIGHT - 1), Color(0, 0, 0, 0.5), 1.0)
	draw_rect(r, Color(0.35, 0.3, 0.24, 0.8), false, 1.0)
