class_name BoneArt
extends RefCounted
## Big bones for the UI's edges and a proper skull (Jacob: no horned skulls;
## the bone theme, but the edges of the UI made of big bones; a proper skull
## in the skill menu). Painted on UiPaint at 2x the shown size (RES_SCALE)
## and cached with their normals (UiCache.keep_lit), drawn lit by the
## screen's UiLight (shaders/ui_lit.gdshader). Each returns [colour, normals].
## Old, yellowed bone, grimy in the pores, a few cracks and dark stains.

const RES_SCALE := 2.0  ## Painted pixels per shown pixel.
## The long bone (an edge): shown size; the knobbed ends are END px long each
## (9-slice margins: the shaft between them stretches).
const LONG_SIZE := Vector2(240, 42)
const LONG_END := 52.0
const KNUCKLE_SIZE := Vector2(48, 48)
const SKULL_SIZE := Vector2(96, 106)
const JAW_SIZE := Vector2(70, 36)
## Where the jaw sits under the skull (shown px from the skull's top left).
const JAW_AT := Vector2(13, 88)

const BONE := Color(0.5, 0.44, 0.33)
const BONE_EDGE := Color(0.26, 0.2, 0.13)
const BONE_HI := Color(0.6, 0.54, 0.42)
const GRIME := Color(0.16, 0.1, 0.06)
const DARK := Color(0.035, 0.022, 0.018)

static var _cache := {}


## A long bone lying along x (`vertical`: along y, painted that way so its
## light still comes from the top left): knobbed ends (two condyles at the
## start, a round head at the end), a slightly bowed shaft.
static func long_bone(vertical: bool = false) -> Array:
	return _lit("bone_long_v" if vertical else "bone_long", func() -> UiPaint:
		var s := RES_SCALE
		var w := int(LONG_SIZE.x * s)
		var h := int(LONG_SIZE.y * s)
		var p := UiPaint.new(h, w) if vertical else UiPaint.new(w, h)
		var t := func(v: Vector2) -> Vector2: return Vector2(v.y, v.x) if vertical else v
		var pts := func(a: PackedVector2Array) -> PackedVector2Array:
			var out := PackedVector2Array()
			for v in a:
				out.append(t.call(v))
			return out
		var blob := func(x: float, y: float, rx: float, ry: float, c: Color, amp: float, sh: float) -> void:
			var v: Vector2 = t.call(Vector2(x, y))
			var r: Vector2 = t.call(Vector2(rx, ry))
			p.blob(v.x, v.y, r.x, r.y, c, BONE_EDGE, amp, sh, 1.6, true)
		var cy := h * 0.5
		var e := LONG_END * s
		# The shaft (flaring toward the ends).
		p.tube(pts.call(PackedVector2Array([Vector2(e * 0.6, cy + 1), Vector2(e * 1.4, cy), Vector2(w * 0.5, cy - 2),
				Vector2(w - e * 1.4, cy), Vector2(w - e * 0.6, cy + 1)])), PackedFloat32Array([h * 0.3, h * 0.22, h * 0.2, h * 0.22, h * 0.3]),
				BONE, BONE.darkened(0.08), 9.0 * s, 0.35, 1.6)
		# Start: two condyles and the notch between them.
		blob.call(e * 0.42, cy - h * 0.2, e * 0.36, h * 0.27, BONE_HI, 9.0 * s, 0.35)
		blob.call(e * 0.42, cy + h * 0.2, e * 0.36, h * 0.27, BONE, 9.0 * s, 0.35)
		p.groove(pts.call(PackedVector2Array([Vector2(2, cy), Vector2(e * 0.55, cy)])), 2.2 * s, 4.0 * s, GRIME, 0.5)
		# End: a round head on a short neck.
		blob.call(w - e * 0.75, cy, e * 0.3, h * 0.3, BONE, 7.0 * s, 0.35)
		blob.call(w - e * 0.38, cy - 1, e * 0.38, h * 0.4, BONE_HI, 11.0 * s, 0.4)
		# Grain along the shaft.
		for g in 3:
			var gy := cy - h * 0.1 + g * h * 0.09
			p.groove(pts.call(PackedVector2Array([Vector2(e * 1.2, gy), Vector2(w * 0.5, gy - 1.5), Vector2(w - e * 1.2, gy)])), 0.7 * s, 1.2 * s, GRIME, 0.2)
		# Fine cracks along the shaft.
		p.groove(pts.call(PackedVector2Array([Vector2(w * 0.3, cy - 2), Vector2(w * 0.38, cy - 1), Vector2(w * 0.45, cy - 3)])), 0.8 * s, 2.0 * s, DARK, 0.4)
		var mid: Vector2 = t.call(Vector2(w * 0.5, cy))
		_age(p, 11 + int(vertical), mid.x, mid.y, float(maxi(p.w, p.h)))
		return p)


## A joint for a corner where two long bones meet: knobbed and bound with
## dried sinew. `corner` 0 top left, 1 top right, 2 bottom left, 3 bottom
## right (its knobs point along the bones; painted per corner so the light
## stays top left).
static func knuckle(corner: int = 0) -> Array:
	return _lit("bone_knuckle_%d" % corner, func() -> UiPaint:
		var dx := 1.0 if corner % 2 == 0 else -1.0
		var dy := 1.0 if corner < 2 else -1.0
		var s := RES_SCALE
		var w := int(KNUCKLE_SIZE.x * s)
		var c := Vector2(w, w) * 0.5
		var p := UiPaint.new(w, w)
		var r := w * 0.5
		p.blob(c.x + dx * r * 0.3, c.y + dy * r * 0.3, r * 0.4, r * 0.4, BONE, BONE_EDGE, 8.0 * s, 0.35, 1.6, true)
		p.blob(c.x - dx * r * 0.08, c.y + dy * r * 0.46, r * 0.34, r * 0.32, BONE, BONE_EDGE, 8.0 * s, 0.35, 1.6, true)
		p.blob(c.x + dx * r * 0.46, c.y - dy * r * 0.08, r * 0.32, r * 0.34, BONE, BONE_EDGE, 8.0 * s, 0.35, 1.6, true)
		p.blob(c.x, c.y, r * 0.52, r * 0.52, BONE_HI, BONE_EDGE, 13.0 * s, 0.4, 1.8, true)
		# Sinew wrapped round it, dried dark.
		var pts := PackedVector2Array()
		var radii := PackedFloat32Array()
		for i in 9:
			var a := lerpf(-0.5, 2.1, i / 8.0)
			var v := Vector2.from_angle(a) * r * (0.5 + 0.05 * sin(i * 2.0))
			pts.append(c + Vector2(v.x * dx, v.y * dy))
			radii.append(2.4 * s)
		p.tube(pts, radii, Color(0.3, 0.1, 0.08), Color(0.18, 0.05, 0.04), 3.0 * s, 0.7, 1.0)
		_age(p, 23 + corner, c.x, c.y, w)
		return p)


## A proper skull, from the front (no jaw: see jaw()): a big cranium narrowing
## at the temples, a heavy brow, deep orbits with a faint ember far inside, a
## heart-shaped nasal hole, cheekbones, a row of uneven upper teeth (one
## gone), sutures and a crack.
static func skull() -> Array:
	return _lit("bone_skull", func() -> UiPaint:
		var s := RES_SCALE
		var w := int(SKULL_SIZE.x * s)
		var h := int(SKULL_SIZE.y * s)
		var p := UiPaint.new(w, h)
		var cx := w * 0.5
		var u := w / 96.0  # Units of the 96-wide drawing.
		p.blob(cx, 40 * u, 39 * u, 37 * u, BONE, BONE_EDGE, 16.0 * s, 0.3, 2.0)  # Cranium.
		p.blob(cx, 70 * u, 35 * u, 28 * u, BONE, BONE_EDGE, 12.0 * s, 0.3, 2.0, true)  # Face.
		for sgn: float in [-1.0, 1.0]:
			p.blob(cx + sgn * 29 * u, 75 * u, 10 * u, 7 * u, BONE_HI, BONE_EDGE, 9.0 * s, 0.35, 1.2, true)  # Cheekbones.
			p.blob(cx + sgn * 37 * u, 57 * u, 5 * u, 12 * u, BONE_EDGE, BONE_EDGE, -5.0 * s, 0.1, 0.0)  # Temples.
		p.blob(cx, 85 * u, 21 * u, 11 * u, BONE, BONE_EDGE, 9.0 * s, 0.3, 1.2, true)  # Maxilla.
		p.blob(cx, 48 * u, 33 * u, 5 * u, BONE_HI, BONE, 6.0 * s, 0.35, 0.0, true)  # Brow.
		for sgn: float in [-1.0, 1.0]:
			var eye := Vector2(cx + sgn * 16 * u, 60 * u)
			p.blob(eye.x, eye.y, 14 * u, 12.5 * u, BONE_EDGE.darkened(0.5), BONE_EDGE, -10.0 * s, 0.0, 0.0)
			p.blob(eye.x + sgn * 1.0 * u, eye.y + 1.0 * u, 11.5 * u, 10 * u, DARK, DARK, -16.0 * s, 0.0, 0.0)
			p.blob(eye.x + sgn * 1.5 * u, eye.y + 2.5 * u, 2.4 * u, 2.0 * u, Color(0.16, 0.03, 0.015), DARK, 0.0, 0.0, 0.0)
		p.blob(cx, 76 * u, 5.5 * u, 7.5 * u, DARK, BONE_EDGE.darkened(0.4), -8.0 * s, 0.0, 0.8)  # Nasal hole.
		p.blob(cx, 73 * u, 2.0 * u, 3.5 * u, BONE_EDGE, BONE_EDGE, 2.0 * s, 0.1, 0.0)  # Its septum.
		# Upper teeth: uneven, long, one gone.
		for t in 8:
			var tx := cx + (t - 3.5) * 4.6 * u
			if t == 5:
				p.blob(tx, 95 * u, 2.0 * u, 3.0 * u, DARK, DARK, -2.0 * s, 0.0, 0.0)
				continue
			var long := 5.0 + 1.6 * float((t * 7) % 3)
			p.blob(tx, (93 + long * 0.5) * u, 2.1 * u, long * u * 0.55, Color(0.74, 0.68, 0.52), BONE_EDGE, 3.5 * s, 0.45, 0.8)
		# Sutures and a crack.
		var suture := PackedVector2Array()
		for i in 15:
			var x := lerpf(cx - 36 * u, cx + 36 * u, i / 14.0)
			suture.append(Vector2(x, (20 + 4.0 * pow(absf(x - cx) / (36 * u), 2.0) * 3.0 + (2.0 if i % 2 == 0 else -1.0)) * u))
		p.groove(suture, 0.9 * s, 1.8 * s, GRIME, 0.3)
		p.groove(PackedVector2Array([Vector2(cx + 12 * u, 6 * u), Vector2(cx + 9 * u, 16 * u), Vector2(cx + 14 * u, 24 * u),
				Vector2(cx + 8 * u, 34 * u), Vector2(cx + 11 * u, 42 * u)]), 1.1 * s, 3.0 * s, DARK, 0.6)
		_age(p, 37, cx, 44 * u, w)
		return p)


## The skull's lower jaw, with a few lower teeth (it shifts a little).
static func jaw() -> Array:
	return _lit("bone_jaw", func() -> UiPaint:
		var s := RES_SCALE
		var w := int(JAW_SIZE.x * s)
		var h := int(JAW_SIZE.y * s)
		var p := UiPaint.new(w, h)
		var u := w / 70.0
		p.tube(PackedVector2Array([Vector2(5 * u, 4 * u), Vector2(10 * u, 20 * u), Vector2(24 * u, 30 * u), Vector2(46 * u, 30 * u),
				Vector2(60 * u, 20 * u), Vector2(65 * u, 4 * u)]), PackedFloat32Array([4 * u, 5 * u, 6 * u, 6 * u, 5 * u, 4 * u]),
				BONE, BONE_EDGE, 8.0 * s, 0.35, 1.6)
		p.blob(35 * u, 24 * u, 15 * u, 8 * u, BONE, BONE_EDGE, 8.0 * s, 0.3, 1.4, true)  # Chin.
		for t in 6:
			if t == 1:
				continue
			var tx := 35 * u + (t - 2.5) * 4.4 * u
			p.blob(tx, 16 * u, 2.0 * u, 4.0 * u, Color(0.7, 0.64, 0.49), BONE_EDGE, 3.0 * s, 0.45, 0.8)
		_age(p, 41, 35 * u, 20 * u, w)
		return p)


## Grime in the pores, a few dark stains and fine grit.
static func _age(p: UiPaint, p_seed: int, cx: float, cy: float, extent: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = p_seed
	for i in 4:
		var at := Vector2(cx + rng.randf_range(-0.45, 0.45) * extent, cy + rng.randf_range(-0.3, 0.3) * extent * 0.5)
		var i0 := clampi(int(at.y), 0, p.h - 1) * p.w + clampi(int(at.x), 0, p.w - 1)
		if p.alpha[i0] <= 0.0:
			continue
		var r := rng.randf_range(0.03, 0.07) * extent
		for y in range(maxi(int(at.y - r), 0), mini(int(at.y + r) + 1, p.h)):
			for x in range(maxi(int(at.x - r), 0), mini(int(at.x + r) + 1, p.w)):
				var j := y * p.w + x
				var k := 1.0 - Vector2(x, y).distance_to(at) / r
				if k > 0.0 and p.alpha[j] > 0.0:
					p.color[j] = p.color[j].lerp(GRIME, 0.35 * k)
	p.grit(p_seed, 0.13, 0.4, 0.3)


static func _lit(key: String, paint: Callable) -> Array:
	if _cache.has(key):
		return _cache[key]
	var disk := UiCache.fetch_lit(key)
	if disk.is_empty():
		disk = UiCache.keep_lit(key, paint.call())
	_cache[key] = disk
	return disk
