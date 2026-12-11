class_name GoreEye
extends Control
## A gory eye grown into a frame's top corner (Jacob: more of the biomass idea;
## an eye in the main panel's top corners that follows the mouse and bleeds a
## bit). A lump of raw flesh stapled over the iron corner, sinew creeping out
## along both edges, and in it a wet eyeball (`shaders/gore_eye.gdshader`).
## It follows the pointer (the mouse on PC, the last tap on a phone); when
## that sits still it looks around on its own and glances at `focus` (the
## picked skill). It blinks now and then, its pupil throbs with the heartbeat,
## and now and then a tear of blood runs down from the lower lid and fades.
## `right`: the top-right corner (painted mirrored, light still top left).

const SIZE := Vector2(150, 130)
## Where the frame's corner sits in the picture (top-left version).
const CORNER := Vector2(22, 22)
const EYE_AT := Vector2(68, 60)  # The eye's centre (top-left version).
const EYE_SIZE := Vector2(58, 50)
const TEAR_COLOR := Color(0.5, 0.03, 0.04)

## A global point to glance at when the pointer is idle (the picked skill).
var focus := Vector2.ZERO

var _right := false
var _eye: ColorRect
var _mat: ShaderMaterial
var _tears_layer: Control
var _look := Vector2.ZERO
var _target := Vector2.ZERO
var _pointer := Vector2(-1, -1)
var _still := 99.0  # Seconds since the pointer moved.
var _wander := 0.0
var _blink := 0.0
var _blink_wait := 2.0
var _blink_t := -1.0
var _tear_wait := 3.0
var _tears: Array[Dictionary] = []  # {x, y, len, max, life}

static var _mounds: Dictionary = {}


func _init(right: bool = false) -> void:
	_right = right
	custom_minimum_size = SIZE
	size = SIZE
	mouse_filter = MOUSE_FILTER_IGNORE
	_blink_wait = randf_range(1.0, 4.0)
	_tear_wait = randf_range(2.0, 6.0)


func _ready() -> void:
	var mound := TextureRect.new()
	mound.texture = mound_texture(_right)
	mound.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(mound)
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://shaders/gore_eye.gdshader")
	_eye = ColorRect.new()
	_eye.material = _mat
	_eye.size = EYE_SIZE
	_eye.position = _eye_centre() - EYE_SIZE * 0.5
	_eye.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_eye)
	_tears_layer = Control.new()
	_tears_layer.size = SIZE
	_tears_layer.mouse_filter = MOUSE_FILTER_IGNORE
	_tears_layer.draw.connect(_draw_tears)
	add_child(_tears_layer)


## Where the corner point sits inside this control (to line it up on a frame).
func corner_point() -> Vector2:
	return Vector2(SIZE.x - CORNER.x, CORNER.y) if _right else CORNER


func _eye_centre() -> Vector2:
	return Vector2(SIZE.x - EYE_AT.x, EYE_AT.y) if _right else EYE_AT


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var centre := get_global_transform() * _eye_centre()
	# The pointer: the mouse, or the last tap (touches move the mouse too).
	var pointer := get_global_mouse_position()
	if pointer.distance_to(_pointer) > 1.0:
		_pointer = pointer
		_still = 0.0
	_still += delta
	if _still < 2.5:
		_target = (_pointer - centre) / 260.0
	else:
		_wander -= delta
		if _wander <= 0.0:  # Look somewhere else: often at the picked skill.
			_wander = randf_range(0.8, 2.6)
			if focus != Vector2.ZERO and randf() < 0.5:
				_target = (focus - centre) / 260.0
			else:
				_target = Vector2(randf_range(-1, 1), randf_range(-0.6, 0.8))
	_target = _target.limit_length(1.0)
	_look = _look.lerp(_target, minf(delta * 14.0, 1.0))  # Quick, like a real eye.
	# Blinking: now and then, sometimes twice.
	_blink_wait -= delta
	if _blink_wait <= 0.0 and _blink_t < 0.0:
		_blink_t = 0.0
		_blink_wait = randf_range(0.25, 0.4) if randf() < 0.2 else randf_range(2.0, 6.0)
	if _blink_t >= 0.0:
		_blink_t += delta
		_blink = sin(clampf(_blink_t / 0.16, 0.0, 1.0) * PI)
		if _blink_t >= 0.16:
			_blink_t = -1.0
			_blink = 0.0
	var beat := Heartbeat.pulse()
	_mat.set_shader_parameter("look", _look)
	_mat.set_shader_parameter("blink", _blink)
	_mat.set_shader_parameter("pupil", 0.85 + 0.2 * beat)
	_mat.set_shader_parameter("wild", 0.3 + 0.3 * beat)
	_update_tears(delta)


## Blood tears: one now and then from the lower lid, running down and fading.
func _update_tears(delta: float) -> void:
	_tear_wait -= delta
	if _tear_wait <= 0.0:
		_tear_wait = randf_range(3.0, 7.0)
		var c := _eye_centre()
		_tears.append({"x": c.x + randf_range(-0.3, 0.3) * EYE_SIZE.x, "y": c.y + EYE_SIZE.y * 0.28,
				"len": 0.0, "max": randf_range(18.0, 42.0), "life": 1.0, "w": randf_range(2.0, 3.2)})
	for tear in _tears:
		tear.len = minf(tear.len + delta * lerpf(40.0, 8.0, tear.len / tear.max), tear.max)  # Slowing down.
		if tear.len >= tear.max * 0.95:
			tear.life -= delta * 0.4
	_tears = _tears.filter(func(t: Dictionary) -> bool: return t.life > 0.0)
	_tears_layer.queue_redraw()


func _draw_tears() -> void:
	for tear in _tears:
		var a: float = clampf(tear.life, 0.0, 1.0)
		var top := Vector2(tear.x, tear.y)
		var bottom := top + Vector2(sin(tear.y + tear.x) * 2.0, tear.len)
		var w: float = tear.w
		var col := Color(TEAR_COLOR, a)
		_tears_layer.draw_line(top, bottom, col, w * 0.7, true)
		_tears_layer.draw_circle(bottom, w * 0.75, col, true, -1.0, true)  # The bead.
		_tears_layer.draw_circle(bottom - Vector2(w * 0.25, w * 0.25), w * 0.25, Color(1.0, 0.6, 0.55, 0.6 * a), true, -1.0, true)


## The flesh lump (cached per side): lumpy raw flesh over the corner with a
## dark socket for the eye, sinew creeping out along both frame edges, iron
## staples pinning it down. Painted mirrored for the right corner.
static func mound_texture(right: bool) -> Texture2D:
	if _mounds.has(right):
		return _mounds[right]
	var disk := UiCache.fetch("eye_mound_%s" % right)
	if disk != null:
		_mounds[right] = disk
		return disk
	var p := UiPaint.new(int(SIZE.x), int(SIZE.y))
	var at := func(v: Vector2) -> Vector2:
		return Vector2(SIZE.x - v.x, v.y) if right else v
	var raw := Color(0.6, 0.16, 0.13)
	var dark := Color(0.28, 0.04, 0.04)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7 if right else 3
	# Sinew along the top edge and down the side, thinning out.
	for path in [[Vector2(40, 24), Vector2(90, 20), Vector2(146, 25)], [Vector2(24, 40), Vector2(20, 90), Vector2(25, 126)]]:
		var pts := PackedVector2Array()
		var radii := PackedFloat32Array()
		for k in 9:
			var t := k / 8.0
			var q: Vector2 = (path[0] as Vector2).bezier_interpolate(path[1], path[1], path[2], t)
			pts.append(at.call(q + Vector2(sin(t * 9.0), cos(t * 7.0)) * 1.5))
			radii.append(lerpf(7.0, 1.5, t))
		p.tube(pts, radii, raw, dark, 4.0, 0.6, 1.5)
	# The lump: overlapping wet blobs round the eye.
	var c := Vector2(EYE_AT)
	for k in 9:
		var a := k * TAU / 9.0 + rng.randf_range(-0.3, 0.3)
		var q: Vector2 = c + Vector2(cos(a) * 34.0, sin(a) * 28.0) * rng.randf_range(0.7, 1.0)
		var v: Vector2 = at.call(q)
		var rr := rng.randf_range(18.0, 26.0)
		p.blob(v.x, v.y, rr, rr * 0.85, raw.lightened(0.1), dark, rr * 0.45, 0.8, 1.5, true)
	var e: Vector2 = at.call(c)
	p.blob(e.x, e.y, 46.0, 40.0, raw, dark, 14.0, 0.8, 1.5, true)
	p.blob(e.x, e.y, EYE_SIZE.x * 0.55, EYE_SIZE.y * 0.6, dark.darkened(0.6), dark.darkened(0.6), -6.0, 0.0, 0.0)  # Socket.
	p.grit(31 if right else 29, 0.35, 0.5, 0.2)
	# Veins over the flesh.
	for k in 5:
		var a := rng.randf() * TAU
		var pts := PackedVector2Array()
		var q := c + Vector2.from_angle(a) * 44.0
		for s in 6:
			pts.append(at.call(q))
			q += Vector2.from_angle(a + rng.randf_range(-0.6, 0.6)) * 6.0
		p.tube(pts, PackedFloat32Array([1.6, 1.4, 1.2, 1.0, 0.8, 0.6]), Color(0.3, 0.08, 0.15), Color(0.42, 0.06, 0.1), 1.2, 0.5, 0.0)
	# Iron staples pinning it to the frame.
	for s in [[Vector2(96, 14), Vector2(100, 31)], [Vector2(12, 96), Vector2(30, 100)], [Vector2(30, 18), Vector2(18, 32)], [Vector2(118, 72), Vector2(104, 88)]]:
		var a: Vector2 = at.call(s[0])
		var b: Vector2 = at.call(s[1])
		p.tube(PackedVector2Array([a, b]), PackedFloat32Array([2.2, 2.2]), UiFrames.IRON_LIGHT, UiFrames.IRON_EDGE, 2.5, 0.7, 1.2)
		p.dome(a.x, a.y, 2.6, UiFrames.IRON_EDGE, 1.5, 0.6, 1.0)
		p.dome(b.x, b.y, 2.6, UiFrames.IRON_EDGE, 1.5, 0.6, 1.0)
	_mounds[right] = UiCache.keep("eye_mound_%s" % right, p)
	return _mounds[right]
