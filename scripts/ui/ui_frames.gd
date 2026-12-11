class_name UiFrames
extends RefCounted
## Frames for the UI (Jacob: keep to the theme of metal, gore, blood and
## bone): 9-slice StyleBoxTextures painted in code at full screen resolution
## (UiPaint: high fidelity Phase 4; they were pixel art blown up 4x). Riveted
## iron plates with grain, scratches, worn edges and rust, recessed iron
## bands, bone plaques, and a wet blood frame for what is picked. Cached per
## kind. Sizes are still given in the old art units (SCALE screen pixels each),
## so the layout didn't change.

const SCALE := 4

const OUTLINE := Color(0.04, 0.02, 0.02)
# Cold, dark iron (Jacob: darker and bonier, like grimdark ARPG menus).
const IRON_DARK := Color(0.055, 0.05, 0.055)
const IRON := Color(0.115, 0.11, 0.115)
const IRON_LIGHT := Color(0.22, 0.21, 0.21)
const IRON_EDGE := Color(0.36, 0.34, 0.33)
const RUST := Color(0.33, 0.14, 0.07)
const RUST_LIGHT := Color(0.5, 0.24, 0.1)
const BONE := Color(0.8, 0.73, 0.58)
const BONE_LIGHT := Color(0.93, 0.88, 0.75)
const BONE_DARK := Color(0.52, 0.44, 0.33)
const BLOOD_DARK := Color(0.26, 0.02, 0.03)
const BLOOD := Color(0.52, 0.05, 0.06)
const BLOOD_WET := Color(0.86, 0.22, 0.18)

const OUT := 2.5  # Outline width (screen pixels) of the plates.

static var _cache: Dictionary = {}
static var _veins: Texture2D


## A frame by kind:
## &"panel" big riveted iron plate · &"bar" a slim one (title bar) ·
## &"band" recessed iron (a skill row) ·
## &"band_locked" the same, rusted shut · &"slot" / &"slot_hover" raised iron ·
## &"slot_selected" iron with a bone edge · &"slot_equipped" /
## &"slot_equipped_selected" a wet blood frame · &"slot_locked" dark rusty iron ·
## &"tab" / &"tab_active" (blood-soaked edge) · &"plaque" bone tag ·
## &"button" / &"button_hover" / &"button_pressed" / &"button_disabled".
static func style(kind: StringName) -> StyleBoxTexture:
	if _cache.has(kind):
		return _cache[kind]
	var margin := 5
	var pad := 4  # Extra content margin (screen pixels) inside the frame.
	if String(kind).begins_with("slot") or String(kind).begins_with("tab"):
		pad = -6  # Text and icon may sit on the inner bevel: the spots are small.
	var size := Vector2i(24, 24)
	match kind:
		&"panel":
			size = Vector2i(100, 100)
		&"bar":
			size = Vector2i(96, 16)
			margin = 4
			pad = 2
		&"band", &"band_locked":
			size = Vector2i(96, 40)
			margin = 3
			pad = 2
		&"tab", &"tab_active":
			size = Vector2i(48, 24)
		&"plaque":
			size = Vector2i(16, 10)
			margin = 3
			pad = 2
		&"label":  # A bone name plate (the title, the tabs' names).
			size = Vector2i(48, 14)
			margin = 3
			pad = -2
	var m := margin * SCALE
	var tex: Texture2D = UiCache.fetch("frm_style_" + kind)
	if tex == null:
		var p := _paint_style(kind, size, m)
		if p == null:
			return StyleBoxTexture.new()
		tex = UiCache.keep("frm_style_" + kind, p)
	var box := StyleBoxTexture.new()
	box.texture = tex
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		box.set_texture_margin(side, m)
		box.set_content_margin(side, m + pad)
	box.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	box.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	_cache[kind] = box
	return box


## Paints one `style` frame (null: no such kind).
static func _paint_style(kind: StringName, size: Vector2i, m: int) -> UiPaint:
	var p := UiPaint.new(size.x * SCALE, size.y * SCALE)
	match kind:
		&"panel":
			p.plate(m, 11, IRON, true, 0.4, true)
			_bone_trim(p, 3 * SCALE)
		&"bar":
			p.plate(m, 12, IRON, true, 0.6, true)
		&"band":
			p.plate(m, 21, IRON_DARK, false, 0.25, false)
		&"band_locked":
			p.plate(m, 22, IRON_DARK, false, 1.0, false)
		&"slot":
			p.plate(m, 31, IRON, true, 0.2, true)
		&"slot_hover":
			p.plate(m, 31, IRON_LIGHT, true, 0.2, true)
		&"slot_locked":
			p.plate(m, 32, IRON_DARK, false, 0.8, false)
		&"slot_selected":
			p.plate(m, 31, IRON_LIGHT, true, 0.2, true)
			_edge(p, BONE, 0.35)
		&"slot_equipped":
			p.plate(m, 33, IRON, false, 0.0, false)
			_blood_frame(p, m, 34, false)
		&"slot_equipped_selected":
			p.plate(m, 33, IRON_LIGHT, false, 0.0, false)
			_blood_frame(p, m, 34, true)
		&"tab":
			p.plate(m, 41, IRON, true, 0.4, true)
		&"tab_active":
			p.plate(m, 41, IRON_LIGHT, true, 0.2, true)
			_blood_side(p, m, 42)
		&"plaque":
			_bone_plate(p, m, 71, 6.0)
		&"label":
			_bone_plate(p, m, 81, 8.0)
		&"button":
			p.plate(m, 51, IRON, true, 0.3, true)
		&"button_hover":
			p.plate(m, 51, IRON_LIGHT, true, 0.3, true)
		&"button_pressed":
			p.plate(m, 52, IRON_DARK, false, 0.3, true)
			_edge(p, BLOOD, 1.0)
		&"button_disabled":
			p.plate(m, 53, IRON_DARK, false, 0.6, false)
		_:
			push_error("UiFrames: no frame %s" % kind)
			return null
	return p


## The background: near black with faint dark veins, to tile (TextureRect, tile).
static func veins_texture() -> Texture2D:
	if _veins != null:
		return _veins
	_veins = UiCache.fetch("frm_veins")
	if _veins != null:
		return _veins
	var size := 256
	var p := UiPaint.new(size, size)
	var ground := UiPaint.TileNoise.new(size, size, 60, 0.02, 3)
	for i in size * size:
		var g := ground.at(i % size, i / size)
		p.put(i, Color(0.035, 0.018, 0.02) * (0.8 + 0.45 * g), 0.0, 0.0, 1.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 61
	for v in 6:  # Wandering veins, drawn again one tile over where they cross an edge.
		var pts := PackedVector2Array()
		var radii := PackedFloat32Array()
		var q := Vector2(rng.randf() * size, rng.randf() * size)
		var dir := Vector2.from_angle(rng.randf() * TAU)
		var width := rng.randf_range(1.0, 2.2) if v < 3 else rng.randf_range(0.6, 1.2)
		for i in rng.randi_range(20, 36):
			pts.append(q)
			radii.append(width * (0.6 + 0.4 * sin(i * 0.7)))
			dir = dir.rotated(rng.randf_range(-0.45, 0.45))
			q += dir * 8.0
		var col := Color(0.11, 0.025, 0.03) if v < 3 else Color(0.075, 0.02, 0.025)
		for ox in [-size, 0, size]:
			for oy in [-size, 0, size]:
				var moved := PackedVector2Array()
				for pt in pts:
					moved.append(pt + Vector2(ox, oy))
				p.tube(moved, radii, col, col.darkened(0.3), 0.8, 0.3, 0.0)
	p.grit(62, 0.25)
	_veins = UiCache.keep("frm_veins", p)
	return _veins


## A raised ring `width` pixels inside the outline (a bone or blood edge).
static func _edge(p: UiPaint, color: Color, sh: float, width: float = 5.0) -> void:
	for y in p.h:
		for x in p.w:
			var d := UiPaint.rect_inside(x + 0.5, y + 0.5, 0, 0, p.w, p.h, 5.0) - OUT
			if d < 0.0 or d > width:
				continue
			var k := sin(PI * d / width)
			var i := y * p.w + x
			p.put(i, color.lerp(color.lightened(0.25), k), p.height[i] + 3.0 * k, sh, 1.0)


## A wet blood frame (Jacob likes it): a raised wet rim inside the outline,
## clots in the corners, drips running down from the top (kept inside the top
## margin, which isn't tiled), and a darker pool along the bottom. `bright`:
## fresher, with a stronger shine.
static func _blood_frame(p: UiPaint, margin: int, p_seed: int, bright: bool) -> void:
	var tw := p.w - 2 * margin
	var th := p.h - 2 * margin
	var lumps := UiPaint.TileNoise.new(tw, th, p_seed, 0.06, 2)
	var sh := 1.0 if bright else 0.65
	var top := BLOOD.lerp(BLOOD_WET, 0.35 if bright else 0.1)
	for y in p.h:
		for x in p.w:
			var d := UiPaint.rect_inside(x + 0.5, y + 0.5, 0, 0, p.w, p.h, 5.0) - OUT
			var bottom := (p.h - OUT) - (y + 0.5)
			var n := lumps.at(x - margin, y - margin)
			var width := 7.0 + 3.0 * n + (6.0 if bottom < 16.0 else 0.0)
			if d < 0.0 or d > width + 1.0:
				continue
			var k := clampf(1.0 - d / width, 0.0, 1.0)
			var i := y * p.w + x
			var c := BLOOD_DARK.lerp(top, k) if bottom >= 16.0 else BLOOD_DARK.lerp(BLOOD, k * 0.6)
			p.put(i, c, p.height[i] + 1.5 + 1.3 * sqrt(k) * (0.8 + 0.4 * n), sh if bottom >= 16.0 else sh * 0.4, clampf(width + 0.5 - d, 0.0, 1.0))
	var rng := RandomNumberGenerator.new()
	rng.seed = p_seed
	for n in 5:  # Drips down from the top rim.
		var x := float(margin) + rng.randf() * tw
		var length := rng.randf_range(3.0, margin - 11.0)
		var r := rng.randf_range(1.4, 2.2)
		var pts := PackedVector2Array([Vector2(x, 8.0), Vector2(x, 8.0 + length)])
		p.tube(pts, PackedFloat32Array([r, r * 0.8]), BLOOD, BLOOD_DARK, 1.5, sh, 0.0)
		p.dome(x, 8.0 + length + r * 0.4, r * 1.25, top, 2.0, sh, 0.0)  # A bead at the end.
	for c in [Vector2(9, 9), Vector2(p.w - 9, 9), Vector2(9, p.h - 9), Vector2(p.w - 9, p.h - 9)]:
		p.blob(c.x, c.y, 4.5, 4.0, BLOOD_DARK.lerp(BLOOD, 0.3), BLOOD_DARK, 2.5, sh * 0.6, 0.0, true)  # Clots.


## A blood-soaked left edge with runs down it (the active tab).
static func _blood_side(p: UiPaint, margin: int, p_seed: int) -> void:
	var lumps := UiPaint.TileNoise.new(p.w - 2 * margin, p.h - 2 * margin, p_seed, 0.1, 2)
	for y in p.h:
		for x in range(int(OUT), margin):
			var d := UiPaint.rect_inside(x + 0.5, y + 0.5, 0, 0, p.w, p.h, 5.0)
			if d < OUT:
				continue
			var n := lumps.at(x - margin, y - margin)
			var width := 7.0 + 8.0 * n
			var e := x + 0.5 - OUT
			if e > width + 1.0:
				continue
			var k := clampf(1.0 - e / width, 0.0, 1.0)
			var i := y * p.w + x
			p.put(i, BLOOD_DARK.lerp(BLOOD.lerp(BLOOD_WET, 0.25), k), p.height[i] + 1.0 + 2.0 * sqrt(k), 0.9,
					clampf(width + 0.5 - e, 0.0, 1.0))


## A row of vertebrae `inset` pixels inside the edge: bone knobs every 12 px
## (the panel's centre tile is a multiple of 12, so it tiles cleanly).
static func _bone_trim(p: UiPaint, inset: int) -> void:
	var c := float(inset) + 2.0
	var x := c + 6.0
	while x < p.w - c:
		p.blob(x, c, 4.6, 3.0, BONE_LIGHT.darkened(0.1), BONE_DARK, 2.5, 0.3, 1.2)
		p.blob(x, p.h - c, 4.6, 3.0, BONE_LIGHT.darkened(0.1), BONE_DARK, 2.5, 0.3, 1.2)
		x += 12.0
	var y := c + 6.0
	while y < p.h - c:
		p.blob(c, y, 3.0, 4.6, BONE_LIGHT.darkened(0.1), BONE_DARK, 2.5, 0.3, 1.2)
		p.blob(p.w - c, y, 3.0, 4.6, BONE_LIGHT.darkened(0.1), BONE_DARK, 2.5, 0.3, 1.2)
		y += 12.0


## A bone plate filling the canvas: polished and bulging in the middle,
## darker toward the rim, pores, hairline cracks, a dark outline. Pores wrap
## with the centre tile.
static func _bone_plate(p: UiPaint, margin: int, p_seed: int, radius: float) -> void:
	var tw := p.w - 2 * margin
	var th := p.h - 2 * margin
	var grain := UiPaint.TileNoise.new(tw, th, p_seed, 0.2, 3)
	var pores := UiPaint.TileNoise.new(tw, th, p_seed + 1, 0.35, 1)
	var cracks := p._scratches(tw, th, p_seed + 2, 0.6)
	for y in p.h:
		for x in p.w:
			var d := UiPaint.rect_inside(x + 0.5, y + 0.5, 0, 0, p.w, p.h, radius)
			if d <= -0.5:
				continue
			var i := y * p.w + x
			var tx := x - margin
			var ty := y - margin
			var v := absf((y + 0.5) / p.h - 0.5) * 2.0  # 0 middle, 1 edge.
			var g := grain.at(tx, ty)
			var c := BONE_LIGHT.lerp(BONE_DARK, v * v * 0.9) * (0.9 + 0.2 * g)
			var t := clampf((d - OUT) / 7.0, 0.0, 1.0)
			var hgt := t * t * (3.0 - 2.0 * t) * 3.5 + (1.0 - v * v) * 2.0 + (g - 0.5) * 0.25
			var pn := pores.at(tx, ty)
			if pn > 0.8:
				var k := (pn - 0.8) / 0.2
				c = c.darkened(0.4 * k)
				hgt -= k * 1.2
			var cr := cracks[posmod(ty, th) * tw + posmod(tx, tw)]
			if cr > 0.3:
				c = c.lerp(BONE_DARK.darkened(0.4), cr * 0.7)
				hgt -= cr * 0.8
			if d < OUT:
				c = OUTLINE
			p.put(i, c, hgt, 0.35, clampf(d + 0.5, 0.0, 1.0))


## A horned skull (ornament for frame corners, after grimdark ARPG menus):
## cracked bone, deep dark sockets with a dim red glint, teeth, horns curling
## up and out. `scale`: screen pixels per unit of its 24 x 20 design. `lit`:
## the eye glints flare (the picker flickers between the two).
static func skull_texture(scale: int = SCALE, lit: bool = false) -> Texture2D:
	var key := StringName("_skull%d%s" % [scale, "lit" if lit else ""])
	if _cache.has(key):
		return _cache[key]
	var disk := UiCache.fetch("frm_" + key)
	if disk != null:
		_cache[key] = disk
		return disk
	var s := float(scale)
	var p := UiPaint.new(24 * scale, 20 * scale)
	for side in [-1.0, 1.0]:  # Horns: out from the temples, curling up and out.
		var pts := PackedVector2Array()
		var radii := PackedFloat32Array()
		for k in 9:
			var t := k / 8.0
			var at := Vector2(6.0 - 4.6 * t - 0.8 * sin(t * PI), 9.0 - 8.0 * t)
			if side > 0.0:
				at.x = 24.0 - at.x
			pts.append(at * s)
			radii.append(lerpf(1.5, 0.25, t) * s)
		p.tube(pts, radii, BONE_DARK, BONE_LIGHT, 1.2 * s, 0.35, 0.5 * s)
	p.blob(12.0 * s, 15.8 * s, 4.3 * s, 2.9 * s, BONE, BONE_DARK, 1.6 * s, 0.25, 0.5 * s)  # The jaw.
	p.blob(12.0 * s, 9.6 * s, 6.6 * s, 6.1 * s, BONE_LIGHT, BONE_DARK, 2.2 * s, 0.3, 0.5 * s)  # The cranium.
	for k in 6:  # Teeth: grooves between them.
		var x := (9.5 + k) * s
		p.groove(PackedVector2Array([Vector2(x, 15.0 * s), Vector2(x, 17.8 * s)]), 0.35 * s, 0.6 * s, OUTLINE, 0.8)
	p.groove(PackedVector2Array([Vector2(8.6 * s, 16.2 * s), Vector2(15.4 * s, 16.2 * s)]), 0.3 * s, 0.4 * s, OUTLINE, 0.6)
	p.groove(PackedVector2Array([Vector2(13.0 * s, 4.0 * s), Vector2(14.0 * s, 5.6 * s), Vector2(13.6 * s, 7.4 * s)]),
			0.3 * s, 0.5 * s, BONE_DARK, 0.5)  # A crack.
	p.blob(12.0 * s, 13.4 * s, 0.9 * s, 1.0 * s, OUTLINE, OUTLINE, -1.0 * s, 0.0, 0.0)  # The nose.
	for eye in [Vector2(9.2, 11.0), Vector2(14.8, 11.0)]:  # Sockets, deep.
		p.blob(eye.x * s, eye.y * s, 2.0 * s, 1.8 * s, OUTLINE, BONE_DARK.darkened(0.6), -1.5 * s, 0.0, 0.0)
		var glint := Color(1.0, 0.55, 0.4) if lit else BLOOD_WET.darkened(0.3)
		var r := (0.55 if lit else 0.4) * s
		_glow_dot(p, eye.x * s, (eye.y + 0.2) * s, r, glint)
	p.grit(91 + scale, 0.25, 0.6)
	_cache[key] = UiCache.keep("frm_" + key, p)
	return _cache[key]


## A small self-lit dot with a soft halo (an eye glint, a hot spot).
static func _glow_dot(p: UiPaint, cx: float, cy: float, r: float, c: Color) -> void:
	var ext := r * 2.0
	for y in range(maxi(int(cy - ext), 0), mini(int(cy + ext) + 1, p.h)):
		for x in range(maxi(int(cx - ext), 0), mini(int(cx + ext) + 1, p.w)):
			var d := Vector2(x + 0.5 - cx, y + 0.5 - cy).length()
			var k := clampf(1.0 - (d - r) / (ext - r), 0.0, 1.0) if d > r else 1.0
			if k <= 0.0:
				continue
			var i := y * p.w + x
			p.put(i, p.color[i].lerp(c, k), p.height[i], 0.0, k if p.alpha[i] <= 0.0 else 1.0)
			p.glow[i] = maxf(p.glow[i], k)


## A bone knuckle cap for a frame corner, with a little spike pointing out of
## the corner. `corner`: 0 top left, 1 top right, 2 bottom left, 3 bottom right.
static func corner_texture(corner: int) -> Texture2D:
	var key := StringName("_corner%d" % corner)
	if _cache.has(key):
		return _cache[key]
	var disk := UiCache.fetch("frm_" + key)
	if disk != null:
		_cache[key] = disk
		return disk
	# Painted mirrored (not flipped after), so the light still falls from the top left.
	var fx := 40.0 if corner == 1 or corner == 3 else 0.0
	var fy := 40.0 if corner >= 2 else 0.0
	var at := func(v: Vector2) -> Vector2:
		return Vector2(absf(fx - v.x), absf(fy - v.y))
	var p := UiPaint.new(40, 40)
	p.tube(PackedVector2Array([at.call(Vector2(14, 14)), at.call(Vector2(3, 3))]), PackedFloat32Array([4.0, 0.8]), BONE, BONE_LIGHT, 3.0, 0.3, 1.5)
	var c: Vector2 = at.call(Vector2(22, 22))
	p.dome(c.x, c.y, 13.0, BONE_LIGHT, 6.0, 0.3, 2.0)
	p.dome(c.x, c.y, 2.5, BONE_DARK, -1.5, 0.0, 0.0)  # A pit in the knuckle.
	p.grit(95, 0.25, 0.6)
	_cache[key] = UiCache.keep("frm_" + key, p)
	return _cache[key]
