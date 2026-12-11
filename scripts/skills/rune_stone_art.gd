class_name RuneStoneArt
extends RefCounted
## Echo Rune's stone (Jacob, 2026-12-10: carved into the floor as stone, a faint
## blue glow from the cracks, lighting up when it casts; the picker icon juiced
## like the other skill icons). A round, chipped flagstone with the Futhark rune
## jera (what comes back) cut deep into it and hairline cracks running out from
## the rune; only the cuts and cracks glow. Painted on UiPaint, like the skill
## icons; the floor version also gets a mask for its shader
## (shaders/rune_stone.gdshader).

## Which Futhark rune (UiOrnaments.FUTHARK): jera.
const GLYPH := 11
const STONE_DARK := Color(0.13, 0.14, 0.16)
const STONE_LIGHT := Color(0.3, 0.31, 0.33)
const GROOVE := Color(0.02, 0.05, 0.08)
const GLOW := Color(0.35, 0.85, 1.0)
const GLOW_HOT := Color(0.85, 0.98, 1.0)
## Floor texture size (pixels).
const FLOOR_SIZE := 192
## Rune size and the cut widths, as parts of the stone's radius.
const RUNE_UNIT := 0.165
const RUNE_HALF := 0.075
const CRACK_HALF := 0.022

static var _floor_stone: Texture2D
static var _floor_mask: Texture2D


## The glowing lines in stone space (the stone's middle at 0, its rim at
## radius 1): the rune's strokes, then the cracks. Each is {points, half
## (width, part of the radius), from, to (when it lights while carving, 0..1)}.
static func lines() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var strokes: Array = UiOrnaments.FUTHARK[GLYPH]
	var ends: Array[Vector2] = []
	for s in strokes.size():
		var points := PackedVector2Array()
		for q: Vector2 in strokes[s]:
			points.append((q - Vector2(2.0, 3.0)) * RUNE_UNIT)
		ends.append(points[0])
		ends.append(points[points.size() - 1])
		out.append({"points": points, "half": RUNE_HALF, "from": 0.75 * s / strokes.size(), "to": 0.75 * (s + 1) / strokes.size()})
	# Cracks running out all round from the rune toward the rim, jagged (fixed
	# seed: every rune cracks the same way, like the rune itself). Each starts
	# on the rune where it reaches furthest toward its direction.
	var rng := RandomNumberGenerator.new()
	rng.seed = 6113
	var cracks := 7
	for e in cracks:
		var dir := Vector2.RIGHT.rotated(TAU * e / cracks + rng.randf_range(-0.3, 0.3))
		var at: Vector2 = ends[0]
		for s in strokes.size():  # The rune point furthest along `dir`.
			for q: Vector2 in strokes[s]:
				var v := (q - Vector2(2.0, 3.0)) * RUNE_UNIT
				if v.dot(dir) > at.dot(dir):
					at = v
		var points := PackedVector2Array([at])
		var reach := rng.randf_range(0.6, 0.9)
		while at.length() < reach:
			dir = dir.rotated(rng.randf_range(-0.5, 0.5)).lerp(at.normalized(), 0.25).normalized()
			at += dir * rng.randf_range(0.08, 0.14)
			points.append(at)
		out.append({"points": points, "half": CRACK_HALF, "from": 0.72 + 0.04 * e / cracks, "to": 1.0})
		if e % 2 == 0 and points.size() > 2:  # A fork off some of them.
			var mid := points[1]
			var fork := PackedVector2Array([mid, mid + dir.rotated(1.1) * 0.14, mid + dir.rotated(0.7) * 0.26])
			out.append({"points": fork, "half": CRACK_HALF * 0.8, "from": 0.85, "to": 1.0})
	return out


## Paints the stone (slab, chipped rim, the rune and cracks cut in) on `p`,
## centred at `c`, `r` pixels round (`squash`: its height as a part of its
## width, for the icon's slight tilt).
static func paint_stone(p: UiPaint, c: Vector2, r: float, squash: float, p_seed: int) -> void:
	var lump := UiPaint.TileNoise.new(p.w, p.h, p_seed, 3.0 / r, 2)
	var stone := UiPaint.TileNoise.new(p.w, p.h, p_seed + 1, 0.1, 3)
	var fine := UiPaint.TileNoise.new(p.w, p.h, p_seed + 2, 0.45, 2)
	for y in p.h:
		for x in p.w:
			var v := Vector2((x + 0.5 - c.x), (y + 0.5 - c.y) / squash)
			var inside := r - v.length() + (lump.at(x, y) - 0.5) * r * 0.18  # Chipped, uneven rim.
			if inside <= -0.5:
				continue
			var g := stone.at(x, y)
			var col := STONE_DARK.lerp(STONE_LIGHT, g) * (0.85 + 0.3 * fine.at(x, y))
			var bevel := minf(inside, r * 0.12) / (r * 0.12)  # Chiselled edge sloping down.
			col = col.darkened(0.35 * (1.0 - bevel))
			if inside < 1.5:
				col = UiFrames.OUTLINE
			p.put(y * p.w + x, col, bevel * r * 0.1 + (g - 0.5) * r * 0.008, 0.1, clampf(inside + 0.5, 0.0, 1.0))
	for line in lines():
		var pts := PackedVector2Array()
		for q: Vector2 in line.points:
			pts.append(c + Vector2(q.x, q.y * squash) * r)
		var half: float = maxf(line.half * r, 0.9)
		p.groove(pts, half, half * 0.9, GROOVE, 0.8)
	p.grit(p_seed + 3, 0.05, 0.15, 0.12)


## The cuts and cracks lit up (for the icon): a hot core in each, cyan at the lips.
static func paint_glow(p: UiPaint, c: Vector2, r: float, squash: float, strength: float) -> void:
	for line in lines():
		var pts := PackedVector2Array()
		for q: Vector2 in line.points:
			pts.append(c + Vector2(q.x, q.y * squash) * r)
		var half: float = maxf(line.half * r, 0.9) * 0.85
		var hot: float = strength * (1.0 if line.half == RUNE_HALF else 0.75)
		for y in range(maxi(int(_min_y(pts) - half - 2), 0), mini(int(_max_y(pts) + half + 2), p.h)):
			for x in range(maxi(int(_min_x(pts) - half - 2), 0), mini(int(_max_x(pts) + half + 2), p.w)):
				var d := SkillIcons._to_polyline(Vector2(x + 0.5, y + 0.5), pts)
				if d > half:
					continue
				var i := y * p.w + x
				if p.alpha[i] <= 0.0:
					continue
				var k := 1.0 - d / half
				var col := GLOW.lerp(GLOW_HOT, smoothstep(0.55, 1.0, k) * hot)
				p.color[i] = p.color[i].lerp(col, smoothstep(0.0, 0.4, k) * hot)
				p.glow[i] = 1.0


## The floor rune's textures: [stone (lit colour + alpha), mask]. Mask: R = how
## much the pixel glows (the cuts and cracks), G = when it lights while being
## carved (0..1), B = the impression left once it crumbles, A = crumble noise.
static func floor_textures() -> Array[Texture2D]:
	if _floor_stone == null:
		var size := FLOOR_SIZE
		var c := Vector2(size, size) * 0.5
		var r := size * 0.46
		var p := UiPaint.new(size, size)
		paint_stone(p, c, r, 1.0, 4410)
		var stone := p.image()
		stone.generate_mipmaps()
		var mask := _mask(p, c, r)
		mask.generate_mipmaps()
		_floor_stone = ImageTexture.create_from_image(stone)
		_floor_mask = ImageTexture.create_from_image(mask)
	return [_floor_stone, _floor_mask]


static func _mask(p: UiPaint, c: Vector2, r: float) -> Image:
	var size := p.w
	var bytes := PackedByteArray()
	bytes.resize(size * size * 4)
	bytes.fill(0)
	var crumble := UiPaint.TileNoise.new(size, size, 4499, 0.06, 3)
	var glows := PackedFloat32Array()
	glows.resize(size * size)
	var orders := PackedFloat32Array()
	orders.resize(size * size)
	orders.fill(1.0)
	var cuts := PackedFloat32Array()
	cuts.resize(size * size)
	for line in lines():  # Each line only visits the pixels round it.
		var pts := PackedVector2Array()
		for v: Vector2 in line.points:
			pts.append(c + v * r)
		var half: float = maxf(line.half * r, 1.0)
		var reach := half * 1.6 + 1.0
		var strength: float = 1.0 if line.half == RUNE_HALF else 0.7
		for y in range(maxi(int(_min_y(pts) - reach), 0), mini(int(_max_y(pts) + reach) + 1, size)):
			for x in range(maxi(int(_min_x(pts) - reach), 0), mini(int(_max_x(pts) + reach) + 1, size)):
				var i := y * size + x
				var q := Vector2(x + 0.5, y + 0.5)
				var d := SkillIcons._to_polyline(q, pts)
				var k := clampf(1.0 - d / half, 0.0, 1.0)
				if k * strength > glows[i]:
					glows[i] = k * strength
					orders[i] = lerpf(line.from, line.to, _along(q, pts))
				cuts[i] = maxf(cuts[i], clampf(1.0 - d / (half * 1.6), 0.0, 1.0))
	for y in size:
		for x in size:
			var i := y * size + x
			if p.alpha[i] <= 0.0:
				continue
			var q := Vector2(x + 0.5, y + 0.5)
			var glow := glows[i]
			var order := orders[i]
			var near_cut := cuts[i]
			var from_mid := q.distance_to(c) / r
			var rim := clampf(1.0 - absf(from_mid - 0.93) / 0.07, 0.0, 1.0)  # The rim's ring stays.
			var impression := maxf(rim * 0.6, near_cut * 0.8)
			var j := i * 4
			bytes[j] = int(clampf(smoothstep(0.0, 0.6, glow), 0.0, 1.0) * 255.0)
			bytes[j + 1] = int(clampf(order, 0.0, 1.0) * 255.0)
			bytes[j + 2] = int(impression * 255.0)
			bytes[j + 3] = int(clampf(crumble.at(x, y) * 0.8 + from_mid * 0.25, 0.0, 1.0) * 255.0)  # The rim crumbles last.
	return Image.create_from_data(size, size, false, Image.FORMAT_RGBA8, bytes)


## How far along the polyline (0..1) the point nearest `q` lies.
static func _along(q: Vector2, pts: PackedVector2Array) -> float:
	var total := 0.0
	for s in pts.size() - 1:
		total += pts[s].distance_to(pts[s + 1])
	var best := INF
	var best_at := 0.0
	var walked := 0.0
	for s in pts.size() - 1:
		var a := pts[s]
		var ab := pts[s + 1] - a
		var u := clampf((q - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
		var d := q.distance_to(a + ab * u)
		if d < best:
			best = d
			best_at = walked + ab.length() * u
		walked += ab.length()
	return best_at / maxf(total, 0.0001)


static func _min_x(pts: PackedVector2Array) -> float:
	var m := INF
	for q in pts:
		m = minf(m, q.x)
	return m


static func _max_x(pts: PackedVector2Array) -> float:
	var m := -INF
	for q in pts:
		m = maxf(m, q.x)
	return m


static func _min_y(pts: PackedVector2Array) -> float:
	var m := INF
	for q in pts:
		m = minf(m, q.y)
	return m


static func _max_y(pts: PackedVector2Array) -> float:
	var m := -INF
	for q in pts:
		m = maxf(m, q.y)
	return m


static var _ring: Texture2D


## A soft bright ring (the shockwave), white on clear; the edge of a 1 m radius disc.
static func ring_texture() -> Texture2D:
	if _ring == null:
		var size := 128
		var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
		for y in size:
			for x in size:
				var d := Vector2(x + 0.5 - size * 0.5, y + 0.5 - size * 0.5).length() / (size * 0.5)
				var a := clampf(1.0 - absf(d - 0.9) / 0.1, 0.0, 1.0)
				a = maxf(a * a, clampf(1.0 - d, 0.0, 1.0) * 0.12)  # A faint fill behind the edge.
				img.set_pixel(x, y, Color(1, 1, 1, a if d <= 1.0 else 0.0))
		_ring = ImageTexture.create_from_image(img)
	return _ring
