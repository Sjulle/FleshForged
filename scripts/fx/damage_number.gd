class_name DamageNumber
extends Label3D
## A floating damage number (Jacob: add damage numbers). Cinzel Black
## (UiFonts.heavy) with a thick dark outline, always facing the camera
## and drawn over everything (high fidelity Phase 4; were 3x5 pixel digits).
## It pops up above the enemy, drifts a little to one side, overshoots in size
## and settles, floats up, then fades out. Colour by hit type: bone white for
## physical, orange for fire; a killing blow is bigger and red. Over the
## character: red for life lost, blue for force field lost.
## Enemy.take_hit spawns them (`spawn`).

enum Style { PHYSICAL, FIRE, KILL, HURT, SHIELD, EVADE, COLD }

const COLORS := {
	Style.PHYSICAL: Color(0.93, 0.88, 0.78),
	Style.FIRE: Color(1.0, 0.6, 0.22),
	Style.KILL: Color(0.92, 0.16, 0.12),
	Style.HURT: Color(1.0, 0.3, 0.25),  # Life the character lost.
	Style.SHIELD: Color(0.45, 0.8, 1.0),  # Force field the character lost.
	Style.EVADE: Color(0.8, 0.85, 0.75),  # A dodged hit (Player evasion).
	Style.COLD: Color(0.72, 0.94, 1.0),  # Cold (Frost Bloom): paler than the force field.
}
const OUTLINE := Color(0.05, 0.01, 0.01)
const FONT_SIZE := 64
## Metres per font pixel: digits about 0.33 m tall (as the pixel digits were);
## a kill a bit bigger.
const SIZE := 0.0072
const KILL_SIZE := 0.0094
const LIFE := 0.75

var _start := Vector3.ZERO
var _drift: float = 0.0
var _size: float = SIZE
var _time: float = 0.0


## Shows `amount` (rounded) at `pos` (the parent's space), e.g. above an enemy's head.
static func spawn(parent: Node3D, pos: Vector3, amount: float, style: Style) -> void:
	var number := DamageNumber.new()
	number._setup(str(maxi(1, roundi(amount))), style)
	number._start = pos
	number._drift = randf_range(-0.5, 0.5)
	parent.add_child(number)
	number.position = pos


## Shows a word (e.g. "Evade") at `pos`, styled like a number.
static func spawn_text(parent: Node3D, pos: Vector3, word: String, style: Style) -> void:
	var number := DamageNumber.new()
	number._setup(word, style)
	number._size = SIZE * 0.6
	number.pixel_size = number._size
	number._start = pos
	number._drift = randf_range(-0.5, 0.5)
	parent.add_child(number)
	number.position = pos


func _setup(value: String, style: Style) -> void:
	text = value
	font = UiFonts.heavy()
	font_size = FONT_SIZE
	outline_size = 26
	modulate = COLORS[style]
	outline_modulate = OUTLINE
	_size = KILL_SIZE if style == Style.KILL else SIZE
	pixel_size = _size
	billboard = BaseMaterial3D.BILLBOARD_ENABLED
	no_depth_test = true
	shaded = false
	double_sided = true
	render_priority = 10
	outline_render_priority = 9
	texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _process(delta: float) -> void:
	_time += delta
	var t := _time
	# Pops up fast and slows, drifting sideways a little.
	var rise := 0.9 * (1.0 - exp(-7.0 * t)) + 0.25 * t
	position = _start + Vector3(_drift * (1.0 - exp(-5.0 * t)), rise, 0)
	# Overshoots in size, settles.
	pixel_size = _size * (1.0 + 0.6 * exp(-14.0 * t))
	var fade := 1.0 - smoothstep(LIFE * 0.55, LIFE, t)
	modulate.a = fade
	outline_modulate.a = fade
	if t >= LIFE:
		queue_free()
