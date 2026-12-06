class_name PlaceholderArt
extends RefCounted
## Stand-in character art generated in code, until real sprites exist.
##
## Every layer is a 64x64 canvas (PaperDoll.CANVAS_SIZE). The 32x48 body stands
## at the bottom centre; the free space above and to the sides is for helmet
## crests, weapons and wings. Drawn seen from behind and a little above (top of
## the head and shoulders visible) to match the 45° camera.
##
## The base body is thin and a bit creepy but clearly flesh: naked except a
## small white hip wrap. Shapes are drawn as plain fills; `_outline` adds the dark outline last.
## Parts must stay where PaperDoll's rig pivots expect them (hips, shoulders,
## neck), and left-side pieces left of the centre line, right-side ones right of it.

const CANVAS := 64
## Top-left of the 32x48 body on the canvas. All drawing below uses body coords.
const BX := 16
const BY := 16

const OUTLINE := Color(0.17, 0.07, 0.06)  # Dark warm brown: softer than black.
const WRAP := Color(0.9, 0.88, 0.82)
const WRAP_SHADE := Color(0.72, 0.69, 0.63)
const WRAP_LINE := Color(0.5, 0.47, 0.42)
const FLESH := Color(0.6, 0.12, 0.12)
const FLESH_DARK := Color(0.38, 0.06, 0.07)
const BONE := Color(0.85, 0.8, 0.7)
const METAL := Color(0.5, 0.5, 0.53)
const METAL_LIGHT := Color(0.68, 0.68, 0.7)
const METAL_DARK := Color(0.3, 0.3, 0.33)
const LEATHER := Color(0.42, 0.27, 0.17)
const LEATHER_DARK := Color(0.29, 0.18, 0.11)
const STRAP := Color(0.2, 0.12, 0.08)
const BOOT := Color(0.24, 0.16, 0.12)
const BOOT_LIGHT := Color(0.36, 0.25, 0.19)
const BLADE := Color(0.72, 0.74, 0.78)
const BLADE_LIGHT := Color(0.9, 0.92, 0.95)
const HILT := Color(0.35, 0.2, 0.12)
const WOOD_LIGHT := Color(0.5, 0.33, 0.2)
const BRUISE := Color(0.55, 0.37, 0.46)
const SCAR := Color(0.78, 0.45, 0.42)
const STITCH := Color(0.3, 0.12, 0.11)

## Sallow and pinkish, and a warm brown-grey. light/skin/shade/deep shape the
## roundness; blush warms joints and ears; vein is a faint bluish line.
const SKIN_TONES: Array[Dictionary] = [
	{
		"light": Color(0.93, 0.81, 0.73), "skin": Color(0.86, 0.71, 0.63), "shade": Color(0.72, 0.55, 0.49),
		"deep": Color(0.58, 0.42, 0.38), "blush": Color(0.86, 0.56, 0.52), "vein": Color(0.66, 0.6, 0.72),
	},
	{
		"light": Color(0.65, 0.5, 0.43), "skin": Color(0.56, 0.42, 0.36), "shade": Color(0.45, 0.33, 0.28),
		"deep": Color(0.36, 0.26, 0.22), "blush": Color(0.62, 0.38, 0.33), "vein": Color(0.43, 0.38, 0.47),
	},
]


## One texture per body part (CharacterLook.BODY_PARTS) in the given skin tone.
## Thin, but fleshy: shaded edges and a lighter middle make limbs read as round,
## and warm joints, veins, a bruise and a stitched scar make it read as skin.
static func body_parts(tone_index: int) -> Dictionary:
	var t: Dictionary = SKIN_TONES[tone_index % SKIN_TONES.size()]
	var parts := {}

	# Legs: thin, knobby knees. Tops hide under the hip wrap.
	var legs := _new_layer()
	for mirror in [false, true]:
		_rect_m(legs, 11, 31, 1, 14, t.shade, mirror)  # Outer edge.
		_rect_m(legs, 12, 31, 1, 14, t.light, mirror)  # Middle.
		_rect_m(legs, 13, 31, 1, 14, t.skin, mirror)  # Inner edge.
		_rect_m(legs, 11, 39, 1, 3, t.deep, mirror)  # Calf shadow.
		_rect_m(legs, 10, 38, 1, 1, t.blush, mirror)  # Knee knob.
		_rect_m(legs, 11, 38, 3, 1, t.blush, mirror)
		_rect_m(legs, 11, 42, 3, 1, t.shade, mirror)  # Ankle.
		_rect_m(legs, 11, 45, 3, 2, t.shade, mirror)  # Heel.
		_rect_m(legs, 12, 45, 1, 1, t.blush, mirror)
	parts["legs"] = _finish(legs)

	# Arms: long and thin, warm elbows and knuckles, a faint vein.
	for side in ["arm_left", "arm_right"]:
		var m: bool = side == "arm_right"
		var arm := _new_layer()
		_rect_m(arm, 7, 15, 1, 17, t.shade, m)  # Outer edge.
		_rect_m(arm, 8, 15, 1, 17, t.skin, m)
		_rect_m(arm, 7, 15, 2, 1, t.light, m)  # Shoulder top.
		_rect_m(arm, 8, 18, 1, 3, t.vein, m)
		_rect_m(arm, 6, 23, 1, 1, t.blush, m)  # Elbow.
		_rect_m(arm, 7, 23, 2, 1, t.blush, m)
		_rect_m(arm, 8, 26, 1, 4, t.light, m)  # Forearm.
		_rect_m(arm, 6, 32, 4, 3, t.skin, m)  # Back of the hand.
		_rect_m(arm, 6, 32, 1, 3, t.shade, m)
		_rect_m(arm, 6, 34, 4, 1, t.blush, m)  # Knuckles.
		_rect_m(arm, 6, 35, 1, 2, t.shade, m)  # Fingers.
		_rect_m(arm, 8, 35, 1, 2, t.shade, m)
		parts[side] = _finish(arm)

	# Torso: narrow, soft shading, spine groove, faint ribs, hip wrap.
	var torso := _new_layer()
	_rect(torso, 14, 11, 4, 4, t.skin)  # Neck.
	_rect(torso, 14, 11, 1, 4, t.shade)
	_rect(torso, 17, 11, 1, 4, t.shade)
	_rect(torso, 9, 14, 14, 2, t.skin)  # Shoulders.
	_rect(torso, 9, 14, 14, 1, t.light)
	_rect(torso, 11, 16, 10, 9, t.skin)  # Ribcage.
	_rect(torso, 12, 25, 8, 6, t.skin)  # Waist.
	_rect(torso, 13, 16, 2, 10, t.light)  # Light either side of the spine.
	_rect(torso, 17, 16, 2, 10, t.light)
	_rect(torso, 11, 16, 1, 9, t.shade)  # Rounded sides.
	_rect(torso, 20, 16, 1, 9, t.shade)
	_rect(torso, 12, 25, 1, 6, t.shade)
	_rect(torso, 19, 25, 1, 6, t.shade)
	_rect(torso, 15, 17, 1, 12, t.shade)  # Spine groove.
	_rect(torso, 16, 17, 1, 12, t.skin)
	for x in [12, 18]:  # Shoulder blades: soft.
		_rect(torso, x, 17, 2, 1, t.light)
		_rect(torso, x, 19, 2, 2, t.shade)
	_rect(torso, 11, 22, 2, 1, t.deep)  # One faint rib each side.
	_rect(torso, 19, 22, 2, 1, t.deep)
	_rect(torso, 13, 21, 1, 1, t.vein)  # Veins.
	_rect(torso, 14, 22, 1, 2, t.vein)
	_rect(torso, 19, 16, 1, 2, t.vein)
	_rect(torso, 17, 21, 2, 2, BRUISE)
	_rect(torso, 13, 24, 1, 5, SCAR)  # Stitched scar.
	for y in [25, 27]:
		_rect(torso, 12, y, 1, 1, STITCH)
		_rect(torso, 14, y, 1, 1, STITCH)
	_rect(torso, 18, 26, 2, 2, FLESH)  # A small fleshy growth.
	_rect(torso, 18, 26, 1, 1, FLESH_DARK)
	_rect(torso, 10, 29, 12, 5, WRAP)  # Hip wrap.
	_rect(torso, 10, 29, 12, 1, WRAP_LINE)
	_rect(torso, 13, 30, 1, 4, WRAP_SHADE)
	_rect(torso, 18, 30, 1, 4, WRAP_SHADE)
	_rect(torso, 15, 29, 2, 2, WRAP_SHADE)  # Knot.
	_rect(torso, 19, 34, 2, 2, WRAP)  # Hanging end.
	parts["torso"] = _finish(torso)

	# Head: oversized and bald, seen from behind and above.
	var head := _new_layer()
	_rect(head, 11, 1, 10, 11, t.skin)
	_rect(head, 12, 0, 8, 1, t.skin)
	for p in [Vector2i(11, 1), Vector2i(20, 1), Vector2i(11, 11), Vector2i(20, 11)]:
		_clear(head, p.x, p.y)  # Round the corners.
	_rect(head, 11, 3, 1, 7, t.shade)  # Rounded sides.
	_rect(head, 20, 3, 1, 7, t.shade)
	_rect(head, 13, 1, 6, 2, t.light)  # Scalp shine.
	_rect(head, 12, 9, 8, 2, t.shade)  # Back of the skull.
	_rect(head, 13, 10, 6, 1, t.deep)
	_rect(head, 17, 4, 1, 1, t.vein)  # A vein on the scalp.
	_rect(head, 18, 5, 1, 2, t.vein)
	_rect(head, 10, 5, 1, 3, t.shade)  # Ears, pink inside.
	_rect(head, 21, 5, 1, 3, t.shade)
	_rect(head, 10, 6, 1, 1, t.blush)
	_rect(head, 21, 6, 1, 1, t.blush)
	parts["head"] = _finish(head)

	return parts


## Test pieces for the visible gear slots: helmet, chest, boots and a sword.
static func test_gear() -> Dictionary:
	var helmet := _new_layer()
	_rect(helmet, 15, -4, 2, 4, METAL_DARK)  # Crest spike.
	_rect(helmet, 10, 0, 12, 9, METAL)
	_rect(helmet, 12, 1, 8, 2, METAL_LIGHT)
	_rect(helmet, 15, 0, 2, 9, METAL_DARK)  # Ridge.
	_rect(helmet, 10, 8, 12, 1, METAL_DARK)  # Rim.

	var chest := _new_layer()
	_rect(chest, 10, 14, 12, 15, LEATHER)
	_rect(chest, 6, 13, 6, 4, LEATHER_DARK)  # Shoulder pads.
	_rect(chest, 20, 13, 6, 4, LEATHER_DARK)
	for i in 10:  # Diagonal strap across the back.
		_rect(chest, 11 + i, 16 + i, 2, 1, STRAP)
	_rect(chest, 10, 26, 12, 2, LEATHER_DARK)  # Belt.

	var boots := _new_layer()
	for mirror in [false, true]:
		_rect_m(boots, 10, 40, 5, 7, BOOT, mirror)
		_rect_m(boots, 10, 40, 5, 1, BOOT_LIGHT, mirror)

	var sword := _new_layer()  # Held point-up in the right hand.
	_rect(sword, 26, 4, 2, 25, BLADE)
	_rect(sword, 26, 5, 1, 23, BLADE_LIGHT)
	_rect(sword, 26, 3, 1, 1, BLADE)  # Tip.
	_rect(sword, 24, 29, 6, 1, HILT)  # Crossguard.
	_rect(sword, 26, 30, 2, 5, HILT)  # Grip.
	_rect(sword, 26, 35, 2, 1, METAL_DARK)  # Pommel.

	return {
		"helmet": _finish(helmet),
		"chest": _finish(chest),
		"boots": _finish(boots),
		"main_hand": _finish(sword),
	}


## A test long axe for the main hand (same convention as the sword: pointing up,
## grip in the same spot), carried and swung like the sword. Long wooden haft and
## a bearded iron head near the top: the curved edge is on the left, which leads
## in the cleave (right, over the top, to the left), and the beard sweeps down
## along the haft so the head follows the haft's angle instead of jutting out.
## The smear covers only the head: "smear_base"/"smear_tip" (art pixels from the
## grip, pointing up) tell PaperDoll where.
static func test_axe() -> Texture2D:
	var axe := _new_layer()
	_rect(axe, 26, 1, 2, 37, HILT)  # Haft.
	_rect(axe, 26, 2, 1, 27, WOOD_LIGHT)
	_rect(axe, 26, 30, 2, 5, LEATHER_DARK)  # Grip wrap, where the sword's grip is.
	_rect(axe, 26, 31, 2, 1, STRAP)
	_rect(axe, 26, 33, 2, 1, STRAP)
	_rect(axe, 26, 38, 2, 1, METAL_DARK)  # Butt cap.
	# Head, row by row: [y, left x (the edge)]. It runs to the socket at x 25;
	# the edge curves from the toe at the top down into the beard.
	var rows := [[1, 20], [2, 19], [3, 19], [4, 19], [5, 19], [6, 20], [7, 20], [8, 21],
			[9, 21], [10, 22], [11, 22], [12, 23], [13, 24]]
	for row in rows:
		var y: int = row[0]
		var x: int = row[1]
		_rect(axe, x, y, 25 - x, 1, METAL)
		_px(axe, x, y, BLADE_LIGHT)  # Bright edge.
	_rect(axe, 21, 3, 3, 1, METAL_LIGHT)  # Cheek shine.
	_rect(axe, 22, 4, 2, 1, METAL_LIGHT)
	_rect(axe, 25, 1, 4, 8, METAL_DARK)  # Socket round the haft, and a short poll.
	var texture := _finish(axe)
	texture.set_meta("smear_base", Vector2(-4, -19))
	texture.set_meta("smear_tip", Vector2(-8, -32))
	# On the back: head up over the left shoulder, grip at the right hip.
	texture.set_meta("sheath", {"angle": -0.5, "at": Vector2(36, 46)})
	return texture


## A test recurve bow for the main hand, held in the LEFT hand (meta "hand"),
## drawn with the right. Same art convention as other main-hand weapons: pointing
## up, grip centred at PaperDoll.MAIN_GRIP. The limbs bulge to the left (toward
## the target) and their tips curve back to the right; bone tips. No string in
## the art: PaperDoll draws it live between "string_top" and "string_bottom" (art
## pixels from the grip, pointing up), so it can be pulled back to the hand.
## "kind" = "bow" picks the bow's skill (Multishot) in AutoCombat.
static func test_bow() -> Texture2D:
	var bow := _new_layer()
	for y in range(18, 46):  # Grip at body (27, 32), the row edge between 31 and 32.
		var c := (y + 0.5) - 32.0
		var off := roundi(4.2 * pow(c / 13.5, 2.0))
		if absf(c) > 12.0:
			off -= 1  # Recurve: the tips flick back.
		var x := 26 + off
		_rect(bow, x, y, 2, 1, HILT)
		_px(bow, x, y, WOOD_LIGHT)
	_rect(bow, 26, 30, 2, 4, LEATHER_DARK)  # Grip wrap.
	_rect(bow, 29, 18, 2, 2, BONE)  # Bone tips.
	_rect(bow, 29, 44, 2, 2, BONE)
	var texture := _finish(bow)
	texture.set_meta("kind", "bow")
	texture.set_meta("hand", "left")
	texture.set_meta("string_top", Vector2(4, -13.5))
	texture.set_meta("string_bottom", Vector2(4, 13.5))
	return texture


## A test cosmetic for the back slot: bony flesh wings.
static func test_wings() -> Texture2D:
	var img := _new_layer()
	for mirror in [false, true]:
		var root := _m(Vector2(11, 17), mirror)
		var tip := _m(Vector2(-13, -11), mirror)
		var low := _m(Vector2(-6, 25), mirror)
		_fill_triangle(img, root, tip, low, FLESH)
		_line(img, tip, low, FLESH_DARK)
		_line(img, root, low, FLESH_DARK)
		_line(img, tip, root.lerp(low, 0.5), FLESH_DARK)  # Finger bone shadow.
		_line(img, root, tip, BONE)  # Top bone, two pixels thick.
		_line(img, root + Vector2(0, 1), tip + Vector2(0, 1), BONE)
	return _finish(img)


# --- Drawing helpers (body coords) ---

static func _new_layer() -> Image:
	var img := Image.create(CANVAS, CANVAS, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	return img


## Adds the outline and turns the image into a texture.
static func _finish(img: Image) -> ImageTexture:
	_outline(img)
	return ImageTexture.create_from_image(img)


## Every empty pixel next to a filled one becomes outline.
static func _outline(img: Image) -> void:
	var src := img.duplicate() as Image
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	for y in CANVAS:
		for x in CANVAS:
			if src.get_pixel(x, y).a > 0.0:
				continue
			for d in dirs:
				var n := Vector2i(x, y) + d
				if n.x >= 0 and n.y >= 0 and n.x < CANVAS and n.y < CANVAS and src.get_pixelv(n).a > 0.0:
					img.set_pixel(x, y, OUTLINE)
					break


static func _rect(img: Image, x: int, y: int, w: int, h: int, color: Color) -> void:
	img.fill_rect(Rect2i(BX + x, BY + y, w, h), color)


## `_rect`, mirrored across the body's centre line when asked.
static func _rect_m(img: Image, x: int, y: int, w: int, h: int, color: Color, mirror: bool) -> void:
	_rect(img, 32 - x - w if mirror else x, y, w, h, color)


static func _clear(img: Image, x: int, y: int) -> void:
	img.set_pixel(BX + x, BY + y, Color(0, 0, 0, 0))


static func _px(img: Image, x: int, y: int, color: Color) -> void:
	var cx := BX + x
	var cy := BY + y
	if cx >= 0 and cy >= 0 and cx < CANVAS and cy < CANVAS:
		img.set_pixel(cx, cy, color)


static func _line(img: Image, a: Vector2, b: Vector2, color: Color) -> void:
	var steps := maxi(1, ceili(maxf(absf(b.x - a.x), absf(b.y - a.y))))
	for i in steps + 1:
		var p := a.lerp(b, float(i) / steps)
		_px(img, roundi(p.x), roundi(p.y), color)


static func _fill_triangle(img: Image, a: Vector2, b: Vector2, c: Vector2, color: Color) -> void:
	var min_x := floori(minf(a.x, minf(b.x, c.x)))
	var max_x := ceili(maxf(a.x, maxf(b.x, c.x)))
	var min_y := floori(minf(a.y, minf(b.y, c.y)))
	var max_y := ceili(maxf(a.y, maxf(b.y, c.y)))
	for y in range(min_y, max_y + 1):
		for x in range(min_x, max_x + 1):
			if _in_triangle(Vector2(x + 0.5, y + 0.5), a, b, c):
				_px(img, x, y, color)


static func _in_triangle(p: Vector2, a: Vector2, b: Vector2, c: Vector2) -> bool:
	var d1 := _edge(p, a, b)
	var d2 := _edge(p, b, c)
	var d3 := _edge(p, c, a)
	var has_neg := d1 < 0.0 or d2 < 0.0 or d3 < 0.0
	var has_pos := d1 > 0.0 or d2 > 0.0 or d3 > 0.0
	return not (has_neg and has_pos)


static func _edge(p: Vector2, a: Vector2, b: Vector2) -> float:
	return (p.x - b.x) * (a.y - b.y) - (a.x - b.x) * (p.y - b.y)


## Mirrors a body-coord point across the body's centre line when asked.
static func _m(p: Vector2, mirror: bool) -> Vector2:
	return Vector2(31.0 - p.x, p.y) if mirror else p
