class_name UiOrnaments
extends RefCounted
## Ornaments for the UI frames (after grimdark ARPG HUDs: Jacob wants more
## light, detail, skulls, little runes and blood). Painted in code at full
## screen resolution (UiPaint, high fidelity Phase 4; were pixel art), cached:
## iron corner brackets, curled scrollwork, a round medallion (the close
## button), Elder Futhark runes cut into the iron (single runes on a stud and a tiling
## strip in an iron groove; Jacob: carved, not neon), and blood splatters.
## Sizes are in the old art units (UiFrames.SCALE screen pixels each).

const RUNE := Color(0.42, 0.05, 0.05)  # Dried blood deep in the cut runes.

const U := UiFrames.SCALE

static var _cache: Dictionary = {}


## A heavy iron bracket over a frame corner: an L of riveted iron with a spike
## pointing out of the corner. `corner`: 0 top left, 1 top right, 2 bottom
## left, 3 bottom right. Painted mirrored, so the light stays top left.
static func bracket(corner: int) -> Texture2D:
	var key := StringName("bracket%d" % corner)
	if _cache.has(key):
		return _cache[key]
	var disk := UiCache.fetch("orn_" + key)
	if disk != null:
		_cache[key] = disk
		return disk
	var s := 18 * U
	var p := UiPaint.new(s, s)
	var flip_x := corner == 1 or corner == 3
	var flip_y := corner >= 2
	var at := func(v: Vector2) -> Vector2:
		return Vector2(s - v.x if flip_x else v.x, s - v.y if flip_y else v.y)
	var grain := UiPaint.TileNoise.new(s, s, 92, 0.3, 2)
	var mottle := UiPaint.TileNoise.new(s, s, 93, 0.05, 3)
	var bar := 4.0 * U  # Thickness of the arms.
	for y in s:
		for x in s:
			var q: Vector2 = at.call(Vector2(x + 0.5, y + 0.5))  # In the top-left design.
			# Two arms, tapering toward their ends.
			var top_len := s - 3.0 * U - q.y * 0.5
			var d := maxf(UiPaint.rect_inside(q.x, q.y, 3 * U, 3 * U, top_len, bar, 3.0),
					UiPaint.rect_inside(q.x, q.y, 3 * U, 3 * U, bar, s - 3.0 * U - q.x * 0.5, 3.0))
			if d <= -0.5:
				continue
			var g := grain.at(x, y)
			var c := UiFrames.IRON_LIGHT * (0.8 + 0.4 * mottle.at(x, y)) * (0.92 + 0.16 * g)
			var t := clampf((d - 2.0) / 5.0, 0.0, 1.0)
			c = c.lerp(UiFrames.IRON_EDGE.lerp(UiFrames.BONE_LIGHT, 0.2), 0.5 * (1.0 - t) * mottle.at(x + 40, y))
			if mottle.at(x + 90, y + 20) > 0.68:  # Rust spots.
				c = c.lerp(UiFrames.RUST, 0.7)
			if d < 2.0:
				c = UiFrames.OUTLINE
			p.put(y * s + x, c, t * t * (3.0 - 2.0 * t) * 4.0 + (g - 0.5) * 0.2, 0.35, clampf(d + 0.5, 0.0, 1.0))
	for r in [Vector2(5.5, 5.5), Vector2(11.5, 5.0), Vector2(5.0, 11.5)]:  # Rivets.
		var v: Vector2 = at.call(r * U)
		p.dome(v.x, v.y, 1.2 * U, UiFrames.BONE_LIGHT.darkened(0.2), 2.5, 0.6, 1.5)
	var tip: Vector2 = at.call(Vector2(0.4, 0.4) * U)
	var root: Vector2 = at.call(Vector2(4.5, 4.5) * U)
	p.tube(PackedVector2Array([root, tip]), PackedFloat32Array([1.6 * U, 0.2 * U]), UiFrames.IRON_EDGE, UiFrames.BONE_LIGHT, 3.0, 0.5, 1.5)
	_cache[key] = UiCache.keep("orn_" + key, p)
	return _cache[key]


## Curled iron scrollwork to flank a title: the curl on the outside, a tail
## reaching in. `flip`: the right-hand one (tail pointing left).
static func scroll(flip: bool) -> Texture2D:
	var key := StringName("scroll%s" % flip)
	if _cache.has(key):
		return _cache[key]
	var disk := UiCache.fetch("orn_" + key)
	if disk != null:
		_cache[key] = disk
		return disk
	var w := 22 * U
	var h := 14 * U
	var p := UiPaint.new(w, h)
	var pts := PackedVector2Array()
	var radii := PackedFloat32Array()
	var n := 40
	for i in n:  # A spiral round (6, 7), tightening.
		var t := i / float(n - 1)
		var angle := PI * 0.5 + t * TAU * 1.15
		pts.append(Vector2(6.0, 7.0) + Vector2.from_angle(angle) * lerpf(5.0, 1.2, t))
		radii.append(lerpf(1.0, 0.75, t) * U)
	pts.reverse()
	radii.reverse()
	for i in range(1, 16):  # The tail: out from the curl's bottom, thinning, curving up at the end.
		var t := i / 15.0
		pts.append(Vector2(6.0 + t * 15.0, 12.0 - t * t * 4.0))
		radii.append(lerpf(1.0, 0.45, t) * U)
	for i in pts.size():
		var v := pts[i] * U
		pts[i] = Vector2(w - v.x, v.y) if flip else v
	p.tube(pts, radii, UiFrames.IRON_LIGHT, UiFrames.IRON_EDGE, 3.0, 0.45, 1.5)
	var eye := Vector2(6.0, 7.0) * U
	p.dome(w - eye.x if flip else eye.x, eye.y, 0.9 * U, UiFrames.BLOOD_WET.darkened(0.2), 2.0, 1.0, 1.0)  # A drop of blood in the curl.
	p.grit(97, 0.3)
	_cache[key] = UiCache.keep("orn_" + key, p)
	return _cache[key]


## A round iron medallion with studs, a wet blood centre and a bone X (the
## close button). `state`: &"normal", &"hover" or &"pressed".
static func medallion(state: StringName) -> Texture2D:
	var key := StringName("medallion_" + state)
	if _cache.has(key):
		return _cache[key]
	var disk := UiCache.fetch("orn_" + key)
	if disk != null:
		_cache[key] = disk
		return disk
	var s := 17 * U
	var p := UiPaint.new(s, s)
	var c := Vector2(s, s) * 0.5
	var hover := state == &"hover"
	var pressed := state == &"pressed"
	var iron := UiFrames.IRON_LIGHT.lightened(0.15) if hover else UiFrames.IRON_LIGHT
	var grain := UiPaint.TileNoise.new(s, s, 98, 0.3, 2)
	var ring_in := 5.0 * U
	var ring_out := 8.0 * U
	for y in s:
		for x in s:
			var r := Vector2(x + 0.5, y + 0.5).distance_to(c)
			if r > ring_out + 0.5:
				continue
			var i := y * s + x
			var g := grain.at(x, y)
			if r > ring_in:  # The iron ring: a rounded torus.
				var k := sqrt(maxf(1.0 - pow((r - (ring_in + ring_out) * 0.5) / ((ring_out - ring_in) * 0.5), 2.0), 0.0))
				var col := iron * (0.9 + 0.2 * g)
				if r > ring_out - 2.0:
					col = UiFrames.OUTLINE
				p.put(i, col, 4.0 * k + (g - 0.5) * 0.2, 0.45, clampf(ring_out + 0.5 - r, 0.0, 1.0))
			else:  # The blood centre: a wet dome, sunk a little when pressed.
				var k := sqrt(maxf(1.0 - pow(r / ring_in, 2.0), 0.0))
				var col := UiFrames.BLOOD_DARK.lerp(UiFrames.BLOOD, k)
				if pressed:
					col = col.darkened(0.35)
				if r > ring_in - 1.5:
					col = UiFrames.OUTLINE
				p.put(i, col, (1.0 if pressed else 2.5) * k, 1.0, 1.0)
	for i in 8:  # Studs round the ring.
		var v := c + Vector2.from_angle(i * TAU / 8.0 + PI / 8.0) * 6.5 * U
		p.dome(v.x, v.y, 0.75 * U, UiFrames.BONE_LIGHT.darkened(0.25), 2.0, 0.5, 1.0)
	var shift := Vector2(0, 1.5) if pressed else Vector2.ZERO
	for d in [Vector2(1, 1), Vector2(1, -1)]:  # The bone X.
		var a: Vector2 = c - d * 2.4 * U + shift
		var b: Vector2 = c + d * 2.4 * U + shift
		p.tube(PackedVector2Array([a, b]), PackedFloat32Array([0.75 * U, 0.75 * U]), UiFrames.BONE_LIGHT, UiFrames.BONE, 3.5, 0.35, 1.5)
	_cache[key] = UiCache.keep("orn_" + key, p)
	return _cache[key]


## The Elder Futhark, in order (Jacob: the Pure faction is Norse; runes run
## through the whole game, and later the Pure tattoos use the same set). Each
## rune is a list of polylines in a 5 x 7 cell (x 0..4, y 0..6, y down), all
## straight strokes, made for carving.
const FUTHARK := [
	[[Vector2(1, 0), Vector2(1, 6)], [Vector2(1, 2), Vector2(4, 0)], [Vector2(1, 4), Vector2(4, 2)]],  # ᚠ fehu
	[[Vector2(1, 6), Vector2(1, 0), Vector2(4, 2), Vector2(4, 6)]],  # ᚢ uruz
	[[Vector2(1, 0), Vector2(1, 6)], [Vector2(1, 1.5), Vector2(3.5, 3), Vector2(1, 4.5)]],  # ᚦ thurisaz
	[[Vector2(1, 0), Vector2(1, 6)], [Vector2(1, 0), Vector2(4, 2)], [Vector2(1, 2), Vector2(4, 4)]],  # ᚨ ansuz
	[[Vector2(1, 0), Vector2(1, 6)], [Vector2(1, 0), Vector2(3.5, 1.5), Vector2(1, 3), Vector2(4, 6)]],  # ᚱ raidho
	[[Vector2(4, 1), Vector2(1, 3), Vector2(4, 5)]],  # ᚲ kaunan
	[[Vector2(0, 1), Vector2(4, 5)], [Vector2(4, 1), Vector2(0, 5)]],  # ᚷ gebo
	[[Vector2(1, 0), Vector2(1, 6)], [Vector2(1, 0), Vector2(3.5, 1.5), Vector2(1, 3)]],  # ᚹ wunjo
	[[Vector2(0.5, 0), Vector2(0.5, 6)], [Vector2(3.5, 0), Vector2(3.5, 6)], [Vector2(0.5, 2), Vector2(3.5, 4)]],  # ᚺ hagalaz
	[[Vector2(2, 0), Vector2(2, 6)], [Vector2(0.5, 2), Vector2(3.5, 4)]],  # ᚾ naudiz
	[[Vector2(2, 0), Vector2(2, 6)]],  # ᛁ isaz
	[[Vector2(2, 0.5), Vector2(0.5, 2), Vector2(2, 3.5)], [Vector2(2.5, 2.5), Vector2(4, 4), Vector2(2.5, 5.5)]],  # ᛃ jera
	[[Vector2(2, 0), Vector2(2, 6)], [Vector2(2, 0), Vector2(3.5, 1.5)], [Vector2(2, 6), Vector2(0.5, 4.5)]],  # ᛇ eihwaz
	[[Vector2(1, 0), Vector2(1, 6)], [Vector2(1, 0.5), Vector2(3.5, 2), Vector2(3.5, 0.3)],
		[Vector2(1, 5.5), Vector2(3.5, 4), Vector2(3.5, 5.7)]],  # ᛈ perth
	[[Vector2(2, 0), Vector2(2, 6)], [Vector2(2, 2.5), Vector2(0, 0.5)], [Vector2(2, 2.5), Vector2(4, 0.5)]],  # ᛉ algiz
	[[Vector2(3.5, 0), Vector2(0.5, 2.5), Vector2(3.5, 3.5), Vector2(0.5, 6)]],  # ᛊ sowilo
	[[Vector2(2, 0), Vector2(2, 6)], [Vector2(0, 2), Vector2(2, 0), Vector2(4, 2)]],  # ᛏ tiwaz
	[[Vector2(1, 0), Vector2(1, 6)], [Vector2(1, 0), Vector2(3.5, 1.5), Vector2(1, 3), Vector2(3.5, 4.5), Vector2(1, 6)]],  # ᛒ berkanan
	[[Vector2(0.5, 6), Vector2(0.5, 0), Vector2(2, 2), Vector2(3.5, 0), Vector2(3.5, 6)]],  # ᛖ ehwaz
	[[Vector2(0.5, 6), Vector2(0.5, 0), Vector2(3.5, 2.5)], [Vector2(3.5, 6), Vector2(3.5, 0), Vector2(0.5, 2.5)]],  # ᛗ mannaz
	[[Vector2(1, 0), Vector2(1, 6)], [Vector2(1, 0), Vector2(3.5, 2)]],  # ᛚ laguz
	[[Vector2(2, 1), Vector2(4, 3), Vector2(2, 5), Vector2(0, 3), Vector2(2, 1)]],  # ᛜ ingwaz
	[[Vector2(0.5, 1), Vector2(0.5, 5), Vector2(3.5, 1), Vector2(3.5, 5), Vector2(0.5, 1)]],  # ᛞ dagaz
	[[Vector2(2, 0.5), Vector2(3.8, 2.5), Vector2(0.5, 6)], [Vector2(2, 0.5), Vector2(0.2, 2.5), Vector2(3.5, 6)]],  # ᛟ othala
]


## The strokes of one rune (`p_seed` picks one of the 24), as polylines.
static func _rune_strokes(p_seed: int) -> Array[PackedVector2Array]:
	var rng := RandomNumberGenerator.new()
	rng.seed = p_seed * 7919 + 13
	var out: Array[PackedVector2Array] = []
	for stroke: Array in FUTHARK[rng.randi() % FUTHARK.size()]:
		out.append(PackedVector2Array(stroke))
	return out


## Cuts a rune into the iron: its cell's top left at `at` (pixels), each cell
## unit `unit` pixels. Grooves with steep walls (the light catches the lower
## wall, the upper one is in shadow) and dried blood deep in the cut.
static func _carve_rune(p: UiPaint, at: Vector2, unit: float, p_seed: int) -> void:
	for stroke in _rune_strokes(p_seed):
		var pts := PackedVector2Array()
		for v in stroke:
			pts.append(at + (v + Vector2(0.5, 0.5)) * unit)
		p.groove(pts, unit * 0.55, 5.0, RUNE, 0.45)


## A single rune cut into a dark iron stud (the icon of an empty skill spot).
static func rune(p_seed: int) -> Texture2D:
	var key := StringName("rune%d" % p_seed)
	if _cache.has(key):
		return _cache[key]
	var disk := UiCache.fetch("orn_" + key)
	if disk != null:
		_cache[key] = disk
		return disk
	var p := UiPaint.new(11 * U, 13 * U)
	p.plate(0, 70 + p_seed, UiFrames.IRON, true, 0.15, false, true, 6.0, 6.0)
	_carve_rune(p, Vector2(3, 3) * U, U, p_seed)
	_cache[key] = UiCache.keep("orn_" + key, p)
	return _cache[key]


## A strip of runes cut into an iron groove, to tile sideways (TextureRect,
## STRETCH_TILE): 8 runes, one every 8 units, a stud between them.
static func rune_strip(p_seed: int) -> Texture2D:
	var key := StringName("strip%d" % p_seed)
	if _cache.has(key):
		return _cache[key]
	var disk := UiCache.fetch("orn_" + key)
	if disk != null:
		_cache[key] = disk
		return disk
	var p := UiPaint.new(64 * U, 11 * U)
	p.plate(0, 80 + p_seed, UiFrames.IRON_DARK.lerp(UiFrames.IRON, 0.5), false, 0.0, false, false, 6.0)
	for i in 8:
		_carve_rune(p, Vector2(i * 8 + 2, 2) * U, U, p_seed * 10 + i)
		p.dome((i * 8 + 6.5) * U, 5.5 * U, 0.6 * U, UiFrames.IRON_EDGE, 1.5, 0.5, 1.0)
	_cache[key] = UiCache.keep("orn_" + key, p)
	return _cache[key]


## A blood splatter: a wet blob, smaller lumps and a spray of drops flung one
## way, dark at the edges with a wet shine (decals over the frames).
static func splatter(p_seed: int) -> Texture2D:
	var key := StringName("splat%d" % p_seed)
	if _cache.has(key):
		return _cache[key]
	var disk := UiCache.fetch("orn_" + key)
	if disk != null:
		_cache[key] = disk
		return disk
	var p := UiPaint.new(26 * U, 18 * U)
	var rng := RandomNumberGenerator.new()
	rng.seed = p_seed * 31 + 5
	var centre := Vector2(rng.randf_range(8.0, 11.0), rng.randf_range(7.0, 10.0))
	var dir := Vector2.from_angle(rng.randf_range(-0.6, 0.6))
	var blobs: Array = [[centre, rng.randf_range(2.6, 3.6)]]
	for i in rng.randi_range(3, 5):  # Lumps round the main blob.
		blobs.append([centre + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(1.5, 3.0), rng.randf_range(1.2, 2.0)])
	for i in rng.randi_range(5, 8):  # Drops flung away along `dir`.
		var t := rng.randf_range(5.0, 13.0)
		blobs.append([centre + dir * t + dir.orthogonal() * rng.randf_range(-3.0, 3.0), rng.randf_range(0.5, 1.1) * (1.2 - t / 14.0)])
	for blob in blobs:
		var v: Vector2 = blob[0] * U
		var r: float = blob[1] * U
		p.blob(v.x, v.y, r, r * rng.randf_range(0.8, 1.0), UiFrames.BLOOD, UiFrames.BLOOD_DARK,
				minf(r * 0.35, 3.5), 1.0, 0.0, true)
	_cache[key] = UiCache.keep("orn_" + key, p)
	return _cache[key]


## A strand of raw sinew sagging between two iron staples (biomass over the
## frames), `length` pixels long, a few fibres twisting along it.
static func sinew(length: int, p_seed: int) -> Texture2D:
	var key := StringName("sinew%d_%d" % [length, p_seed])
	if _cache.has(key):
		return _cache[key]
	var disk := UiCache.fetch("orn_" + key)
	if disk != null:
		_cache[key] = disk
		return disk
	var h := 36
	var p := UiPaint.new(length, h)
	var rng := RandomNumberGenerator.new()
	rng.seed = p_seed
	var sag := rng.randf_range(8.0, 14.0)
	var a := Vector2(8, 10)
	var b := Vector2(length - 8, 10)
	for f in 3:  # Fibres, twisting round each other.
		var pts := PackedVector2Array()
		var radii := PackedFloat32Array()
		for k in 17:
			var t := k / 16.0
			var q := a.lerp(b, t) + Vector2(0, sag * sin(PI * t) + sin(t * 14.0 + f * 2.1) * 1.6)
			pts.append(q)
			radii.append(lerpf(2.6, 1.6, sin(PI * t)) * (1.0 if f == 0 else 0.7))
		var raw := Color(0.62, 0.17, 0.14).darkened(0.15 * f)
		p.tube(pts, radii, raw, raw.lightened(0.15), 2.5, 0.8, 1.0 if f == 0 else 0.0)
	for end in [a, b]:  # Staples.
		p.tube(PackedVector2Array([end + Vector2(-6, -4), end + Vector2(6, 4)]), PackedFloat32Array([2.0, 2.0]),
				UiFrames.IRON_LIGHT, UiFrames.IRON_EDGE, 2.5, 0.7, 1.2)
		p.dome(end.x - 6, end.y - 4, 2.4, UiFrames.IRON_EDGE, 1.5, 0.6, 1.0)
		p.dome(end.x + 6, end.y + 4, 2.4, UiFrames.IRON_EDGE, 1.5, 0.6, 1.0)
	_cache[key] = UiCache.keep("orn_" + key, p)
	return _cache[key]
