class_name UiPaint
extends RefCounted
## A painting canvas for the UI at full screen resolution (high fidelity
## Phase 4; the UI was chunky pixel art blown up 4x). Every pixel has a colour,
## a height (in screen pixels), a shine (0 matte .. 1 wet), a coverage (alpha)
## and a glow (self-lit, 0..1). Shapes are painted in (plates with bevels,
## domes, round bars, carved grooves), then image() lights it from the top
## left like the world's materials: slopes catch the light or fall into
## shadow, wet and polished parts get a highlight.
## Textures that tile (9-slice centres, strips) take their noise and fine
## detail from a wrapping tile (`TileNoise`, `margin` arguments).

const LIGHT := Vector3(-0.42, -0.62, 0.66)  # x right, y down, z out of the screen.

var w: int
var h: int
var color := PackedColorArray()
var height := PackedFloat32Array()
var shine := PackedFloat32Array()
var alpha := PackedFloat32Array()
var glow := PackedFloat32Array()


## Wrapping noise (0..1) over a `tw` x `th` tile; at() wraps any x, y onto it.
class TileNoise:
	var tw: int
	var th: int
	var data: PackedByteArray

	func _init(p_tw: int, p_th: int, p_seed: int, frequency: float, octaves: int = 3) -> void:
		tw = maxi(p_tw, 1)
		th = maxi(p_th, 1)
		var fn := FastNoiseLite.new()
		fn.seed = p_seed
		fn.frequency = frequency
		fn.fractal_octaves = octaves
		fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		var img := fn.get_seamless_image(tw, th, false, false, 0.1, true)
		img.convert(Image.FORMAT_L8)
		data = img.get_data()

	func at(x: int, y: int) -> float:
		return data[posmod(y, th) * tw + posmod(x, tw)] / 255.0


func _init(p_w: int, p_h: int) -> void:
	w = p_w
	h = p_h
	var n := w * h
	color.resize(n)
	color.fill(Color(0, 0, 0))
	for a: PackedFloat32Array in [height, shine, alpha, glow]:
		a.resize(n)
		a.fill(0.0)


## Lays `c` over pixel `i` with coverage `cov` (on empty pixels it just sets it).
func put(i: int, c: Color, hgt: float, sh: float, cov: float) -> void:
	if cov <= 0.0:
		return
	if alpha[i] <= 0.001:
		color[i] = c
		height[i] = hgt
		shine[i] = sh
	else:
		color[i] = color[i].lerp(c, cov)
		height[i] = lerpf(height[i], hgt, cov)
		shine[i] = lerpf(shine[i], sh, cov)
	alpha[i] = maxf(alpha[i], cov)


## Distance from (x, y) to the edge of a rounded rectangle, positive inside.
static func rect_inside(x: float, y: float, rx: float, ry: float, rw: float, rh: float, r: float) -> float:
	var qx := absf(x - rx - rw * 0.5) - (rw * 0.5 - r)
	var qy := absf(y - ry - rh * 0.5) - (rh * 0.5 - r)
	return -(Vector2(maxf(qx, 0.0), maxf(qy, 0.0)).length() + minf(maxf(qx, qy), 0.0) - r)


## An iron plate filling the canvas: a dark outline, a bevel (`raised`: it
## stands up, lit top-left and shadowed bottom-right; else it is recessed),
## grain, mottling, pits, scratches (bright fresh metal on raised plates),
## edges worn bright, rivets in the corners, rust running down from the top
## edge and blotting the bottom (`rust` 0..1). `margin`: the 9-slice margin;
## fine detail wraps with the centre tile, rust stays in the margins.
## `sides` false: only the top and bottom edges (a strip that tiles sideways).
func plate(margin: int, p_seed: int, fill: Color, raised: bool, rust: float, rivets: bool,
		sides: bool = true, bevel: float = 7.0, radius: float = 5.0) -> void:
	var tw := w - 2 * margin
	var th := h - 2 * margin
	var grain := TileNoise.new(tw, th, p_seed, 0.3, 2)
	var mottle := TileNoise.new(tw, th, p_seed + 1, 0.035, 3)
	var pits := TileNoise.new(tw, th, p_seed + 2, 0.22, 1)
	var rust_n := TileNoise.new(tw, th, p_seed + 4, 0.08, 3)
	var scratch := _scratches(tw, th, p_seed + 3, 1.0 if raised else 0.5)
	var out := 2.5
	var streaks := _streaks(tw, p_seed + 5, rust, maxf(margin - out - 2.0, 3.0))
	for y in h:
		for x in w:
			var d: float
			if sides:
				d = rect_inside(x + 0.5, y + 0.5, 0, 0, w, h, radius)
			else:
				d = minf(y + 0.5, h - y - 0.5)
			if d <= -0.5:
				continue
			var i := y * w + x
			var tx := x - margin
			var ty := y - margin
			var g := grain.at(tx, ty)
			var m := mottle.at(tx, ty)
			var c := fill * (0.72 + 0.56 * m) * (0.94 + 0.12 * g)
			var hgt := (g - 0.5) * 0.15
			var sh := 0.3 if raised else 0.12
			var t := clampf((d - out) / bevel, 0.0, 1.0)
			var ramp := t * t * (3.0 - 2.0 * t)
			hgt += (ramp if raised else 1.0 - ramp) * 4.0
			if raised and t < 1.0:  # Worn bright where the bevel turns.
				c = c.lerp(UiFrames.IRON_EDGE, (0.25 + 0.4 * clampf(m * 1.8 - 0.4, 0.0, 1.0)) * (1.0 - t))
			elif not raised and t < 1.0:  # Grime gathered in the recess's corner.
				c = c.darkened(0.25 * (1.0 - t))
			var p := pits.at(tx, ty)
			if p > 0.8:
				var k := (p - 0.8) / 0.2
				hgt -= k * 1.2
				c = c.darkened(0.3 * k)
			var s := scratch[posmod(ty, th) * tw + posmod(tx, tw)]
			if s > 0.0:
				hgt -= s * 0.7
				c = c.lerp(UiFrames.IRON_EDGE.lerp(UiFrames.BONE_LIGHT, 0.25), s * (0.5 if raised else 0.18))
				sh = maxf(sh, s * 0.6)
			if rust > 0.0:
				var r := 0.0
				var st: Vector2 = streaks[posmod(tx, tw)]
				var below := y - out
				if st.x > 0.0 and below >= 0.0 and below < st.y:
					r = st.x * (1.0 - below / st.y)
				var b := clampf((y - (h - margin)) / maxf(margin - out, 1.0), 0.0, 1.0)
				if b > 0.0:
					r = maxf(r, smoothstep(0.52, 0.68, rust_n.at(tx, ty) + b * 0.3 * rust) * b * minf(rust, 1.0) * 0.55)
				if r > 0.0:
					var rc := UiFrames.RUST.darkened(0.25).lerp(UiFrames.RUST_LIGHT.darkened(0.3), rust_n.at(tx + 31, ty + 7))
					c = c.lerp(rc, r)
					hgt += r * g * 1.2
					sh *= 1.0 - r
			if d < out:  # The dark outline.
				c = UiFrames.OUTLINE
				sh = 0.0
			put(i, c, hgt, sh, clampf(d + 0.5, 0.0, 1.0))
	if rivets:
		var at := minf(margin * 0.7, 14.0)
		for v in [Vector2(at, at), Vector2(w - at, at), Vector2(at, h - at), Vector2(w - at, h - at)]:
			dome(v.x, v.y, 4.0, UiFrames.IRON_LIGHT, 2.5, 0.6, 1.5)


## Scratches: thin short lines on a wrapping tile (0..1 strength per pixel).
func _scratches(tw: int, th: int, p_seed: int, amount: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(tw * th)
	out.fill(0.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = p_seed
	for n in int(tw * th / 2200.0 * amount) + 1:
		var p := Vector2(rng.randf() * tw, rng.randf() * th)
		var dir := Vector2.from_angle(rng.randf_range(-0.9, 0.2))
		var length := rng.randf_range(5.0, 22.0)
		var strength := rng.randf_range(0.4, 1.0)
		for k in int(length * 2.0):
			var q := p + dir * k * 0.5
			var xi := int(floor(q.x))
			var yi := int(floor(q.y))
			var cov := clampf(1.2 - Vector2(xi + 0.5, yi + 0.5).distance_to(q) * 1.4, 0.0, 1.0) * strength
			var j := posmod(yi, th) * tw + posmod(xi, tw)
			out[j] = maxf(out[j], cov)
	return out


## Rust streaks down from the top edge: per tile column (strength, length).
func _streaks(tw: int, p_seed: int, rust: float, max_length: float) -> Array[Vector2]:
	var out: Array[Vector2] = []
	out.resize(tw)
	out.fill(Vector2.ZERO)
	var rng := RandomNumberGenerator.new()
	rng.seed = p_seed
	for n in ceili(rust * tw * 0.03):
		var x0 := rng.randi_range(0, tw - 1)
		var width := rng.randi_range(2, 6)
		var strength := rng.randf_range(0.5, 1.0)
		var length := rng.randf_range(max_length * 0.3, max_length)
		for k in width:
			var v := Vector2(strength * sin(PI * (k + 0.5) / width), length)
			var j := posmod(x0 + k, tw)
			if v.x > out[j].x:
				out[j] = v
	return out


## A dome (rivet, stud, knuckle) at (cx, cy): `r` pixels, `amp` high, with a
## dark rim `rim` pixels wide.
func dome(cx: float, cy: float, r: float, c: Color, amp: float, sh: float, rim: float = 1.5) -> void:
	blob(cx, cy, r, r, c, c, amp, sh, rim)


## An ellipse bulging out (`amp` pixels high in the middle; negative = a pit),
## `edge` colour toward its rim, `c` in the middle, with a dark rim.
func blob(cx: float, cy: float, rx: float, ry: float, c: Color, edge: Color, amp: float, sh: float,
		rim: float = 1.5, merge: bool = false) -> void:
	var ext := maxf(rx, ry) + rim + 1.0
	for y in range(maxi(int(cy - ext), 0), mini(int(cy + ext) + 1, h)):
		for x in range(maxi(int(cx - ext), 0), mini(int(cx + ext) + 1, w)):
			var q := Vector2((x + 0.5 - cx) / rx, (y + 0.5 - cy) / ry).length()
			var px := (1.0 - q) * minf(rx, ry)  # Roughly pixels inside the rim.
			var i := y * w + x
			if rim > 0.0 and px > -rim - 0.5 and px < 0.5:
				put(i, UiFrames.OUTLINE, height[i] if alpha[i] > 0.0 else 0.0, 0.0, clampf(px + rim + 0.5, 0.0, 1.0) * (1.0 if merge == false else 0.0))
			var cov := clampf(px + 0.5, 0.0, 1.0)
			if cov <= 0.0:
				continue
			var k := sqrt(maxf(1.0 - q * q, 0.0))
			var base := height[i] if alpha[i] > 0.0 and not merge else 0.0
			var hgt := base + amp * k
			if merge and alpha[i] > 0.0:
				hgt = maxf(height[i], amp * k)
			put(i, edge.lerp(c, k), hgt, sh, cov)


## A round bar along `points` (one radius per point), `amp` pixels high on
## its ridge, coloured from `c0` to `c1` along it, with a dark rim.
func tube(points: PackedVector2Array, radii: PackedFloat32Array, c0: Color, c1: Color, amp: float,
		sh: float, rim: float = 1.5) -> void:
	# Per pixel: the nearest point of the bar, as (excess over the radius, radius, t along).
	var best := {}
	var count := points.size()
	for s in count - 1:
		var a := points[s]
		var b := points[s + 1]
		var ra := radii[s]
		var rb := radii[s + 1]
		var ext := maxf(ra, rb) + rim + 1.0
		var lo := Vector2(minf(a.x, b.x), minf(a.y, b.y)) - Vector2(ext, ext)
		var hi := Vector2(maxf(a.x, b.x), maxf(a.y, b.y)) + Vector2(ext, ext)
		var ab := b - a
		var len2 := maxf(ab.length_squared(), 0.0001)
		for y in range(maxi(int(lo.y), 0), mini(int(hi.y) + 1, h)):
			for x in range(maxi(int(lo.x), 0), mini(int(hi.x) + 1, w)):
				var p := Vector2(x + 0.5, y + 0.5)
				var u := clampf((p - a).dot(ab) / len2, 0.0, 1.0)
				var r := lerpf(ra, rb, u)
				var e := p.distance_to(a + ab * u) - r
				var i := y * w + x
				if not best.has(i) or e < best[i].x:
					best[i] = Vector3(e, r, (s + u) / (count - 1))
	for i: int in best:
		var v: Vector3 = best[i]
		if rim > 0.0 and v.x < rim + 0.5:
			put(i, UiFrames.OUTLINE, height[i] if alpha[i] > 0.0 else 0.0, 0.0, clampf(rim + 0.5 - v.x, 0.0, 1.0))
		var cov := clampf(0.5 - v.x, 0.0, 1.0)
		if cov <= 0.0:
			continue
		var k := sqrt(maxf(1.0 - pow((v.x + v.y) / maxf(v.y, 0.01), 2.0), 0.0))
		put(i, c0.lerp(c1, v.z).lerp(c0.lerp(c1, v.z).darkened(0.35), 1.0 - k), amp * k, sh, cov)


## A groove cut along `points`: `half` pixels from its centre line to its lip,
## `depth` deep, the bottom darkened and, deep in the cut, a little `deep`
## colour (dried blood in carved runes).
func groove(points: PackedVector2Array, half: float, depth: float, deep: Color, deep_amount: float) -> void:
	var best := {}
	for s in points.size() - 1:
		var a := points[s]
		var b := points[s + 1]
		var ext := half + 1.0
		var ab := b - a
		var len2 := maxf(ab.length_squared(), 0.0001)
		for y in range(maxi(int(minf(a.y, b.y) - ext), 0), mini(int(maxf(a.y, b.y) + ext) + 1, h)):
			for x in range(maxi(int(minf(a.x, b.x) - ext), 0), mini(int(maxf(a.x, b.x) + ext) + 1, w)):
				var p := Vector2(x + 0.5, y + 0.5)
				var u := clampf((p - a).dot(ab) / len2, 0.0, 1.0)
				var dist := p.distance_to(a + ab * u)
				var i := y * w + x
				if not best.has(i) or dist < best[i]:
					best[i] = dist
	for i: int in best:
		if alpha[i] <= 0.0:
			continue
		var k := clampf(1.0 - best[i] / half, 0.0, 1.0)
		if k <= 0.0:
			continue
		var profile := sqrt(k)  # Steep walls, a rounded bottom.
		height[i] -= depth * profile
		var c := color[i].darkened(0.55 * profile)
		color[i] = c.lerp(deep, deep_amount * smoothstep(0.55, 1.0, k))
		shine[i] *= 1.0 - 0.7 * profile


## Grit over everything painted: colour and height noise, and pores (`pores`
## 0..1). Wraps over the canvas size (keeps tiling textures seamless).
func grit(p_seed: int, amount: float, pores: float = 0.0, frequency: float = 0.25) -> void:
	var n := TileNoise.new(w, h, p_seed, frequency, 2)
	var pn := TileNoise.new(w, h, p_seed + 9, 0.3, 1)
	for i in w * h:
		if alpha[i] <= 0.0 or glow[i] > 0.0:
			continue
		var x := i % w
		var y := i / w
		var g := n.at(x, y) - 0.5
		color[i] = color[i] * (1.0 + g * amount)
		height[i] += g * amount * 2.0
		if pores > 0.0:
			var p := pn.at(x, y)
			if p > 0.78:
				var k := (p - 0.78) / 0.22 * pores
				color[i] = color[i].darkened(0.45 * k)
				height[i] -= k * 1.2


## Lights the canvas (from the top left, like the world) into an image.
func image() -> Image:
	var l := LIGHT.normalized()
	var half := (l + Vector3(0, 0, 1)).normalized()
	var bytes := PackedByteArray()
	bytes.resize(w * h * 4)
	bytes.fill(0)
	for y in h:
		var y0 := maxi(y - 1, 0) * w
		var y1 := mini(y + 1, h - 1) * w
		for x in w:
			var i := y * w + x
			var a := alpha[i]
			if a <= 0.0:
				continue
			var hx := (height[y * w + mini(x + 1, w - 1)] - height[y * w + maxi(x - 1, 0)]) * 0.5
			var hy := (height[y1 + x] - height[y0 + x]) * 0.5
			var n := Vector3(-hx, -hy, 1.0).normalized()
			var lit := 0.42 + 0.58 * maxf(n.dot(l), 0.0) / l.z
			var sp := pow(maxf(n.dot(half), 0.0), 22.0) * shine[i] * 1.3
			var base := color[i]
			var c := Color(base.r * lit + sp, base.g * lit + sp * 0.93, base.b * lit + sp * 0.86)
			var gl := glow[i]
			if gl > 0.0:
				c = c.lerp(base, gl)
			var j := i * 4
			bytes[j] = clampi(int(c.r * 255.0), 0, 255)
			bytes[j + 1] = clampi(int(c.g * 255.0), 0, 255)
			bytes[j + 2] = clampi(int(c.b * 255.0), 0, 255)
			bytes[j + 3] = clampi(int(a * 255.0), 0, 255)
	return Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, bytes)


func texture() -> ImageTexture:
	return ImageTexture.create_from_image(image())


## The surface's normals (RGB, 0.5 = flat) and shine (A), for UI drawn with
## moving light (shaders/ui_lit.gdshader; Jacob: the UI lit like the world).
func normal_image() -> Image:
	var bytes := PackedByteArray()
	bytes.resize(w * h * 4)
	bytes.fill(0)
	for y in h:
		var y0 := maxi(y - 1, 0) * w
		var y1 := mini(y + 1, h - 1) * w
		for x in w:
			var i := y * w + x
			var j := i * 4
			if alpha[i] <= 0.0:
				bytes[j] = 128
				bytes[j + 1] = 128
				bytes[j + 2] = 255
				continue
			var hx := (height[y * w + mini(x + 1, w - 1)] - height[y * w + maxi(x - 1, 0)]) * 0.5
			var hy := (height[y1 + x] - height[y0 + x]) * 0.5
			var n := Vector3(-hx, -hy, 1.0).normalized()
			bytes[j] = clampi(int((n.x * 0.5 + 0.5) * 255.0), 0, 255)
			bytes[j + 1] = clampi(int((n.y * 0.5 + 0.5) * 255.0), 0, 255)
			bytes[j + 2] = clampi(int((n.z * 0.5 + 0.5) * 255.0), 0, 255)
			bytes[j + 3] = clampi(int(shine[i] * 255.0), 0, 255)
	return Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, bytes)
