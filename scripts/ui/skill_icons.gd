class_name SkillIcons
extends RefCounted
## Painted skill icons (Jacob: icons for the three skills we made), 128 px on
## UiPaint, lit like the frames, with a soft drop shadow so they lift off the
## iron. Shown at 64 px in the picker (painted at 2x, so they stay crisp).
## Cleave: a heavy iron cleaver with a bone grip, mid-swing, a hot slash
## trailing behind it. Multishot: three arrows fanning out, iron heads, dark
## red fletching, speed streaks. Fireball: a burning orb, white-hot core,
## flames licking back, self-lit.
## Class tabs (Jacob, 2026-12-11: the tabs are the three base classes; a set
## of rune stones like the burning one he liked): Juggernaut (STR) the strength
## rune (Uruz) with a dull ember, iron bands, cracks, old blood; Predator (DEX)
## the fire rune (Kenaz) burning, flames off the top (was the INT tab's);
## Archivist (INT) the knowledge rune (Ansuz) glowing cyan, drawn again in
## light above the stone. (The old broadsword and bow emblems are unused.)

const SIZE := 128

const IRON := Color(0.42, 0.41, 0.42)
const IRON_EDGE := Color(0.85, 0.84, 0.8)
const WOOD := Color(0.36, 0.22, 0.13)
const FLETCH := Color(0.5, 0.06, 0.06)
const SLASH_HOT := Color(1.0, 0.95, 0.85)
const SLASH_TAIL := Color(0.75, 0.12, 0.08)

static var _cache: Dictionary = {}


## The icon for `id` (skills: &"cleave", &"multishot", &"fireball"; play
## attribute tabs: &"str", &"dex", &"int"), or null.
static func icon(id: StringName) -> Texture2D:
	if _cache.has(id):
		return _cache[id]
	var disk := UiCache.fetch("icon_" + id)
	if disk != null:
		_cache[id] = disk
		return disk
	var p := UiPaint.new(SIZE, SIZE)
	match id:
		&"cleave":
			_cleave(p)
		&"multishot":
			_multishot(p)
		&"fireball":
			_fireball(p)
		&"frost_bloom":
			_frost_bloom(p)
		&"echo_rune":
			_echo_rune(p)
		&"life_flask":
			_life_flask(p)
		&"str":  # Juggernaut (Jacob: tabs are the base classes now).
			_juggernaut(p)
		&"dex":  # Predator: the burning rune stone (fire is DEX; was the INT tab's).
			_mage(p)
		&"int":  # Archivist.
			_archivist(p)
		_:
			return null
	_drop_shadow(p, Vector2i(3, 5), 3)
	_cache[id] = UiCache.keep("icon_" + id, p)
	return _cache[id]


## A crescent slash: an arc round `c`, `r` pixels out, from angle `a0` (the
## tail, thin and dark red) to `a1` (the head, thick and white hot); self-lit.
static func _slash(p: UiPaint, c: Vector2, r: float, a0: float, a1: float, width: float) -> void:
	for y in p.h:
		for x in p.w:
			var d := Vector2(x + 0.5, y + 0.5) - c
			var t := inverse_lerp(a0, a1, wrapf(d.angle() - a0, 0.0, TAU) + a0)
			if t < 0.0 or t > 1.0:
				continue
			var w := width * sin(PI * pow(t, 0.7)) * (0.35 + 0.65 * t)
			var e := absf(d.length() - r + w * 0.3) - w * 0.5  # Thicker toward the outside.
			var cov := clampf(0.5 - e, 0.0, 1.0) * smoothstep(0.0, 0.35, t)
			if cov <= 0.0:
				continue
			var k := clampf(-e / maxf(w * 0.5, 0.01), 0.0, 1.0)
			var col := SLASH_TAIL.lerp(Color(1.0, 0.55, 0.3), smoothstep(0.1, 0.55, t)).lerp(SLASH_HOT, smoothstep(0.55, 0.95, t) * (0.4 + 0.6 * k))
			var i := y * p.w + x
			p.put(i, col, 0.0, 0.0, cov * (0.55 + 0.45 * t))
			p.glow[i] = 1.0


## A heavy cleaver mid-swing, the slash trailing behind it.
static func _cleave(p: UiPaint) -> void:
	_slash(p, Vector2(58, 72), 48.0, deg_to_rad(140.0), deg_to_rad(330.0), 26.0)
	# The grip: bone, wrapped, from the swing's centre out to the blade.
	var grip_a := Vector2(40, 104)
	var grip_b := Vector2(72, 62)
	p.tube(PackedVector2Array([grip_a, grip_b]), PackedFloat32Array([4.5, 4.0]),
			UiFrames.BONE_DARK, UiFrames.BONE_LIGHT, 4.0, 0.3, 1.5)
	for k in 4:  # Leather wraps.
		var q := grip_a.lerp(grip_b, 0.15 + k * 0.12)
		var n := (grip_b - grip_a).normalized().orthogonal()
		p.tube(PackedVector2Array([q - n * 5.0, q + n * 5.0]), PackedFloat32Array([1.6, 1.6]),
				Color(0.3, 0.18, 0.1), Color(0.38, 0.24, 0.14), 5.0, 0.2, 0.8)
	p.dome(grip_a.x, grip_a.y, 5.0, UiFrames.IRON_EDGE, 4.0, 0.6, 1.5)  # Pommel.
	# The blade: a broad slab, square-ended, its edge ground bright.
	var axis := (grip_b - grip_a).normalized()
	var side := -axis.orthogonal()  # Toward the cutting edge (up and right).
	var origin := grip_b - axis * 6.0
	var grain := UiPaint.TileNoise.new(SIZE, SIZE, 401, 0.25, 2)
	var stains := UiPaint.TileNoise.new(SIZE, SIZE, 402, 0.06, 3)
	for y in p.h:
		for x in p.w:
			var q := Vector2(x + 0.5, y + 0.5) - origin
			var u := q.dot(axis)  # Along the grip.
			var v := q.dot(side)  # Out toward the edge.
			# Slab from u -6..46, v -10..36, the edge bowed.
			var bow := 5.0 * sin(clampf(u / 46.0, 0.0, 1.0) * PI)
			var d := minf(minf(u + 6.0, 46.0 - u), minf(v + 10.0, 36.0 + bow - v))
			if d <= -0.5:
				continue
			var g := grain.at(x, y)
			var edge := clampf(1.0 - (36.0 + bow - v) / 7.0, 0.0, 1.0)  # Ground edge.
			var col := IRON * 0.75 * (0.8 + 0.35 * g)
			col = col.lerp(IRON_EDGE, edge * 0.85)
			var stain := stains.at(x, y)
			if stain > 0.6 and edge < 0.3:  # Old blood dried on the flat.
				col = col.lerp(UiFrames.BLOOD_DARK, smoothstep(0.6, 0.7, stain) * 0.8)
			var hgt := minf(d, 4.0) * 0.8 - edge * 2.0 + (g - 0.5) * 0.3
			if d < 1.5:
				col = UiFrames.OUTLINE
			p.put(y * p.w + x, col, hgt, 0.7 if edge > 0.0 else 0.4, clampf(d + 0.5, 0.0, 1.0))
	p.dome(origin.x + side.x * 4.0 + axis.x * 4.0, origin.y + side.y * 4.0 + axis.y * 4.0, 3.0, UiFrames.IRON_EDGE, 2.0, 0.6, 1.2)  # Rivet.


## Three arrows fanning out toward the top right, speed streaks behind.
static func _multishot(p: UiPaint) -> void:
	var from := Vector2(18, 112)
	for k in 3:
		var dir := Vector2.from_angle(deg_to_rad(-45.0 + (k - 1) * 20.0))
		var tail := from + dir * 22.0
		var head := tail + dir * 80.0
		for s in 3:  # Speed streaks, glowing faintly.
			var off := dir.orthogonal() * (s - 1) * 3.0
			var a := tail - dir * (10.0 + s * 6.0) + off
			var b := tail + dir * 20.0 + off
			p.tube(PackedVector2Array([a, b]), PackedFloat32Array([0.3, 1.0]), Color(0.5, 0.35, 0.3, 1), SLASH_HOT, 0.0, 0.0, 0.0)
		p.tube(PackedVector2Array([tail, head - dir * 12.0]), PackedFloat32Array([3.0, 2.6]), WOOD, WOOD.lightened(0.25), 3.0, 0.25, 1.2)
		var n := dir.orthogonal()
		for f in [-1.0, 1.0]:  # Fletching: two vanes.
			var root := tail + dir * 4.0
			p.tube(PackedVector2Array([root + dir * 12.0, root, root - dir * 3.0 + n * f * 7.0]),
					PackedFloat32Array([0.8, 3.0, 1.0]), FLETCH.darkened(0.3), FLETCH, 2.0, 0.2, 1.0)
		# The head: a broad iron point.
		p.tube(PackedVector2Array([head - dir * 14.0, head]), PackedFloat32Array([5.5, 0.3]), IRON, IRON_EDGE, 4.0, 0.8, 1.4)


## A burning orb with flames licking back toward the bottom left; self-lit.
static func _fireball(p: UiPaint) -> void:
	var c := Vector2(76, 52)
	var r := 28.0
	var back := Vector2(-1, 1).normalized()  # Where the flames trail.
	var flame := UiPaint.TileNoise.new(SIZE, SIZE, 503, 0.06, 3)
	var fine := UiPaint.TileNoise.new(SIZE, SIZE, 504, 0.18, 2)
	for y in p.h:
		for x in p.w:
			var d := Vector2(x + 0.5, y + 0.5) - c
			var behind := maxf(d.normalized().dot(back), 0.0)
			var n := flame.at(x, y)
			var reach := r * (1.0 + 1.9 * pow(behind, 3.0) * (0.5 + n)) + (fine.at(x, y) - 0.5) * 8.0
			var q := d.length() / reach  # 0 centre .. 1 edge of the flames.
			if q > 1.05:
				continue
			var core := 1.0 - smoothstep(0.55, 1.0, d.length() / r)  # The orb itself: round and hot.
			var heat := maxf(clampf(1.0 - q, 0.0, 1.0) * (0.75 + 0.5 * n), core * 0.9)
			var col: Color
			if heat > 0.55:
				col = Color(1.0, 0.85, 0.5).lerp(Color(1.0, 0.98, 0.9), smoothstep(0.55, 0.85, heat))
			elif heat > 0.25:
				col = Color(0.95, 0.38, 0.08).lerp(Color(1.0, 0.85, 0.5), smoothstep(0.25, 0.55, heat))
			else:
				col = Color(0.35, 0.05, 0.03).lerp(Color(0.95, 0.38, 0.08), smoothstep(0.0, 0.25, heat))
			var i := y * p.w + x
			p.put(i, col, 0.0, 0.0, clampf((1.05 - q) * 8.0, 0.0, 1.0) * clampf(heat * 4.0 + 0.3, 0.0, 1.0))
			p.glow[i] = 1.0
	for s in 6:  # Embers flung back.
		var t := 1.3 + s * 0.22
		var e := c + back * r * t + back.orthogonal() * (sin(s * 2.3) * 10.0)
		p.dome(e.x, e.y, 1.6, Color(1.0, 0.7, 0.3), 0.0, 0.0, 0.0)
		p.glow[int(e.y) * p.w + int(e.x)] = 1.0


## Warrior: an upright broadsword, point up: a ground iron blade with a
## central fuller (old blood dried in it), an iron crossguard with knobbed
## ends, a wrapped bone grip and a round pommel.
static func _warrior(p: UiPaint) -> void:
	var cx := 64.0
	var tip := 8.0
	var base := 84.0
	var grain := UiPaint.TileNoise.new(SIZE, SIZE, 611, 0.25, 2)
	var stains := UiPaint.TileNoise.new(SIZE, SIZE, 612, 0.08, 3)
	for y in range(int(tip), int(base) + 1):
		var t := (y + 0.5 - tip) / (base - tip)  # 0 at the point, 1 at the guard.
		var hw := 14.0 * minf(1.0, t / 0.22) * (1.0 - 0.12 * t)  # The point, then a slight taper.
		for x in p.w:
			var dx := absf(x + 0.5 - cx)
			var d := minf(hw - dx, (y + 0.5 - tip) * 2.0)
			if d <= -0.5:
				continue
			var g := grain.at(x, y)
			var edge := clampf(1.0 - (hw - dx) / 3.5, 0.0, 1.0)  # The ground edges.
			var col := UiFrames.IRON_EDGE.lerp(SkillIcons.IRON, 0.35) * (0.85 + 0.3 * g)
			col = col.lerp(Color(0.88, 0.87, 0.84), edge * 0.8)
			var hgt := minf(hw - dx, 5.0) * 0.9 - edge * 1.5  # A ridge down the middle.
			if d < 1.3:
				col = UiFrames.OUTLINE
			p.put(y * p.w + x, col, hgt, 0.75, clampf(d + 0.5, 0.0, 1.0))
	# The fuller, with dried blood running down it from the guard.
	p.groove(PackedVector2Array([Vector2(cx, 28), Vector2(cx, base - 2)]), 3.5, 2.5, UiFrames.BLOOD_DARK, 0.9)
	for y in range(30, int(base)):
		for x in range(int(cx) - 3, int(cx) + 4):
			var i := y * p.w + x
			var wet := stains.at(x, y) * smoothstep(30.0, 80.0, float(y))
			if wet > 0.35 and absf(x + 0.5 - cx) < 2.5:
				p.color[i] = p.color[i].lerp(UiFrames.BLOOD, smoothstep(0.35, 0.55, wet))
				p.shine[i] = 0.9
	# Crossguard, grip, pommel.
	p.tube(PackedVector2Array([Vector2(30, 88), Vector2(64, 85), Vector2(98, 88)]), PackedFloat32Array([4.0, 5.0, 4.0]),
			SkillIcons.IRON, UiFrames.IRON_EDGE.lightened(0.2), 4.0, 0.6, 1.5)
	p.dome(29, 88, 5.5, UiFrames.IRON_EDGE, 4.0, 0.6, 1.5)
	p.dome(99, 88, 5.5, UiFrames.IRON_EDGE, 4.0, 0.6, 1.5)
	p.tube(PackedVector2Array([Vector2(cx, 92), Vector2(cx, 112)]), PackedFloat32Array([5.0, 4.5]),
			UiFrames.BONE_DARK, UiFrames.BONE_LIGHT, 4.0, 0.3, 1.5)
	for k in 4:  # Leather wraps.
		var q := 95.0 + k * 5.0
		p.tube(PackedVector2Array([Vector2(cx - 6, q - 1.5), Vector2(cx + 6, q + 1.5)]), PackedFloat32Array([1.6, 1.6]),
				Color(0.3, 0.18, 0.1), Color(0.38, 0.24, 0.14), 5.0, 0.2, 0.8)
	p.dome(cx, 118, 7.0, UiFrames.IRON_EDGE, 5.0, 0.7, 1.5)


## Archer: a recurve bow, drawn, an arrow nocked pointing up and to the right.
static func _archer(p: UiPaint) -> void:
	# The bow's limbs: dark wood, bone at the tips, bent back by the draw.
	var top := Vector2(96, 8)
	var bottom := Vector2(16, 104)
	var limb := PackedVector2Array([top, Vector2(88, 22), Vector2(80, 44), Vector2(62, 62), Vector2(40, 74), Vector2(22, 84), bottom])
	var radii := PackedFloat32Array([2.2, 3.5, 4.5, 5.5, 4.5, 3.5, 2.2])
	# Recurve: the tips flick away from the archer.
	p.tube(PackedVector2Array([top, top + Vector2(8, -2)]), PackedFloat32Array([2.2, 1.6]), UiFrames.BONE_DARK, UiFrames.BONE_LIGHT, 2.0, 0.3, 1.2)
	p.tube(PackedVector2Array([bottom, bottom + Vector2(-2, 8)]), PackedFloat32Array([2.2, 1.6]), UiFrames.BONE_DARK, UiFrames.BONE_LIGHT, 2.0, 0.3, 1.2)
	# The string, pulled back to the nock.
	var nock := Vector2(30, 34)
	p.tube(PackedVector2Array([top, nock, bottom]), PackedFloat32Array([1.0, 1.0, 1.0]), UiFrames.BONE, UiFrames.BONE_LIGHT, 0.5, 0.2, 0.6)
	p.tube(limb, radii, WOOD.darkened(0.2), WOOD.lightened(0.15), 4.0, 0.35, 1.5)
	p.tube(PackedVector2Array([Vector2(56, 59), Vector2(68, 65)]), PackedFloat32Array([6.5, 6.5]),  # Grip wrap.
			Color(0.28, 0.16, 0.1), Color(0.36, 0.22, 0.13), 4.0, 0.2, 1.2)
	# The arrow: from the nock across the grip, iron head out front.
	var dir := (Vector2(116, 112) - nock).normalized()
	var head := nock + dir * 104.0
	p.tube(PackedVector2Array([nock, head - dir * 12.0]), PackedFloat32Array([2.2, 2.0]), WOOD, WOOD.lightened(0.25), 3.0, 0.25, 1.2)
	var n := dir.orthogonal()
	for f in [-1.0, 1.0]:  # Fletching.
		var root := nock + dir * 4.0
		p.tube(PackedVector2Array([root + dir * 14.0, root, root - dir * 3.0 + n * f * 7.0]),
				PackedFloat32Array([0.8, 3.0, 1.0]), FLETCH.darkened(0.3), FLETCH, 2.0, 0.2, 1.0)
	p.tube(PackedVector2Array([head - dir * 14.0, head]), PackedFloat32Array([5.5, 0.3]), IRON, IRON_EDGE, 4.0, 0.8, 1.4)


## Mage: a rune stone, the fire rune (Kenaz) cut into it and burning, flames
## licking up off its top edge; the fire is self-lit.
static func _mage(p: UiPaint) -> void:
	var stone := UiPaint.TileNoise.new(SIZE, SIZE, 621, 0.12, 3)
	var fine := UiPaint.TileNoise.new(SIZE, SIZE, 622, 0.4, 2)
	var rect := Rect2(28, 40, 72, 82)
	var rune := PackedVector2Array([Vector2(78, 56), Vector2(50, 81), Vector2(78, 106)])
	for y in p.h:
		for x in p.w:
			var lump := (stone.at(x, y) - 0.5) * 6.0  # A rough, uneven outline.
			var d := UiPaint.rect_inside(x + 0.5, y + 0.5, rect.position.x, rect.position.y, rect.size.x, rect.size.y, 16.0) + lump
			if d <= -0.5:
				continue
			var g := stone.at(x * 2, y * 2)
			var col := Color(0.2, 0.19, 0.18).lerp(Color(0.32, 0.3, 0.27), g) * (0.85 + 0.3 * fine.at(x, y))
			# Fire glow on the stone round the rune and under the flames.
			var near := _to_polyline(Vector2(x + 0.5, y + 0.5), rune)
			var warm := clampf(1.0 - near / 22.0, 0.0, 1.0) * 0.5 + clampf(1.0 - (y - rect.position.y) / 20.0, 0.0, 1.0) * 0.35
			col = col.lerp(Color(0.75, 0.3, 0.08), warm * 0.6)
			if d < 1.5:
				col = UiFrames.OUTLINE
			p.put(y * p.w + x, col, minf(d, 6.0) * 0.8 + (g - 0.5) * 1.5, 0.15, clampf(d + 0.5, 0.0, 1.0))
	p.groove(rune, 5.5, 3.0, Color(0.3, 0.05, 0.02), 0.6)
	# The fire in the cut: white-hot in the middle of the stroke, orange at its lips.
	for y in p.h:
		for x in p.w:
			var dist := _to_polyline(Vector2(x + 0.5, y + 0.5), rune)
			if dist > 3.6:
				continue
			var k := 1.0 - dist / 3.6
			var col := Color(0.95, 0.35, 0.06).lerp(Color(1.0, 0.85, 0.45), smoothstep(0.3, 0.7, k)).lerp(Color(1.0, 0.98, 0.9), smoothstep(0.75, 1.0, k))
			var i := y * p.w + x
			p.color[i] = p.color[i].lerp(col, smoothstep(0.0, 0.35, k))
			p.glow[i] = 1.0
	# Flames off the top edge: tongues of noise, hot at their roots.
	var flame := UiPaint.TileNoise.new(SIZE, SIZE, 623, 0.09, 3)
	for y in range(0, int(rect.position.y) + 10):
		for x in range(int(rect.position.x) + 4, int(rect.end.x) - 4):
			var across := (x + 0.5 - 64.0) / 34.0
			var tongue := flame.at(x, 7)  # Separate tongues along the edge.
			var reach := 40.0 * (1.0 - across * across) * (0.12 + 1.7 * pow(tongue, 2.5))
			var rise := rect.position.y + 6.0 - (y + 0.5)  # Height above the stone's top.
			var wobble := (flame.at(x + 40, y) - 0.5) * 8.0  # Smooth, so tongues bend rather than streak.
			var q := (rise + wobble) / maxf(reach, 1.0)  # 0 root .. 1 tip.
			if q > 1.0 or rise < -4.0:
				continue
			var heat := clampf(1.0 - q, 0.0, 1.0) * (0.45 + 0.45 * smoothstep(0.0, 10.0, rise))  # Hottest in the tongues, not at the root.
			var col: Color
			if heat > 0.6:
				col = Color(1.0, 0.85, 0.5).lerp(Color(1.0, 0.97, 0.88), smoothstep(0.6, 0.9, heat))
			elif heat > 0.25:
				col = Color(0.95, 0.38, 0.08).lerp(Color(1.0, 0.85, 0.5), smoothstep(0.25, 0.6, heat))
			else:
				col = Color(0.4, 0.06, 0.03).lerp(Color(0.95, 0.38, 0.08), smoothstep(0.0, 0.25, heat))
			var i := y * p.w + x
			var cov := clampf((1.0 - q) * 6.0, 0.0, 1.0) * clampf(heat * 3.0 + 0.25, 0.0, 1.0)
			cov *= smoothstep(-1.0, 7.0, rise)  # Roots fade in above the stone (no hard line).
			p.put(i, col, p.height[i] if p.alpha[i] > 0.0 else 0.0, 0.0, cov)
			p.glow[i] = 1.0
	for s in 5:  # Embers rising.
		var e := Vector2(46.0 + s * 9.0 + sin(s * 2.7) * 4.0, 10.0 + fmod(s * 13.0, 22.0))
		p.dome(e.x, e.y, 1.4, Color(1.0, 0.7, 0.3), 0.0, 0.0, 0.0)
		p.glow[int(e.y) * p.w + int(e.x)] = 1.0


## Distance from `q` to the polyline `points`.
static func _to_polyline(q: Vector2, points: PackedVector2Array) -> float:
	var best := INF
	for s in points.size() - 1:
		var a := points[s]
		var ab := points[s + 1] - a
		var u := clampf((q - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
		best = minf(best, q.distance_to(a + ab * u))
	return best


## A soft dark shadow under everything painted, `off` pixels down-right,
## blurred `blur` pixels.
static func _drop_shadow(p: UiPaint, off: Vector2i, blur: int) -> void:
	var src := p.alpha.duplicate()
	for y in p.h:
		for x in p.w:
			var i := y * p.w + x
			if p.alpha[i] >= 0.99:
				continue
			var sum := 0.0
			var count := 0
			for dy in range(-blur, blur + 1):
				for dx in range(-blur, blur + 1):
					var sx := x - off.x + dx
					var sy := y - off.y + dy
					if sx >= 0 and sy >= 0 and sx < p.w and sy < p.h:
						sum += src[sy * p.w + sx]
					count += 1
			var s := sum / count * 0.6
			if s <= 0.01:
				continue
			var a := p.alpha[i]
			if a <= 0.001:
				p.color[i] = Color(0, 0, 0)
				p.height[i] = 0.0
				p.shine[i] = 0.0
				p.glow[i] = 1.0  # Flat black, no lighting.
			p.alpha[i] = a + (1.0 - a) * s


## Echo Rune (Jacob: juice it like the others): a round, chipped flagstone,
## tilted a little, the rune jera cut deep into it with hairline cracks, the
## cuts lit cold cyan from inside; two faint broken rings ripple out from it
## (the echo). Art shared with the floor rune (RuneStoneArt).
static func _echo_rune(p: UiPaint) -> void:
	var c := Vector2(64, 66)
	var r := 52.0
	var squash := 0.84
	# The echo: two broken rings round the stone, fainter further out.
	for ring in 2:
		var rr := r + 4.0 + ring * 6.0
		var strength := 0.95 - ring * 0.35
		for k in 2160:  # Three passes, so the ring is about 2 px thick.
			var a := TAU * (k % 720) / 720.0
			if fmod(a + ring * 0.7, 1.3) < 0.35:  # Gaps: broken, like a ripple.
				continue
			var q := c + Vector2(cos(a), sin(a) * squash) * (rr + (k / 720) * 0.7)
			var x := int(q.x)
			var y := int(q.y)
			if x < 0 or y < 0 or x >= p.w or y >= p.h:
				continue
			var i := y * p.w + x
			p.put(i, RuneStoneArt.GLOW, 0.0, 0.0, strength)
			p.glow[i] = 1.0
	RuneStoneArt.paint_stone(p, c, r, squash, 7301)
	# A cold sheen on the stone round the cuts (the glow spilling out).
	for y in p.h:
		for x in p.w:
			var i := y * p.w + x
			if p.alpha[i] <= 0.0 or p.glow[i] > 0.0:
				continue
			var v := Vector2(x + 0.5 - c.x, (y + 0.5 - c.y) / squash)
			var spill := clampf(1.0 - v.length() / (r * 0.6), 0.0, 1.0)
			p.color[i] = p.color[i].lerp(Color(0.2, 0.45, 0.6), spill * 0.35)
	RuneStoneArt.paint_glow(p, c, r, squash, 1.0)
	for s in 0:  # (No motes: they read as stray dots.)
		var e := Vector2(50.0 + s * 10.0 + sin(s * 2.3) * 5.0, 22.0 + fmod(s * 11.0, 18.0))
		p.dome(e.x, e.y, 1.3, RuneStoneArt.GLOW_HOT, 0.0, 0.0, 0.0)
		p.glow[int(e.y) * p.w + int(e.x)] = 1.0


## Life Flask: a round glass flask, corked, two thirds full of dark blood that
## glows faintly from inside, a wet highlight on the glass, a drip of blood
## run down the neck.
static func _life_flask(p: UiPaint) -> void:
	var c := Vector2(64, 82)
	var r := 37.0
	var glass := Color(0.16, 0.13, 0.15)
	p.blob(c.x, c.y, r, r, glass.lightened(0.15), glass, 9.0, 0.95)
	p.tube(PackedVector2Array([Vector2(64, 52), Vector2(64, 30)]), PackedFloat32Array([11.0, 9.5]), glass, glass.lightened(0.1), 5.0, 0.95)
	# The blood: below a wavy line, deepest at the bottom, lit from within.
	var wave := UiPaint.TileNoise.new(SIZE, SIZE, 811, 0.08, 2)
	for y in p.h:
		for x in p.w:
			var d := Vector2(x + 0.5, y + 0.5) - c
			var inside := r - 4.0 - d.length()
			var level := c.y - 8.0 + sin(x * 0.12) * 2.0
			if inside <= 0.0 or y < level:
				continue
			var depth := clampf((y - level) / (r + 8.0), 0.0, 1.0)
			var col := Color(0.82, 0.1, 0.07).lerp(Color(0.32, 0.02, 0.03), depth).lerp(Color(0.6, 0.05, 0.05), wave.at(x, y) * 0.4)
			if y - level < 2.0:  # The surface catches the light.
				col = col.lightened(0.35)
			var i := y * p.w + x
			p.put(i, col, p.height[i] + 1.0, 0.9, clampf(inside, 0.0, 1.0))
			p.glow[i] = 0.35 * (1.0 - depth)
	# Lip and cork.
	p.tube(PackedVector2Array([Vector2(51, 30), Vector2(77, 30)]), PackedFloat32Array([3.5, 3.5]), glass.lightened(0.25), glass.lightened(0.25), 3.0, 0.9)
	p.tube(PackedVector2Array([Vector2(64, 28), Vector2(64, 10)]), PackedFloat32Array([9.0, 10.5]), Color(0.42, 0.28, 0.16), Color(0.55, 0.38, 0.22), 4.0, 0.1)
	# A drip run down the neck from the lip.
	p.tube(PackedVector2Array([Vector2(71, 31), Vector2(72, 40), Vector2(71, 47)]), PackedFloat32Array([2.2, 1.8, 2.6]), Color(0.7, 0.06, 0.05), Color(0.55, 0.03, 0.03), 2.0, 1.0, 0.0)
	# The wet highlight on the glass, upper left.
	for k in 60:
		var a := deg_to_rad(205.0 + k * 0.9)
		for t in 3:
			var q := c + Vector2(cos(a), sin(a)) * (r - 7.0 - t)
			var j := int(q.y) * p.w + int(q.x)
			p.put(j, Color(1.0, 0.95, 0.92), p.height[j], 1.0, 0.55 * sin(PI * k / 60.0))


## The class tabs' rune stones (Jacob: the tabs named after the three base
## classes; a set of rune stones like the burning one he liked). Same rough
## stone as `_mage` (now Predator's), its own rune and treatment each.
const STONE_RECT := Rect2(28, 40, 72, 82)


## The rough rune stone (outline, grain), lit warm or cold round `rune` by
## `spill` (its colour) up to `spill_amount`.
static func _stone(p: UiPaint, rune: Array, seed: int, spill: Color, spill_amount: float) -> void:
	var stone := UiPaint.TileNoise.new(SIZE, SIZE, seed, 0.12, 3)
	var fine := UiPaint.TileNoise.new(SIZE, SIZE, seed + 1, 0.4, 2)
	var rect := STONE_RECT
	for y in p.h:
		for x in p.w:
			var lump := (stone.at(x, y) - 0.5) * 6.0
			var d := UiPaint.rect_inside(x + 0.5, y + 0.5, rect.position.x, rect.position.y, rect.size.x, rect.size.y, 16.0) + lump
			if d <= -0.5:
				continue
			var g := stone.at(x * 2, y * 2)
			var col := Color(0.2, 0.19, 0.18).lerp(Color(0.32, 0.3, 0.27), g) * (0.85 + 0.3 * fine.at(x, y))
			var near := INF
			for stroke: PackedVector2Array in rune:
				near = minf(near, _to_polyline(Vector2(x + 0.5, y + 0.5), stroke))
			col = col.lerp(spill, clampf(1.0 - near / 22.0, 0.0, 1.0) * spill_amount)
			if d < 1.5:
				col = UiFrames.OUTLINE
			p.put(y * p.w + x, col, minf(d, 6.0) * 0.8 + (g - 0.5) * 1.5, 0.15, clampf(d + 0.5, 0.0, 1.0))


## Light in a rune's cut: `lip` at the edges, `core` in the middle of the stroke.
static func _cut_light(p: UiPaint, rune: Array, width: float, lip: Color, core: Color, strength: float) -> void:
	for y in p.h:
		for x in p.w:
			var dist := INF
			for stroke: PackedVector2Array in rune:
				dist = minf(dist, _to_polyline(Vector2(x + 0.5, y + 0.5), stroke))
			if dist > width:
				continue
			var k := 1.0 - dist / width
			var i := y * p.w + x
			p.color[i] = p.color[i].lerp(lip.lerp(core, smoothstep(0.45, 1.0, k)), smoothstep(0.0, 0.4, k) * strength)
			p.glow[i] = 1.0


## Juggernaut (STR): the strength rune (Uruz) cut deep, a dull ember in the
## cut; two riveted iron bands bind the stone; cracks and old blood.
static func _juggernaut(p: UiPaint) -> void:
	var rune := [PackedVector2Array([Vector2(48, 108), Vector2(48, 56), Vector2(80, 70), Vector2(82, 108)])]
	_stone(p, rune, 631, Color(0.5, 0.14, 0.05), 0.4)
	# Cracks running from the edges (dark, sunk).
	p.groove(PackedVector2Array([Vector2(30, 70), Vector2(38, 74), Vector2(42, 84)]), 1.0, 1.5, UiFrames.OUTLINE, 0.9)
	p.groove(PackedVector2Array([Vector2(98, 92), Vector2(90, 96), Vector2(88, 104), Vector2(80, 110)]), 1.0, 1.5, UiFrames.OUTLINE, 0.9)
	p.groove(PackedVector2Array([Vector2(62, 41), Vector2(64, 50), Vector2(60, 58)]), 0.9, 1.2, UiFrames.OUTLINE, 0.9)
	# Old blood soaked in and run down from the top.
	p.blob(86, 52, 9, 6, UiFrames.BLOOD_DARK, UiFrames.OUTLINE, 0.5, 0.5, 0.4)
	p.tube(PackedVector2Array([Vector2(88, 56), Vector2(89, 66), Vector2(88, 74)]), PackedFloat32Array([2.2, 1.6, 1.0]),
			UiFrames.BLOOD_DARK, UiFrames.BLOOD_DARK.darkened(0.3), 0.6, 0.6, 0.0)
	p.groove(rune[0], 6.0, 3.5, Color(0.12, 0.02, 0.01), 0.7)
	_cut_light(p, rune, 3.0, Color(0.22, 0.03, 0.02), Color(0.62, 0.14, 0.05), 0.8)
	# Two iron bands across the stone, riveted, the ends bent round its edges.
	for band_y: float in [48.0, 115.0]:
		p.tube(PackedVector2Array([Vector2(24, band_y + 1.0), Vector2(64, band_y - 1.0), Vector2(104, band_y + 1.0)]),
				PackedFloat32Array([4.2, 4.6, 4.2]), IRON, IRON.darkened(0.45), 4.0, 0.7, 1.5)
		for rx: float in [32.0, 64.0, 96.0]:
			p.dome(rx, band_y, 2.4, IRON_EDGE.darkened(0.2), 2.5, 0.8, 1.2)
	p.grit(632, 0.25, 0.3)


## Archivist (INT): the knowledge rune (Ansuz) glowing cold cyan in the stone,
## its strokes lifting off the top as lines of light: the rune drawn in the
## air (the design doc's Archivist casting).
static func _archivist(p: UiPaint) -> void:
	var rune := [PackedVector2Array([Vector2(52, 108), Vector2(52, 54)]),
			PackedVector2Array([Vector2(52, 56), Vector2(80, 72)]),
			PackedVector2Array([Vector2(52, 74), Vector2(80, 90)])]
	_stone(p, rune, 641, Color(0.2, 0.45, 0.6), 0.45)
	for stroke: PackedVector2Array in rune:
		p.groove(stroke, 5.0, 3.0, Color(0.02, 0.08, 0.12), 0.6)
	_cut_light(p, rune, 3.4, RuneStoneArt.GLOW, RuneStoneArt.GLOW_HOT, 1.0)
	# The rune again above the stone, drawn in light, rising and fading upward.
	var lift := Vector2(66, -2)
	for stroke: PackedVector2Array in rune:
		var a: Vector2 = lift + (stroke[0] - Vector2(66, 81)) * 0.42
		var b: Vector2 = lift + (stroke[1] - Vector2(66, 81)) * 0.42
		var steps := int(a.distance_to(b) * 3.0) + 1
		for s in steps + 1:
			var q := a.lerp(b, float(s) / steps)
			for w: int in [-1, 0, 1]:
				for h: int in [-1, 0, 1]:
					var x := int(q.x) + w
					var y := int(q.y + 20.0) + h
					if x < 0 or y < 0 or x >= p.w or y >= p.h:
						continue
					var i := y * p.w + x
					var fade := clampf((y - 6.0) / 30.0, 0.15, 1.0)
					var core := 1.0 if w == 0 and h == 0 else 0.45
					p.put(i, RuneStoneArt.GLOW.lerp(RuneStoneArt.GLOW_HOT, core * 0.6), 0.0, 0.0, maxf(p.alpha[i], fade * core))
					p.glow[i] = 1.0
	for s in 4:  # Sparks trailing between the stone and the rune above.
		var e := Vector2(56.0 + s * 6.0 + sin(s * 2.1) * 3.0, 38.0 - s * 4.0)
		p.dome(e.x, e.y, 1.2, RuneStoneArt.GLOW_HOT, 0.0, 0.0, 0.0)
		p.glow[int(e.y) * p.w + int(e.x)] = 1.0


## Frost Bloom (Archivist): the nova seen from above: four wedges of ice
## crystals bursting outward from the middle, three spikes each, dark seams
## between the wedges, a cold glow and mist behind, a rune glint at the heart.
## The crystals are glassy with a dark void core (cold = void, design doc).
static func _frost_bloom(p: UiPaint) -> void:
	var c := Vector2(64, 62)
	var mist := UiPaint.TileNoise.new(SIZE, SIZE, 811, 0.07, 3)
	# The cold glow and mist behind, cut by the seams (on the axes).
	for y in p.h:
		for x in p.w:
			var d := Vector2(x + 0.5, y + 0.5) - c
			var q := d.length() / 58.0
			if q > 1.0:
				continue
			var seam := minf(absf(d.x), absf(d.y))
			var a := (1.0 - q) * (0.35 + 0.5 * mist.at(x, y)) * smoothstep(1.0, 3.5, seam)
			var i := y * p.w + x
			p.put(i, RuneStoneArt.GLOW.darkened(0.35).lerp(Color(0.8, 0.93, 1.0), mist.at(x, y) * 0.5), 0.0, 0.0, a * 0.7)
			p.glow[i] = 1.0
	# The crystals: [angle (degrees), length, half width].
	var spikes: Array = []
	for s in 4:
		var mid := 45.0 + 90.0 * s
		spikes.append([mid - 24.0, 40.0, 6.5])
		spikes.append([mid + 24.0, 40.0, 6.5])
		spikes.append([mid, 52.0, 8.5])
	for y in p.h:
		for x in p.w:
			var d := Vector2(x + 0.5, y + 0.5) - c
			for sp: Array in spikes:
				var dir := Vector2.from_angle(deg_to_rad(sp[0]))
				var u := (d.dot(dir) - 9.0) / float(sp[1])  # 0 base .. 1 tip.
				if u < 0.0 or u > 1.0:
					continue
				var v := d.dot(dir.orthogonal())
				var half: float = float(sp[2]) * (lerpf(0.45, 1.0, u / 0.3) if u < 0.3 else (1.0 - u) / 0.7)
				var e := half - absf(v)  # Pixels inside the edge.
				if e < -0.5:
					continue
				var lit := v < 0.0  # The facet towards the light (top left).
				var col := Color(0.55, 0.82, 0.98) if lit else Color(0.16, 0.34, 0.55)
				col = col.lerp(Color(0.02, 0.03, 0.08), (1.0 - absf(v) / maxf(half, 0.5)) * 0.65 * (1.0 - u))  # Void core.
				col = col.lerp(Color(0.9, 0.98, 1.0), clampf(1.6 - e, 0.0, 1.0) * 0.8 + pow(u, 6.0) * 0.6)  # Bright edges, tip.
				var i := y * p.w + x
				p.put(i, col, 0.0, 0.0, clampf(e + 0.5, 0.0, 1.0))
				p.glow[i] = 0.6
	p.dome(c.x, c.y, 4.0, RuneStoneArt.GLOW_HOT, 0.0, 0.0, 0.0)  # The rune glint at the heart.
	p.glow[int(c.y) * p.w + int(c.x)] = 1.0
