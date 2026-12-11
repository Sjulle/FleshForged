class_name FlaskArt
extends RefCounted
## The HUD's Life Flask (HudFlask), painted on UiPaint at twice the size it
## shows and cached with its surface normals (UiCache.keep_lit), so the HUD's
## torch can move over it (shaders/ui_lit.gdshader), like the globes' frames.
## Three pieces: the back (the dark glass of the neck, behind the blood), the
## front (thick bevelled glass rim round the body, the neck walls, the lip,
## twisted iron wire under it, wet highlights and grime; see-through in the
## middle so the blood shows), and the cork (its own piece, it pops off).
## The blood itself is the globes' shader (HudFlask).
## Measures in layout px (HudFlask.SIZE 64x84), painted at RES_SCALE.

const RES_SCALE := 2
const SIZE := Vector2(64, 84)
const BODY := Vector2(32, 56)
const BODY_RADIUS := 23.0
const NECK_HALF := 7.5
const NECK_TOP := 17.0
const CORK_SIZE := Vector2(20, 18)
const GLASS := Color(0.17, 0.15, 0.19)
const GLASS_LIGHT := Color(0.42, 0.4, 0.46)
const WIRE := Color(0.38, 0.34, 0.3)
const CORK := Color(0.46, 0.31, 0.18)
const CORK_DARK := Color(0.27, 0.17, 0.1)

static var _cache := {}


## [colour, normals] of the back of the neck.
static func back() -> Array:
	return _piece("flask_back", _paint_back)


## [colour, normals] of the glass in front of the blood.
static func front() -> Array:
	return _piece("flask_front", _paint_front)


## [colour, normals] of the cork (CORK_SIZE).
static func cork() -> Array:
	return _piece("flask_cork", _paint_cork)


static func _piece(key: String, painter: Callable) -> Array:
	if _cache.has(key):
		return _cache[key]
	var disk := UiCache.fetch_lit(key)
	if not disk.is_empty():
		_cache[key] = disk
		return disk
	var p: UiPaint = painter.call()
	_cache[key] = UiCache.keep_lit(key, p)
	return _cache[key]


static func _paint_back() -> UiPaint:
	var k := RES_SCALE
	var p := UiPaint.new(int(SIZE.x * k), int(SIZE.y * k))
	var top := int(NECK_TOP * k)
	var bottom := int((BODY.y - BODY_RADIUS + 6.0) * k)
	for y in range(top, bottom):
		for x in range(int((BODY.x - NECK_HALF) * k), int((BODY.x + NECK_HALF) * k)):
			var across := absf(x + 0.5 - BODY.x * k) / (NECK_HALF * k)
			p.put(y * p.w + x, Color(0.035, 0.025, 0.035).lerp(GLASS, across * 0.5), 0.0, 0.8, 0.9)
	return p


static func _paint_front() -> UiPaint:
	var k := float(RES_SCALE)
	var p := UiPaint.new(int(SIZE.x * k), int(SIZE.y * k))
	var c := BODY * k
	var r := BODY_RADIUS * k
	var grime := UiPaint.TileNoise.new(p.w, p.h, 611, 0.06, 3)
	var gap := asin((NECK_HALF + 1.5) / BODY_RADIUS)
	# The rim: thick glass round the body, bevelled (light catches its outer
	# curve), open at the top where the neck joins.
	for y in p.h:
		for x in p.w:
			var d := Vector2(x + 0.5, y + 0.5) - c
			var dist := d.length()
			var t := (dist - (r - 7.0 * k)) / (8.5 * k)  # 0 inner edge .. 1 outer edge.
			if t < 0.0 or t > 1.12:
				continue
			var a := d.angle()
			if absf(angle_difference(a, -PI * 0.5)) < gap and t < 0.9:
				continue  # The neck's opening.
			var i := y * p.w + x
			if t > 1.0:  # A dark outline outside the glass.
				p.put(i, UiFrames.OUTLINE, 0.0, 0.0, clampf((1.12 - t) / 0.12, 0.0, 1.0))
				continue
			var bevel := sin(t * PI)
			var col := GLASS.lerp(GLASS_LIGHT, pow(bevel, 3.0) * 0.5).darkened(0.25 * (grime.at(x, y) - 0.3))
			var cov := clampf(t * 3.0, 0.0, 1.0) * (0.55 + 0.4 * bevel)
			p.put(i, col, bevel * 6.0 * k, 0.95, cov)
	# Grime in the glass: faint smears over the body.
	for y in p.h:
		for x in p.w:
			var d := Vector2(x + 0.5, y + 0.5) - c
			if d.length() > r - 6.0 * k:
				continue
			var g := grime.at(x * 2, y * 2)
			if g > 0.62:
				p.put(y * p.w + x, Color(0.1, 0.08, 0.07), 0.3 * k, 0.2, (g - 0.62) * 1.2)
	# The neck walls and the lip.
	var neck_top := NECK_TOP * k + 3.0 * k
	var neck_bottom := (BODY.y - BODY_RADIUS + 4.0) * k
	for sgn in [-1.0, 1.0]:
		var x0: float = c.x + sgn * (NECK_HALF - 1.2) * k
		p.tube(PackedVector2Array([Vector2(x0, neck_top), Vector2(x0, neck_bottom), Vector2(x0 + sgn * 2.5 * k, neck_bottom + 3.0 * k)]),
				PackedFloat32Array([2.0 * k, 2.0 * k, 2.4 * k]), GLASS_LIGHT.darkened(0.2), GLASS, 3.0 * k, 0.95, 1.2)
	p.tube(PackedVector2Array([Vector2(c.x - (NECK_HALF + 3.0) * k, NECK_TOP * k), Vector2(c.x + (NECK_HALF + 3.0) * k, NECK_TOP * k)]),
			PackedFloat32Array([2.8 * k, 2.8 * k]), GLASS_LIGHT, GLASS_LIGHT.darkened(0.3), 4.0 * k, 0.95, 1.5)
	# Twisted iron wire round the neck under the lip, its ends knotted and sticking out.
	for turn in 2:
		var wy := (NECK_TOP + 6.0 + turn * 3.2) * k
		p.tube(PackedVector2Array([Vector2(c.x - (NECK_HALF + 0.5) * k, wy + 0.8 * k), Vector2(c.x, wy + 1.4 * k), Vector2(c.x + (NECK_HALF + 0.5) * k, wy)]),
				PackedFloat32Array([1.2 * k, 1.3 * k, 1.2 * k]), WIRE, WIRE.darkened(0.4), 2.0 * k, 0.6, 1.0)
	var knot := Vector2(c.x + (NECK_HALF + 1.0) * k, (NECK_TOP + 8.0) * k)
	p.blob(knot.x, knot.y, 1.9 * k, 1.9 * k, WIRE.lightened(0.1), WIRE.darkened(0.3), 2.0 * k, 0.6, 1.0)
	p.tube(PackedVector2Array([knot, knot + Vector2(3.5 * k, -2.0 * k), knot + Vector2(5.0 * k, -4.5 * k)]),
			PackedFloat32Array([0.9 * k, 0.8 * k, 0.6 * k]), WIRE, WIRE.darkened(0.3), 1.5 * k, 0.6, 1.0)
	p.grit(612, 0.18, 0.1)
	# Wet highlights: a long curved streak upper left, a small sharp one by it,
	# a soft reflection low on the right (painted bright, glossy).
	for s in 70:
		var a := deg_to_rad(198.0 + s * 0.85)
		var fade := sin(PI * s / 70.0)
		for t in 4:
			var q := c + Vector2.from_angle(a) * (r - 11.0 * k + t)
			var i := int(q.y) * p.w + int(q.x)
			p.put(i, Color(1.0, 0.96, 0.93), p.height[i] + 1.0, 1.0, 0.6 * fade * (1.0 - t / 4.0))
	p.blob(c.x - 9.0 * k, c.y - 13.0 * k, 2.2 * k, 1.6 * k, Color(1, 0.97, 0.95), Color(1, 0.97, 0.95), 1.0 * k, 1.0, 0.0)
	for s in 30:
		var a := deg_to_rad(20.0 + s * 1.3)
		var q := c + Vector2.from_angle(a) * (r - 9.0 * k)
		var i := int(q.y) * p.w + int(q.x)
		p.put(i, Color(1.0, 0.75, 0.7), p.height[i], 1.0, 0.25 * sin(PI * s / 30.0))
	for y in range(int(neck_top), int(neck_bottom)):  # A glint down the neck.
		var i := y * p.w + int(c.x - (NECK_HALF - 3.5) * k)
		p.put(i, Color(1, 0.96, 0.93), p.height[i], 1.0, 0.35 * sin(PI * (y - neck_top) / (neck_bottom - neck_top)))
	return p


static func _paint_cork() -> UiPaint:
	var k := float(RES_SCALE)
	var p := UiPaint.new(int(CORK_SIZE.x * k), int(CORK_SIZE.y * k))
	var cx := p.w * 0.5
	p.tube(PackedVector2Array([Vector2(cx, 3.0 * k), Vector2(cx, CORK_SIZE.y * k - 2.5 * k)]),
			PackedFloat32Array([7.6 * k, 6.4 * k]), CORK.lightened(0.08), CORK.darkened(0.1), 4.0 * k, 0.12, 1.5)
	# The top: a flat end, a little darker, ringed.
	p.blob(cx, 3.5 * k, 7.4 * k, 2.4 * k, CORK.lightened(0.15), CORK_DARK, 2.0 * k, 0.1, 1.2, true)
	# Grain and pores.
	var grain := UiPaint.TileNoise.new(p.w, p.h, 733, 0.05, 2)
	for i in p.w * p.h:
		if p.alpha[i] <= 0.0:
			continue
		var x := i % p.w
		var y := i / p.w
		var g := grain.at(x * 3, y)
		p.color[i] = p.color[i].lerp(CORK_DARK, smoothstep(0.55, 0.8, g) * 0.6)
	p.grit(734, 0.35, 0.9, 0.35)
	# A stain of blood soaked up from the bottom.
	for y in p.h:
		for x in p.w:
			var i := y * p.w + x
			var soak := smoothstep(CORK_SIZE.y * k * 0.6, CORK_SIZE.y * k, y + grain.at(x, y) * 6.0 * k)
			if p.alpha[i] > 0.0 and soak > 0.0:
				p.color[i] = p.color[i].lerp(UiFrames.BLOOD_DARK, soak * 0.75)
	return p
