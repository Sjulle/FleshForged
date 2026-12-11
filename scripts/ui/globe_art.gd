class_name GlobeArt
extends RefCounted
## The HUD globes' iron frames and what hangs off them, painted on UiPaint at
## twice the size they show (RES) and cached with their surface normals
## (UiCache.keep_lit), so they can be drawn with moving light
## (shaders/ui_lit.gdshader).
## Third pass (Jacob: too many skulls, comical; the kit's is cleaner; keep
## its spikes): one clean heavy bevelled iron ring with a dark lip round the
## glass, a crown of long curved spikes all round like the kit's, a single
## long skull at the bottom with sunken sockets and a broken jaw.
## Hanging pieces (separate textures so they can sway): a thin corpse
## impaled on a spike of the life globe, a rusted cage with a skull on a chain
## from a spike of the mana globe. Measures are fractions of the size.

const SIZE := 248  ## Shown size (layout pixels).
const RES := 496  ## Painted size.
const GLASS := 0.34  ## Glass radius.
const BEZEL_OUT := 0.36
const RING_IN := 0.36
const RING_OUT := 0.425
const SPIKES := 18
const SPIKE_LEN := 0.075
## The spike things hang from (angle in radians, 0 = right, y down), life / mana:
## spikes on the upper inner side (the life globe is on the left of the screen),
## so they hang beside the glass, not over it.
const HANG_ANGLE := [-PI / 6.0, -PI * 5.0 / 6.0]
## Hanging pieces: size (layout px) and where they hang from in it (UV): the
## corpse pivots on the spike through its chest, the cage on its chain.
const CORPSE_SIZE := Vector2(80, 150)
const CORPSE_HOOK := Vector2(0.5, 0.14)
const CAGE_SIZE := Vector2(56, 104)
const CAGE_HOOK := Vector2(0.5, 0.04)

static var _cache := {}


## Where hanging pieces hang from on the frame (layout px from the frame's top left).
static func hang_point(right: bool) -> Vector2:
	var a: float = HANG_ANGLE[int(right)]
	return Vector2(SIZE, SIZE) * 0.5 + Vector2.from_angle(a) * (RING_OUT + SPIKE_LEN * 0.55) * SIZE


## [colour, normals] of a frame. `right`: the mana globe (mirrored).
static func frame(right: bool) -> Array:
	var key := "globe_frame3_%d" % int(right)
	if _cache.has(key):
		return _cache[key]
	var disk := UiCache.fetch_lit(key)
	if not disk.is_empty():
		_cache[key] = disk
		return disk
	var s := RES
	var k2 := float(RES) / SIZE
	var p := UiPaint.new(s, s)
	var c := Vector2(s, s) * 0.5
	var grain := UiPaint.TileNoise.new(s, s, 7 + int(right), 0.035, 3)
	var fine := UiPaint.TileNoise.new(s, s, 21, 0.1, 2)
	var turn := -1.0 if right else 1.0  # The spikes curve the same way round on both, mirrored.

	# The spike crown: long, sharp, curved iron spikes, evenly spaced.
	for i in SPIKES:
		var a := i * TAU / SPIKES + PI / SPIKES
		var base_r := RING_OUT * s * 0.97
		var pts := PackedVector2Array()
		var radii := PackedFloat32Array()
		for j in 5:
			var t := j / 4.0
			var r := base_r + SPIKE_LEN * s * t
			var ang := a + turn * 0.16 * t * t
			pts.append(c + Vector2.from_angle(ang) * r)
			radii.append(lerpf(0.026 * s, 0.6, pow(t, 0.8)))
		p.tube(pts, radii, UiFrames.IRON_EDGE, UiFrames.IRON, 6.0 * k2, 0.6, 2.0)

	# The ring: a bezel lip into the glass, then a heavy bevelled band.
	for y in s:
		for x in s:
			var r := Vector2(x + 0.5, y + 0.5).distance_to(c) / s
			if r < GLASS - 0.01 or r > RING_OUT + 0.003:
				continue
			var i := y * s + x
			var g := grain.at(x, y)
			var f := fine.at(x, y)
			var col: Color
			var hgt := 0.0
			var shine := 0.5
			if r < BEZEL_OUT:
				var t := (r - GLASS) / (BEZEL_OUT - GLASS)
				col = UiFrames.IRON_DARK.lerp(UiFrames.IRON, t)
				hgt = 5.0 * k2 * t
				shine = 0.8
				if t < 0.2:
					col = UiFrames.OUTLINE
			else:
				var t := (r - (RING_IN + RING_OUT) * 0.5) / ((RING_OUT - RING_IN) * 0.5)
				# A flat top with rounded edges (a forged band, not a tube).
				var k := 1.0 - pow(absf(t), 5.0)
				var rust := smoothstep(0.62, 0.8, g)
				col = UiFrames.IRON_LIGHT.lerp(UiFrames.IRON_EDGE, 0.25 * f).lerp(UiFrames.RUST, rust * 0.55)
				hgt = 11.0 * k2 * k + (f - 0.5) * 0.25 * k2
				shine = 0.55 - rust * 0.35
				if absf(t) > 0.93:
					col = UiFrames.OUTLINE
				elif absf(t) > 0.78:
					col = col.darkened(0.25)
			p.put(i, col, hgt, shine, clampf((RING_OUT - r) * s + 0.5, 0.0, 1.0))
	# A groove round the middle of the band, and studs in it.
	var ring_pts := PackedVector2Array()
	var mid_r := (RING_IN + RING_OUT) * 0.5 * s
	for i in 129:
		ring_pts.append(c + Vector2.from_angle(i * TAU / 128.0) * mid_r)
	p.groove(ring_pts, 0.006 * s, 3.0 * k2, UiFrames.IRON_DARK, 0.6)
	for i in SPIKES:
		var v := c + Vector2.from_angle(i * TAU / SPIKES + PI / SPIKES) * mid_r
		p.dome(v.x, v.y, 0.011 * s, UiFrames.IRON_EDGE, 4.0 * k2, 0.7, 1.5)
	# One skull, at the bottom.
	_skull(p, c + Vector2(0, RING_OUT * s * 0.98), 0.085 * s, k2)
	p.grit(31 + int(right), 0.025, 0.03, 0.06)
	_cache[key] = UiCache.keep_lit(key, p)
	return _cache[key]


## A long skull, the face down (it sits under the ring, looking out): a narrow
## cranium, a heavy brow, deep sunken sockets with an ember far inside, a
## nose cavity, cheekbones, upper teeth only (the jaw is broken away), a crack, dried blood run from the sockets.
static func _skull(p: UiPaint, at: Vector2, r: float, k2: float) -> void:
	var bone := UiFrames.BONE.darkened(0.15)
	var bone_dark := UiFrames.BONE_DARK.darkened(0.25)
	p.blob(at.x, at.y - r * 0.1, r * 0.82, r * 1.0, bone, bone_dark, r * 0.5, 0.35, 2.0)
	p.blob(at.x, at.y + r * 0.55, r * 0.55, r * 0.5, bone.darkened(0.1), bone_dark, r * 0.3, 0.3, 2.0)  # Maxilla.
	for sgn in [-1.0, 1.0]:
		p.blob(at.x + sgn * r * 0.5, at.y + r * 0.35, r * 0.24, r * 0.18, bone, bone_dark, r * 0.2, 0.3, 1.2)  # Cheekbones.
		var eye := Vector2(at.x + sgn * r * 0.33, at.y + r * 0.08)
		p.blob(eye.x, eye.y - r * 0.12, r * 0.3, r * 0.1, bone.lightened(0.05), bone_dark, r * 0.18, 0.4, 0.0)  # Brow.
		p.blob(eye.x, eye.y, r * 0.24, r * 0.27, UiFrames.OUTLINE, UiFrames.OUTLINE, -r * 0.5, 0.0, 0.0)
		p.blob(eye.x, eye.y + r * 0.06, r * 0.05, r * 0.045, Color(0.5, 0.06, 0.02), UiFrames.OUTLINE, 0.0, 0.0, 0.0)
	p.blob(at.x, at.y + r * 0.45, r * 0.09, r * 0.16, UiFrames.OUTLINE, UiFrames.OUTLINE, -r * 0.3, 0.0, 0.0)  # Nose.
	for t in 5:  # Upper teeth, long and uneven; one missing.
		if t == 3:
			continue
		var tooth := Vector2(at.x + (t - 2) * r * 0.15, at.y + r * 0.86)
		p.blob(tooth.x, tooth.y, r * 0.055, r * (0.1 + 0.04 * (t % 2)), bone.lightened(0.08), bone_dark, r * 0.07, 0.4, 0.8)
	var c0 := Vector2(at.x - r * 0.2, at.y - r * 0.95)
	p.groove(PackedVector2Array([c0, c0 + Vector2(r * 0.1, r * 0.3), c0 + Vector2(-r * 0.05, r * 0.55), c0 + Vector2(r * 0.08, r * 0.7)]),
			1.3 * k2, 3.0 * k2, UiFrames.OUTLINE, 0.6)
	# Dried blood run from the sockets.
	for sgn in [-1.0, 1.0]:
		var e0 := Vector2(at.x + sgn * r * 0.33, at.y + r * 0.25)
		p.tube(PackedVector2Array([e0, e0 + Vector2(sgn * r * 0.04, r * 0.35), e0 + Vector2(0.0, r * 0.6)]),
				PackedFloat32Array([r * 0.06, r * 0.045, r * 0.02]), UiFrames.BLOOD_DARK, UiFrames.BLOOD_DARK.darkened(0.3), 1.0 * k2, 0.9, 0.0)


## [colour, normals]: a thin corpse impaled through the chest, hanging limp
## (head lolled, arms and legs dangling), blood down from the wound, the spike
## tip out of its chest. Hangs from CORPSE_HOOK (the wound).
static func corpse() -> Array:
	var key := "globe_corpse"
	if _cache.has(key):
		return _cache[key]
	var disk := UiCache.fetch_lit(key)
	if not disk.is_empty():
		_cache[key] = disk
		return disk
	var k2 := float(RES) / SIZE
	var w := int(CORPSE_SIZE.x * k2)
	var h := int(CORPSE_SIZE.y * k2)
	var p := UiPaint.new(w, h)
	var u := w / 64.0  # Units of the 64-wide layout.
	var skin := Color(0.5, 0.42, 0.38)
	var skin_dark := Color(0.25, 0.17, 0.15)
	var hook := Vector2(w * CORPSE_HOOK.x, h * CORPSE_HOOK.y)
	var chest := hook
	# Legs dangling (behind), slightly bent, one lower.
	for sgn in [-1.0, 1.0]:
		var hip: Vector2 = chest + Vector2(sgn * 5 * u, 38 * u)
		var knee: Vector2 = hip + Vector2(sgn * 2 * u, 26 * u + (3 * u if sgn > 0 else 0.0))
		var foot: Vector2 = knee + Vector2(sgn * -1 * u, 26 * u)
		p.tube(PackedVector2Array([hip, knee, foot]), PackedFloat32Array([4.5 * u, 3.2 * u, 2.4 * u]), skin, skin_dark, 4.0 * k2, 0.3, 1.5)
	# The torso: thin, ribs showing.
	p.tube(PackedVector2Array([chest - Vector2(0, 4 * u), chest + Vector2(0, 22 * u), chest + Vector2(0, 40 * u)]),
			PackedFloat32Array([9 * u, 7.5 * u, 6.5 * u]), skin, skin_dark, 6.0 * k2, 0.3, 1.5)
	for rib in 5:
		var ry := chest.y + (2 + rib * 4.5) * u
		p.groove(PackedVector2Array([Vector2(chest.x - 7 * u, ry + 2 * u), Vector2(chest.x, ry), Vector2(chest.x + 7 * u, ry + 2 * u)]),
				1.0 * u, 2.0 * k2, skin_dark, 0.0)
	# Arms hanging straight down, hands open.
	for sgn in [-1.0, 1.0]:
		var shoulder: Vector2 = chest + Vector2(sgn * 9 * u, 0)
		var elbow: Vector2 = shoulder + Vector2(sgn * 2 * u, 22 * u)
		var hand: Vector2 = elbow + Vector2(sgn * 0.5 * u, 22 * u)
		p.tube(PackedVector2Array([shoulder, elbow, hand]), PackedFloat32Array([3.4 * u, 2.6 * u, 2.2 * u]), skin, skin_dark, 4.0 * k2, 0.3, 1.5)
		p.blob(hand.x, hand.y + 2 * u, 2.6 * u, 3.4 * u, skin, skin_dark, 3.0 * k2, 0.3, 1.2)
	# The head, lolled to the side and down.
	var head := chest + Vector2(-7 * u, -3 * u)
	p.blob(head.x, head.y, 7.5 * u, 8.5 * u, skin.darkened(0.05), skin_dark, 6.0 * k2, 0.35, 1.5)
	p.blob(head.x - 2.5 * u, head.y + 1 * u, 1.8 * u, 2.0 * u, UiFrames.OUTLINE, UiFrames.OUTLINE, -2.0 * k2, 0.0, 0.0)
	p.blob(head.x + 2.5 * u, head.y + 1.5 * u, 1.8 * u, 2.0 * u, UiFrames.OUTLINE, UiFrames.OUTLINE, -2.0 * k2, 0.0, 0.0)
	p.blob(head.x, head.y + 5 * u, 2.2 * u, 1.4 * u, UiFrames.OUTLINE, UiFrames.OUTLINE, -1.5 * k2, 0.0, 0.0)
	# The wound where the spike goes through, and blood down the body.
	p.blob(chest.x, chest.y + 1 * u, 4.5 * u, 4 * u, UiFrames.BLOOD_DARK, UiFrames.OUTLINE, -2.0 * k2, 0.9, 1.0)
	for run in [-3.0, 1.0, 4.0]:
		var top: Vector2 = chest + Vector2(run * u, 3 * u)
		p.tube(PackedVector2Array([top, top + Vector2(run * 0.2 * u, (20 + absf(run) * 5) * u)]),
				PackedFloat32Array([1.8 * u, 1.0 * u]), UiFrames.BLOOD, UiFrames.BLOOD_DARK, 2.0 * k2, 1.0, 0.0)
	# The spike tip out through the chest (the spike points up and out, 30 degrees).
	var tip_dir := Vector2.from_angle(-PI / 6.0)
	p.tube(PackedVector2Array([chest + tip_dir * 3 * u, chest + tip_dir * 9 * u, chest + tip_dir * 13 * u]),
			PackedFloat32Array([2.4 * u, 1.3 * u, 0.4 * u]), UiFrames.BLOOD_DARK, UiFrames.IRON_EDGE, 3.0 * k2, 0.8, 1.2)
	_cache[key] = UiCache.keep_lit(key, p)
	return _cache[key]


## [colour, normals]: a small rusted gibbet cage on a short chain, a skull
## inside looking out through the bars. Hangs from CAGE_HOOK.
static func cage() -> Array:
	var key := "globe_cage"
	if _cache.has(key):
		return _cache[key]
	var disk := UiCache.fetch_lit(key)
	if not disk.is_empty():
		_cache[key] = disk
		return disk
	var k2 := float(RES) / SIZE
	var w := int(CAGE_SIZE.x * k2)
	var h := int(CAGE_SIZE.y * k2)
	var p := UiPaint.new(w, h)
	var u := w / 56.0
	var hook := Vector2(w * CAGE_HOOK.x, h * CAGE_HOOK.y)
	# The chain.
	for i in 4:
		var v := hook + Vector2(0, (4 + i * 7) * u)
		var flat := i % 2 == 0
		var pts := PackedVector2Array()
		var radii := PackedFloat32Array()
		for j in 13:
			var a := j * TAU / 12.0
			pts.append(v + Vector2(sin(a) * (3.2 if flat else 1.0) * u, cos(a) * 4.2 * u))
			radii.append(1.1 * u)
		p.tube(pts, radii, UiFrames.IRON_EDGE, UiFrames.RUST_LIGHT, 3.0 * k2, 0.55, 1.2)
	var top := hook.y + 32 * u
	var bottom := top + 62 * u
	var half := 20.0 * u
	# The skull inside (behind the front bars).
	var sk := Vector2(hook.x, bottom - 22 * u)
	p.blob(sk.x, sk.y, 11 * u, 12 * u, UiFrames.BONE.darkened(0.2), UiFrames.BONE_DARK.darkened(0.3), 8.0 * k2, 0.3, 1.5)
	for sgn in [-1.0, 1.0]:
		p.blob(sk.x + sgn * 4 * u, sk.y + 1 * u, 3.0 * u, 3.4 * u, UiFrames.OUTLINE, UiFrames.OUTLINE, -3.0 * k2, 0.0, 0.0)
	p.blob(sk.x, sk.y + 6 * u, 1.3 * u, 2.0 * u, UiFrames.OUTLINE, UiFrames.OUTLINE, -2.0 * k2, 0.0, 0.0)
	# Bars: a dome top, rings round the middle and the bottom, vertical straps.
	var iron := UiFrames.IRON_LIGHT.lerp(UiFrames.RUST, 0.45)
	var dome := PackedVector2Array()
	var dr := PackedFloat32Array()
	for j in 17:
		var a := PI + j * PI / 16.0
		dome.append(Vector2(hook.x + cos(a) * half, top + 10 * u + sin(a) * 10 * u))
		dr.append(1.6 * u)
	p.tube(dome, dr, iron, UiFrames.RUST, 3.0 * k2, 0.5, 1.2)
	for bx in [-1.0, -0.5, 0.0, 0.5, 1.0]:
		var x0: float = hook.x + bx * half
		var bulge: float = (1.0 - absf(bx)) * 3.0 * u
		p.tube(PackedVector2Array([Vector2(x0, top + 10 * u), Vector2(x0 + bx * bulge, (top + bottom) * 0.5 + 6 * u), Vector2(x0 * 0.6 + hook.x * 0.4, bottom)]),
				PackedFloat32Array([1.5 * u, 1.5 * u, 1.5 * u]), iron, UiFrames.RUST, 3.0 * k2, 0.5, 1.2)
	for ry in [top + 10 * u, (top + bottom) * 0.5 + 6 * u, bottom]:
		var span: float = half * (1.0 if ry < bottom else 0.6)
		p.tube(PackedVector2Array([Vector2(hook.x - span, ry), Vector2(hook.x + span, ry)]), PackedFloat32Array([1.8 * u, 1.8 * u]),
				iron, UiFrames.RUST, 3.0 * k2, 0.5, 1.2)
	p.dome(hook.x, top - 1 * u, 2.6 * u, UiFrames.IRON_EDGE, 3.0 * k2, 0.6, 1.2)  # The top ring.
	_cache[key] = UiCache.keep_lit(key, p)
	return _cache[key]
