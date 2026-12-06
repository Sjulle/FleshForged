class_name UiArt
extends RefCounted
## Placeholder pixel icons for the UI (16x16, drawn in code like the character
## art, dark outline added last). Real icons replace these later.

const SIZE := 16
const OUTLINE := Color(0.12, 0.05, 0.05)
const BLADE := Color(0.8, 0.82, 0.86)
const BLADE_LIGHT := Color(0.95, 0.96, 0.98)
const WOOD := Color(0.42, 0.26, 0.15)
const WOOD_LIGHT := Color(0.58, 0.4, 0.24)
const GUARD := Color(0.6, 0.45, 0.2)
const STRING := Color(0.9, 0.86, 0.76)
const FLETCH := Color(0.7, 0.14, 0.14)
const METAL := Color(0.55, 0.55, 0.6)
const METAL_DARK := Color(0.32, 0.32, 0.36)
const SLASH := Color(0.98, 0.93, 0.85)
const SLASH_DIM := Color(0.85, 0.55, 0.45)

static var _cache: Dictionary = {}


## The icon for a play style (&"warrior", &"archer", &"mage") or a skill id
## (&"cleave", &"multishot", &"fireball"), or &"lock". Null if there is none.
static func icon(id: StringName) -> Texture2D:
	if _cache.has(id):
		return _cache[id]
	var img: Image = null
	match id:
		&"warrior":
			img = _sword()
		&"archer":
			img = _bow()
		&"mage", &"fireball":
			_cache[id] = FX.fireball_texture()
			return _cache[id]
		&"cleave":
			img = _slash()
		&"multishot":
			img = _arrows()
		&"lock":
			img = _lock()
	if img == null:
		return null
	_outline(img)
	_cache[id] = ImageTexture.create_from_image(img)
	return _cache[id]


static func _sword() -> Image:
	var img := _blank()
	for i in 10:  # Blade, tip at the top right.
		_px(img, 4 + i, 11 - i, BLADE)
		_px(img, 5 + i, 11 - i, BLADE_LIGHT)
	_line(img, Vector2i(2, 9), Vector2i(6, 13), GUARD)  # Crossguard.
	_line(img, Vector2i(2, 13), Vector2i(3, 12), WOOD)  # Grip.
	_px(img, 1, 14, METAL_DARK)  # Pommel.
	return img


static func _bow() -> Image:
	var img := _blank()
	for y in range(1, 15):  # Limbs bulge left; tips at the right.
		var c := (y - 7.5) / 6.5
		var x := roundi(4.0 + 5.0 * c * c)
		_px(img, x, y, WOOD)
		_px(img, x + 1, y, WOOD_LIGHT)
	_line(img, Vector2i(10, 1), Vector2i(10, 14), STRING)
	_line(img, Vector2i(2, 8), Vector2i(13, 8), WOOD_LIGHT)  # Nocked arrow.
	_px(img, 14, 8, METAL)
	_px(img, 13, 7, METAL)
	_px(img, 13, 9, METAL)
	_px(img, 1, 7, FLETCH)
	_px(img, 1, 9, FLETCH)
	return img


static func _slash() -> Image:
	var img := _blank()
	var center := Vector2(8, 12)
	for y in SIZE:
		for x in SIZE:
			var v := Vector2(x + 0.5, y + 0.5) - center
			var r := v.length()
			if v.y > 1.0 or r < 5.0 or r > 8.0:
				continue
			var angle := atan2(v.x, -v.y)  # 0 = up, ± = sides.
			if absf(angle) > 1.45:
				continue
			_px(img, x, y, SLASH if r > 6.4 else SLASH_DIM)
	return img


static func _arrows() -> Image:
	var img := _blank()
	for angle in [-0.45, 0.0, 0.45]:
		var dir := Vector2(sin(angle), -cos(angle))
		var base := Vector2(8, 15)
		for i in range(1, 12):
			var p := base + dir * i
			_px(img, roundi(p.x), roundi(p.y), METAL if i >= 10 else (FLETCH if i <= 2 else WOOD_LIGHT))
	return img


static func _lock() -> Image:
	var img := _blank()
	_line(img, Vector2i(5, 3), Vector2i(5, 7), METAL)  # Shackle.
	_line(img, Vector2i(10, 3), Vector2i(10, 7), METAL)
	_line(img, Vector2i(6, 2), Vector2i(9, 2), METAL)
	for y in range(7, 14):  # Body.
		for x in range(3, 13):
			_px(img, x, y, GUARD)
	_line(img, Vector2i(3, 7), Vector2i(12, 7), Color(0.75, 0.6, 0.3))
	_px(img, 7, 9, METAL_DARK)  # Keyhole.
	_px(img, 8, 9, METAL_DARK)
	_px(img, 7, 10, METAL_DARK)
	_px(img, 7, 11, METAL_DARK)
	return img


static func _blank() -> Image:
	var img := Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	return img


static func _px(img: Image, x: int, y: int, color: Color) -> void:
	if x >= 0 and y >= 0 and x < SIZE and y < SIZE:
		img.set_pixel(x, y, color)


static func _line(img: Image, a: Vector2i, b: Vector2i, color: Color) -> void:
	var steps := maxi(absi(b.x - a.x), absi(b.y - a.y))
	for i in steps + 1:
		var t := 0.0 if steps == 0 else float(i) / steps
		_px(img, roundi(lerpf(a.x, b.x, t)), roundi(lerpf(a.y, b.y, t)), color)


## Every empty pixel next to a filled one becomes outline.
static func _outline(img: Image) -> void:
	var src := img.duplicate() as Image
	for y in SIZE:
		for x in SIZE:
			if src.get_pixel(x, y).a > 0.0:
				continue
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var n: Vector2i = Vector2i(x, y) + d
				if n.x >= 0 and n.y >= 0 and n.x < SIZE and n.y < SIZE and src.get_pixelv(n).a > 0.0:
					img.set_pixel(x, y, OUTLINE)
					break
