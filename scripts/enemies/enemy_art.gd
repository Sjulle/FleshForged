class_name EnemyArt
extends RefCounted
## Stand-in enemy art generated in code, in the same style as the character
## (plain fills, then a dark warm outline). Enemies face the character, so the
## camera sees their front. Feet at the bottom row of the image.

const OUTLINE := Color(0.17, 0.07, 0.06)
const FLESH := Color(0.7, 0.36, 0.34)
const FLESH_LIGHT := Color(0.84, 0.52, 0.47)
const FLESH_SHADE := Color(0.52, 0.23, 0.24)
const FLESH_DEEP := Color(0.36, 0.13, 0.15)
const RAW := Color(0.62, 0.12, 0.13)
const BONE := Color(0.88, 0.83, 0.72)
const EYE := Color(1.0, 0.86, 0.3)
const MOUTH := Color(0.18, 0.04, 0.05)


## Small, hunched, spidery: a fleshy body on thin legs, bone spikes on its back.
## 32x24 px.
static func crawler() -> Image:
	var img := _new_image(32, 24)
	for side in [-1, 1]:  # Back legs, then front legs.
		_thick_line(img, Vector2(16 + 8 * side, 11), Vector2(16 + 14 * side, 20), FLESH_DEEP, 1)
		_thick_line(img, Vector2(16 + 5 * side, 15), Vector2(16 + 11 * side, 22), FLESH_SHADE, 2)
	_ellipse(img, 16, 11, 10, 6, FLESH)
	_ellipse(img, 16, 8, 7, 3, FLESH_LIGHT)
	_ellipse(img, 16, 14, 9, 2, FLESH_SHADE)
	_ellipse(img, 21, 9, 2, 2, RAW)  # Tumour.
	for spike in [[10, 6, 9, 2], [16, 5, 16, 1], [22, 6, 23, 2]]:
		_thick_line(img, Vector2(spike[0], spike[1]), Vector2(spike[2], spike[3]), BONE, 1)
	_ellipse(img, 16, 15, 5, 4, FLESH_SHADE)  # Head, low at the front.
	_rect(img, 13, 14, 2, 1, EYE)
	_rect(img, 18, 14, 2, 1, EYE)
	_rect(img, 14, 17, 5, 1, MOUTH)
	for x in [14, 16, 18]:
		img.set_pixel(x, 17, BONE)  # Teeth.
	_outline(img)
	return img


## Big and lumpy: a huge torso with exposed ribs, long heavy arms, a small head
## sunk between the shoulders, tumours and a stitched belly. 40x44 px.
static func brute() -> Image:
	var img := _new_image(40, 44)
	_rect(img, 13, 34, 5, 8, FLESH_SHADE)  # Legs.
	_rect(img, 22, 34, 5, 8, FLESH_SHADE)
	_rect(img, 12, 41, 7, 2, FLESH_DEEP)
	_rect(img, 21, 41, 7, 2, FLESH_DEEP)
	for x in [6, 34]:  # Arms and fists.
		_ellipse(img, x, 25, 4, 10, FLESH)
		_ellipse(img, x + (-1 if x < 20 else 1), 27, 2, 7, FLESH_SHADE)
		_ellipse(img, x, 36, 4, 4, FLESH_SHADE)
	_ellipse(img, 20, 23, 13, 13, FLESH)  # Torso.
	_ellipse(img, 18, 17, 8, 5, FLESH_LIGHT)
	_ellipse(img, 20, 29, 8, 6, FLESH_LIGHT)  # Belly.
	for y in [19, 22]:  # Exposed ribs.
		_rect(img, 12, y, 5, 1, BONE)
		_rect(img, 12, y + 1, 5, 1, FLESH_DEEP)
		_rect(img, 23, y, 5, 1, BONE)
		_rect(img, 23, y + 1, 5, 1, FLESH_DEEP)
	_rect(img, 20, 25, 1, 9, FLESH_DEEP)  # Stitched belly.
	for y in [26, 29, 32]:
		img.set_pixel(19, y, FLESH_DEEP)
		img.set_pixel(21, y, FLESH_DEEP)
	_ellipse(img, 29, 13, 3, 3, RAW)  # Tumours.
	_ellipse(img, 10, 15, 2, 2, RAW)
	img.set_pixel(28, 12, FLESH_LIGHT)
	_ellipse(img, 20, 10, 5, 5, FLESH_SHADE)  # Head.
	_rect(img, 17, 9, 2, 1, EYE)
	_rect(img, 21, 9, 2, 1, EYE)
	_rect(img, 18, 13, 5, 2, MOUTH)
	for x in [18, 20, 22]:
		img.set_pixel(x, 13, BONE)  # Teeth.
	_outline(img)
	return img


## The same shape in solid white, for the hit flash.
static func white_silhouette(img: Image) -> Image:
	var out := img.duplicate() as Image
	for y in out.get_height():
		for x in out.get_width():
			if out.get_pixel(x, y).a > 0.0:
				out.set_pixel(x, y, Color.WHITE)
	return out


# --- Drawing helpers ---

static func _new_image(w: int, h: int) -> Image:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	return img


static func _rect(img: Image, x: int, y: int, w: int, h: int, color: Color) -> void:
	img.fill_rect(Rect2i(x, y, w, h), color)


static func _ellipse(img: Image, cx: float, cy: float, rx: float, ry: float, color: Color) -> void:
	for y in range(floori(cy - ry), ceili(cy + ry) + 1):
		for x in range(floori(cx - rx), ceili(cx + rx) + 1):
			var dx := (x - cx) / rx
			var dy := (y - cy) / ry
			if dx * dx + dy * dy <= 1.0:
				_px(img, x, y, color)


static func _thick_line(img: Image, a: Vector2, b: Vector2, color: Color, width: int) -> void:
	var steps := maxi(1, ceili(maxf(absf(b.x - a.x), absf(b.y - a.y))))
	for i in steps + 1:
		var p := a.lerp(b, float(i) / steps)
		for o in width:
			_px(img, roundi(p.x) + o, roundi(p.y), color)


static func _px(img: Image, x: int, y: int, color: Color) -> void:
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
		img.set_pixel(x, y, color)


## Every empty pixel next to a filled one becomes outline.
static func _outline(img: Image) -> void:
	var src := img.duplicate() as Image
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	for y in img.get_height():
		for x in img.get_width():
			if src.get_pixel(x, y).a > 0.0:
				continue
			for d in dirs:
				var n := Vector2i(x, y) + d
				if n.x >= 0 and n.y >= 0 and n.x < img.get_width() and n.y < img.get_height() \
						and src.get_pixelv(n).a > 0.0:
					img.set_pixel(x, y, OUTLINE)
					break
