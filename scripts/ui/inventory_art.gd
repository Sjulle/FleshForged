class_name InventoryArt
extends RefCounted
## Painted art for the inventory screen (UiPaint, cached like the rest of the
## UI). Two looks (Jacob): the Gear tab a classic ARPG inventory (recessed iron
## cells, riveted iron slot frames sunk in dark leather); the Body tab an
## operation on a temple altar (stone slot frames stained with blood, wet
## flesh cells, iron surgical tools and candles round the slab).

const STEEL := Color(0.5, 0.52, 0.55)
const STEEL_DARK := Color(0.26, 0.27, 0.29)
const STONE := Color(0.27, 0.27, 0.255)
const WAX := Color(0.82, 0.76, 0.6)
const BONE := UiFrames.BONE
const BLOOD := UiFrames.BLOOD
const BLOOD_DARK := UiFrames.BLOOD_DARK

static var _cache := {}


## A backpack cell (64 px, drawn per cell): `body` a wet flesh pocket, else
## recessed black iron.
static func cell(body: bool) -> Texture2D:
	return _painted("cell_body" if body else "cell_gear", func() -> UiPaint:
		var p := UiPaint.new(64, 64)
		if body:
			p.plate(0, 41, Color(0.13, 0.04, 0.038), false, 0.0, false, true, 7.0, 4.0)
			_stain(p, 43, BLOOD_DARK, 0.3, 0.75, 0.04)
			for i in p.w * p.h:
				p.shine[i] = maxf(p.shine[i], 0.55)
		else:
			p.plate(0, 31, Color(0.075, 0.07, 0.068), false, 0.0, false, true, 6.0, 3.0)
		p.grit(7 if body else 5, 0.18, 0.4)
		return p)


## A slot frame as a 9-slice style (margin 18): riveted iron round dark
## leather (gear), or bloody stone round raw flesh (body).
static func slot_style(body: bool, lit: bool = false) -> StyleBoxTexture:
	var key := "slot_%s%s" % ["body" if body else "gear", "_lit" if lit else ""]
	if _cache.has(key + "_style"):
		return _cache[key + "_style"]
	var tex := _painted(key, func() -> UiPaint:
		var p := UiPaint.new(96, 96)
		var rim := Color(0.3, 0.29, 0.27) if body else UiFrames.IRON_LIGHT
		if lit:
			rim = rim.lerp(UiFrames.BLOOD_WET if body else Color(0.75, 0.6, 0.35), 0.45)
		p.plate(18, 11 if body else 13, rim, true, 0.0 if body else 0.35, not body, true, 6.0, 6.0)
		var inner := Color(0.16, 0.035, 0.035) if body else Color(0.045, 0.04, 0.038)
		var noise := UiPaint.TileNoise.new(60, 60, 17, 0.12, 2)
		for y in p.h:
			for x in p.w:
				var d := UiPaint.rect_inside(x + 0.5, y + 0.5, 13, 13, 70, 70, 4.0)
				if d <= -1.0:
					continue
				var i := y * p.w + x
				var k := clampf(d + 1.0, 0.0, 1.0)
				var t := clampf(d / 6.0, 0.0, 1.0)
				var c := inner * (0.8 + 0.4 * noise.at(x, y))
				var sh := 0.6 if body else 0.05
				p.put(i, c, -4.0 * t * t * (3.0 - 2.0 * t), sh, k)
		if body:
			_stain(p, 19, BLOOD, 0.3, 0.85, 0.05)
		p.grit(23, 0.16, 0.5 if body else 0.25)
		return p)
	var style := StyleBoxTexture.new()
	style.texture = tex
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		style.set_texture_margin(side, 18)
	_cache[key + "_style"] = style
	return style


## A bone saw (lying sideways, teeth down): a bone handle, a broad steel blade
## with a toothed edge, rust, blood on the teeth.
static func bone_saw() -> Texture2D:
	return _painted("tool_saw", func() -> UiPaint:
		var p := UiPaint.new(260, 100)
		var blade := PackedVector2Array([Vector2(80, 26), Vector2(246, 34), Vector2(252, 44)])
		var x := 250.0
		while x > 84.0:  # Teeth along the bottom, right to left.
			blade.append(Vector2(x, 66))
			blade.append(Vector2(x - 3.5, 73))
			x -= 7.0
		blade.append(Vector2(80, 70))
		_poly(p, blade, STEEL, 2.5, 0.85, 5.0)
		p.groove(PackedVector2Array([Vector2(92, 38), Vector2(236, 44)]), 1.6, 1.2, BLOOD_DARK, 0.0)
		_stain(p, 61, UiFrames.RUST, 0.5, 0.15, 0.03)
		_stain(p, 67, BLOOD, 0.35, 0.9, 0.05, func(px: int, py: int) -> float: return clampf((py - 48.0) / 20.0, 0.0, 1.0))
		p.tube(PackedVector2Array([Vector2(10, 62), Vector2(44, 56), Vector2(84, 48)]),
				PackedFloat32Array([11.0, 9.0, 10.0]), UiFrames.BONE_DARK, BONE, 5.0, 0.35)
		p.blob(12, 63, 12, 13, BONE, UiFrames.BONE_DARK, 5.0, 0.3)  # The knuckle at the end.
		for v in [Vector2(70, 50), Vector2(84, 46)]:
			p.dome(v.x, v.y, 3.2, STEEL_DARK, 2.0, 0.8)
		p.grit(69, 0.14, 0.3)
		return p)


## A scalpel: a slim steel handle, a curved bright blade, a bloody tip.
static func scalpel() -> Texture2D:
	return _painted("tool_scalpel", func() -> UiPaint:
		var p := UiPaint.new(200, 44)
		p.tube(PackedVector2Array([Vector2(8, 22), Vector2(118, 22)]), PackedFloat32Array([5.0, 6.0]),
				STEEL_DARK, STEEL, 3.0, 0.7)
		for k in 6:
			p.groove(PackedVector2Array([Vector2(24 + k * 9, 18), Vector2(24 + k * 9, 26)]), 1.0, 0.8, BLOOD_DARK, 0.0)
		var blade := PackedVector2Array([Vector2(116, 19), Vector2(150, 16), Vector2(176, 18), Vector2(192, 22),
				Vector2(170, 29), Vector2(140, 30), Vector2(116, 26)])
		_poly(p, blade, Color(0.7, 0.72, 0.75), 1.8, 1.0, 3.0)
		_stain(p, 71, BLOOD, 0.3, 0.95, 0.06, func(px: int, py: int) -> float: return clampf((px - 150.0) / 30.0, 0.0, 1.0))
		p.grit(73, 0.08)
		return p)


## Forceps: two ring handles, two long arms crossing at a pin, meeting at the tip.
static func forceps() -> Texture2D:
	return _painted("tool_forceps", func() -> UiPaint:
		var p := UiPaint.new(210, 80)
		for s in [-1.0, 1.0]:
			var ring := Vector2(18, 40 + s * 18)
			p.blob(ring.x, ring.y, 13, 11, STEEL, STEEL_DARK, 3.0, 0.8)
			p.tube(PackedVector2Array([ring + Vector2(10, -s * 4), Vector2(80, 40 - s * 2), Vector2(200, 40 + s * 1.5)]),
					PackedFloat32Array([3.5, 3.5, 2.0]), STEEL_DARK, STEEL, 2.5, 0.85)
		p.dome(80, 40, 4.5, STEEL, 2.5, 0.9)
		_stain(p, 79, BLOOD, 0.3, 0.9, 0.05, func(px: int, py: int) -> float: return clampf((px - 140.0) / 50.0, 0.0, 1.0))
		_stain(p, 81, UiFrames.RUST, 0.35, 0.1, 0.04)
		p.grit(83, 0.1)
		# The finger holes: cut the middles back out.
		for s in [-1.0, 1.0]:
			var ring := Vector2(18, 40 + s * 18)
			for y in range(int(ring.y - 6), int(ring.y + 7)):
				for x in range(int(ring.x - 7), int(ring.x + 8)):
					var q := Vector2((x + 0.5 - ring.x) / 6.0, (y + 0.5 - ring.y) / 4.6).length()
					if q < 1.0:
						p.alpha[y * p.w + x] = clampf((1.0 - q) * -6.0 + 1.0, 0.0, 1.0)
		return p)


## A meat hook: a rusty S of iron, the point bloody.
static func hook() -> Texture2D:
	return _painted("tool_hook", func() -> UiPaint:
		var p := UiPaint.new(90, 170)
		var ring := PackedVector2Array()
		var ring_r := PackedFloat32Array()
		for k in 17:  # The ring it hangs from.
			ring.append(Vector2(40, 26) + Vector2.from_angle(TAU * k / 16.0) * 14.0)
			ring_r.append(4.0)
		p.tube(ring, ring_r, STEEL_DARK, STEEL, 3.0, 0.6)
		# The shank down from the ring, round the bottom curve up to the point.
		var pts := PackedVector2Array([Vector2(40, 40), Vector2(40, 98)])
		var radii := PackedFloat32Array([4.5, 5.0])
		for k in range(1, 10):
			var a := PI - k / 9.0 * PI
			pts.append(Vector2(58, 98) + Vector2(cos(a), sin(a)) * 18.0)
			radii.append(lerpf(5.0, 2.4, k / 9.0))
		pts.append(Vector2(77, 84))
		radii.append(1.0)
		p.tube(pts, radii, STEEL_DARK, STEEL, 3.0, 0.6)
		_stain(p, 91, UiFrames.RUST, 0.55, 0.1, 0.035)
		_stain(p, 93, BLOOD, 0.4, 0.9, 0.05, func(px: int, py: int) -> float: return clampf((py - 100.0) / 40.0, 0.0, 1.0))
		p.grit(95, 0.12)
		return p)


## A candle stub on a little iron dish, wax run down its sides (the flame is
## drawn live, flickering).
static func candle() -> Texture2D:
	return _painted("candle", func() -> UiPaint:
		var p := UiPaint.new(56, 110)
		p.blob(28, 100, 26, 8, UiFrames.IRON_LIGHT, UiFrames.IRON_DARK, 3.0, 0.5)
		p.tube(PackedVector2Array([Vector2(28, 30), Vector2(28, 96)]), PackedFloat32Array([11.0, 12.0]),
				WAX, WAX.darkened(0.25), 7.0, 0.45)
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		for k in 5:  # Runs of wax.
			var x := 18.0 + rng.randf() * 20.0
			var y := 30.0 + rng.randf() * 14.0
			var length := 10.0 + rng.randf() * 30.0
			p.tube(PackedVector2Array([Vector2(x, y), Vector2(x + rng.randf_range(-2.0, 2.0), y + length)]),
					PackedFloat32Array([2.4, 3.0]), WAX.lightened(0.1), WAX, 9.0, 0.5, 0.0)
		p.blob(28, 30, 11, 4, WAX.darkened(0.15), WAX, -2.0, 0.5, 1.0)  # The melted top.
		p.tube(PackedVector2Array([Vector2(28, 30), Vector2(29, 20)]), PackedFloat32Array([1.4, 1.0]),
				Color(0.08, 0.05, 0.04), Color(0.2, 0.1, 0.05), 1.0, 0.0, 0.5)
		p.grit(97, 0.08)
		return p)


## A stone bowl of blood (wet, glossy surface).
static func bowl() -> Texture2D:
	return _painted("bowl", func() -> UiPaint:
		var p := UiPaint.new(130, 70)
		p.blob(65, 38, 60, 28, STONE.lightened(0.1), STONE.darkened(0.35), 8.0, 0.2)
		p.blob(65, 32, 48, 17, Color(0.3, 0.02, 0.03), Color(0.14, 0.01, 0.015), -3.0, 1.0, 1.0)
		p.grit(99, 0.12, 0.3)
		return p)


static func _painted(key: String, paint: Callable) -> Texture2D:
	if _cache.has(key):
		return _cache[key]
	var tex: Texture2D = UiCache.fetch("inv_" + key)
	if tex == null:
		tex = UiCache.keep("inv_" + key, paint.call())
	_cache[key] = tex
	return tex


## A filled polygon with a bevel (`bevel` pixels in from the edge rising to
## `amp`) and a dark outline.
static func _poly(p: UiPaint, pts: PackedVector2Array, c: Color, amp: float, sh: float, bevel: float,
		rim: float = 1.5) -> void:
	var box := Rect2(pts[0], Vector2.ZERO)
	for q in pts:
		box = box.expand(q)
	box = box.grow(rim + 2.0)
	for y in range(maxi(int(box.position.y), 0), mini(int(box.end.y) + 1, p.h)):
		for x in range(maxi(int(box.position.x), 0), mini(int(box.end.x) + 1, p.w)):
			var q := Vector2(x + 0.5, y + 0.5)
			var d := INF
			for k in pts.size():
				var a := pts[k]
				var b := pts[(k + 1) % pts.size()]
				d = minf(d, q.distance_to(Geometry2D.get_closest_point_to_segment(q, a, b)))
			var sd := d if Geometry2D.is_point_in_polygon(q, pts) else -d
			var i := y * p.w + x
			if rim > 0.0 and sd < 0.5 and sd > -rim - 0.5:
				p.put(i, UiFrames.OUTLINE, p.height[i] if p.alpha[i] > 0.0 else 0.0, 0.0, clampf(sd + rim + 0.5, 0.0, 1.0))
			var cov := clampf(sd + 0.5, 0.0, 1.0)
			if cov <= 0.0:
				continue
			var t := clampf(sd / bevel, 0.0, 1.0)
			p.put(i, c, amp * t * t * (3.0 - 2.0 * t), sh, cov)


## Blotches of `c` over what is painted (noise above a threshold, `amount`
## 0..1 how much is covered), `sh` their shine; `weight(x, y)` 0..1 where.
static func _stain(p: UiPaint, p_seed: int, c: Color, amount: float, sh: float, frequency: float,
		weight: Callable = Callable()) -> void:
	var n := UiPaint.TileNoise.new(p.w, p.h, p_seed, frequency, 3)
	var cut := 1.0 - amount
	for y in p.h:
		for x in p.w:
			var i := y * p.w + x
			if p.alpha[i] <= 0.0:
				continue
			var k := smoothstep(cut, cut + 0.12, n.at(x, y))
			if weight.is_valid():
				k *= weight.call(x, y)
			if k <= 0.0:
				continue
			p.color[i] = p.color[i].lerp(c, k * 0.85)
			p.shine[i] = lerpf(p.shine[i], sh, k)
			p.height[i] += k * 0.6
