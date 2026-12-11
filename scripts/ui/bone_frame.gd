class_name BoneFrame
extends Control
## Big bones along the edges of a panel (Jacob: the edges of the UI made of
## big bones, in place of the iron brackets and horned skulls): a long bone
## on each side (BoneArt.long_bone, its shaft stretched to fit) lying on the
## panel's border, a knotted joint on each corner (BoneArt.knuckle), all lit
## by the screen's UiLight. Follows `target` (moves, resizes, hides with it);
## put it on an overlay layer over the panels. Never catches taps.

var target: Control
var light: UiLight
var inset := 12.0  ## From the panel's edge to the bones' centre line.
var sides := [true, true, true, true]  ## Top, bottom, left, right.
## Extra padding the bones add inside a panel.
const PAD := 8.0

var _bones: Array[NinePatchRect] = []
var _knuckles: Array[TextureRect] = []


func _init(p_target: Control, p_light: UiLight, p_inset: float = 12.0) -> void:
	target = p_target
	light = p_light
	inset = p_inset
	mouse_filter = MOUSE_FILTER_IGNORE


func _ready() -> void:
	# Keep the panel's text and content clear of the bones.
	if target is PanelContainer:
		var box := target.get_theme_stylebox(&"panel").duplicate() as StyleBox
		for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			box.set_content_margin(side, box.get_content_margin(side) + PAD)
		target.add_theme_stylebox_override(&"panel", box)
	for side in 4:
		var vertical := side >= 2
		var art := BoneArt.long_bone(vertical)
		var bone := NinePatchRect.new()
		bone.texture = art[0]
		bone.material = light.lit_for(art[1])
		bone.texture_filter = TEXTURE_FILTER_LINEAR
		bone.mouse_filter = MOUSE_FILTER_IGNORE
		var end := int(BoneArt.LONG_END * BoneArt.RES_SCALE)
		if vertical:
			bone.patch_margin_top = end
			bone.patch_margin_bottom = end
		else:
			bone.patch_margin_left = end
			bone.patch_margin_right = end
		bone.scale = Vector2.ONE / BoneArt.RES_SCALE  # Painted at 2x.
		bone.visible = sides[side]
		add_child(bone)
		_bones.append(bone)
	for corner in 4:
		var art := BoneArt.knuckle(corner)
		var knuckle := TextureRect.new()
		knuckle.texture = art[0]
		knuckle.material = light.lit_for(art[1])
		knuckle.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		knuckle.stretch_mode = TextureRect.STRETCH_SCALE
		knuckle.size = BoneArt.KNUCKLE_SIZE
		knuckle.texture_filter = TEXTURE_FILTER_LINEAR
		knuckle.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(knuckle)
		_knuckles.append(knuckle)
	target.item_rect_changed.connect(_place)
	target.visibility_changed.connect(_place)
	_place.call_deferred()


func _process(_delta: float) -> void:
	visible = target.is_visible_in_tree()


func _place() -> void:
	if not is_instance_valid(target):
		return
	visible = target.is_visible_in_tree()
	var r := target.get_global_rect()
	global_position = r.position
	size = r.size
	var thick := BoneArt.LONG_SIZE.y
	var k := BoneArt.RES_SCALE
	var a := Vector2(inset, inset)  # Corner centres.
	var b := r.size - Vector2(inset, inset)
	var length_x := b.x - a.x
	var length_y := b.y - a.y
	# Top and bottom (along x), left and right (along y); painted at 2x.
	_bones[0].position = Vector2(a.x, a.y - thick * 0.5)
	_bones[0].size = Vector2(length_x, thick) * k
	_bones[1].position = Vector2(a.x, b.y - thick * 0.5)
	_bones[1].size = Vector2(length_x, thick) * k
	_bones[2].position = Vector2(a.x - thick * 0.5, a.y)
	_bones[2].size = Vector2(thick, length_y) * k
	_bones[3].position = Vector2(b.x - thick * 0.5, a.y)
	_bones[3].size = Vector2(thick, length_y) * k
	var corners := [a, Vector2(b.x, a.y), Vector2(a.x, b.y), b]
	for corner in 4:
		_knuckles[corner].position = (corners[corner] as Vector2) - BoneArt.KNUCKLE_SIZE * 0.5
