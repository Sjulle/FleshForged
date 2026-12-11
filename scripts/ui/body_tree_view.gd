class_name BodyTreeView
extends Control
## The body passive tree, full screen (HUD "Body" button). Ported from
## ProjectWorldscar's passive tree panel and made for a phone: the body drawn
## dark, arteries as veins (taken ones fill with blood that surges out from a
## beating heart on every beat), nodes coloured by attribute (STR red, DEX
## green, INT blue). Drag to move, pinch or the mouse wheel to zoom. Tap a node
## to read it below; tap it again to take it. Top: points left, Heart (back to
## the start), Reset, close. Bottom: the tapped node, Refund, the totals.
## Puzzle pieces (PassiveTree sockets) come in a later step.

signal closed

const BONE := SkillTreeView.BONE
const DIM := SkillTreeView.DIM
const GOOD := SkillTreeView.GOOD
const BAD := SkillTreeView.BAD
const HOT := SkillTreeView.HOT

var player: Player

var _tree: PassiveTree
var _canvas: BodyCanvas
var _light: UiLight  # A lamp hanging over the slab, swinging slowly (lights the slab and the bones).
var _slab: ColorRect  # The lit stone under the tree (shaders/body_slab.gdshader).
var _eye: GoreEye  # Grown into the frame's top right corner, following taps.
var _frame: PanelContainer
var _points: Label
var _node_name: Label
var _node_kind: Label
var _node_text: Label
var _node_hint: Label
var _totals: Label
var _refund: Button


func _ready() -> void:
	texture_filter = TEXTURE_FILTER_LINEAR
	theme = Theme.new()
	theme.default_font = UiFonts.body()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	visible = false
	var bg := TextureRect.new()
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	bg.texture = UiFrames.veins_texture()
	bg.stretch_mode = TextureRect.STRETCH_TILE
	add_child(bg)
	_light = UiLight.new()
	_light.add_light(Vector2(360, 190), Color(1.0, 0.72, 0.45), 1.0, 260.0, 0.12, 10.0, 70.0)
	_light.ambient = 0.72
	add_child(_light)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 12)
	add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	margin.add_child(column)

	# Top: title, points left, Heart, Reset, close.
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	column.add_child(top)
	var title := _label("Body", 30, BONE)
	title.add_theme_font_override("font", UiFonts.header())
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	title.size_flags_vertical = SIZE_SHRINK_CENTER
	top.add_child(title)
	_points = _label("", 24, HOT)
	_points.add_theme_font_override("font", UiFonts.header())
	_points.size_flags_vertical = SIZE_SHRINK_CENTER
	top.add_child(_points)
	var heart := _button("Heart", 22)
	heart.custom_minimum_size = Vector2(104, 56)
	heart.pressed.connect(func() -> void:
		Sfx.play(&"ui_press")
		_canvas.center_on_heart())
	top.add_child(heart)
	var reset := _button("Reset", 22)
	reset.custom_minimum_size = Vector2(104, 56)
	reset.pressed.connect(func() -> void:
		Sfx.play(&"ui_press")
		_tree.reset())
	top.add_child(reset)
	var close_button := TextureButton.new()
	close_button.texture_normal = UiOrnaments.medallion(&"normal")
	close_button.texture_hover = UiOrnaments.medallion(&"hover")
	close_button.texture_pressed = UiOrnaments.medallion(&"pressed")
	close_button.size_flags_vertical = SIZE_SHRINK_CENTER
	close_button.pressed.connect(func() -> void:
		Sfx.play(&"ui_press")
		visible = false
		closed.emit())
	top.add_child(close_button)

	# The body, in an iron frame.
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UiFrames.style(&"panel"))
	frame.size_flags_vertical = SIZE_EXPAND_FILL
	column.add_child(frame)
	_frame = frame
	_slab = ColorRect.new()
	_slab.mouse_filter = MOUSE_FILTER_IGNORE
	_slab.material = ShaderMaterial.new()
	(_slab.material as ShaderMaterial).shader = preload("res://shaders/body_slab.gdshader")
	frame.add_child(_slab)
	var beetles := Beetles.new()  # Now and then one crosses the slab, under the tree.
	beetles.max_count = 1
	beetles.respawn = Vector2(8.0, 20.0)
	frame.add_child(beetles)
	_canvas = BodyCanvas.new()
	_canvas.view = self
	_canvas.clip_contents = true
	frame.add_child(_canvas)
	_light.add_dust(frame, 12)

	# The tapped node, and the totals.
	var info := PanelContainer.new()
	info.add_theme_stylebox_override("panel", UiFrames.style(&"panel"))
	info.custom_minimum_size = Vector2(0, 230)
	column.add_child(info)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	info.add_child(box)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 10)
	box.add_child(line)
	_node_name = _label("", 28, BONE)
	_node_name.add_theme_font_override("font", UiFonts.header())
	_node_name.size_flags_horizontal = SIZE_EXPAND_FILL
	line.add_child(_node_name)
	_node_kind = _label("", 22, DIM)
	_node_kind.size_flags_vertical = SIZE_SHRINK_CENTER
	line.add_child(_node_kind)
	_refund = _button("Refund", 20)
	_refund.custom_minimum_size = Vector2(110, 48)
	_refund.pressed.connect(func() -> void:
		Sfx.play(&"ui_press")
		_tree.refund(_canvas.selected))
	line.add_child(_refund)
	_node_text = _label("", 24, BONE)
	_node_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_node_text.size_flags_vertical = SIZE_EXPAND_FILL
	box.add_child(_node_text)
	_node_hint = _label("", 22, GOOD)
	box.add_child(_node_hint)
	_totals = _label("", 22, HOT)
	box.add_child(_totals)
	# Big bones round the panels, a slow drip, an eye in the corner.
	var ornaments := Control.new()
	ornaments.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	ornaments.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(ornaments)
	ornaments.add_child(BoneFrame.new(frame, _light))
	ornaments.add_child(BoneFrame.new(info, _light))
	ornaments.add_child(UiDrips.new(frame))
	_eye = GoreEye.new(true)
	ornaments.add_child(_eye)
	var place := func() -> void:
		var r := frame.get_global_rect()
		_eye.global_position = Vector2(r.end.x, r.position.y) + Vector2(-4.0, 4.0) - _eye.corner_point()
	frame.item_rect_changed.connect(place)
	place.call_deferred()


func open() -> void:
	if _tree == null:
		_tree = player.passives
		_tree.changed.connect(_on_changed)
		_canvas.tree = _tree
		_canvas.selected = PassiveTree.HEART
		_canvas.center_on_head.call_deferred()  # Jacob: the head first, for now.
	visible = true
	_on_changed()


## Called by the canvas when a node is tapped.
func tapped(id: int) -> void:
	if id == _canvas.selected and _tree.can_allocate(id) and player.passive_points_free() > 0:
		Sfx.play(&"ui_confirm")
		_tree.allocate(id)  # Refreshes through `changed`.
		_canvas.pop(id)
		_light.flash(_canvas.node_global(id), Color(1.0, 0.35, 0.2))
		var c: int = _tree.nodes[id].cluster
		if c >= 0 and (_tree.clusters[c].nodes as Array).all(func(n: int) -> bool: return _tree.allocated.has(n)):
			_canvas.bloom(c)  # The whole cluster: its organ lights up.
			Sfx.play(&"flesh_hit")
		return
	Sfx.play(&"ui_press")
	_canvas.selected = id
	_refresh()


## The slab follows the lamp (and its flicker) and moves slower than the tree;
## the eye glances at the picked node when the pointer is idle.
func _process(_delta: float) -> void:
	if not visible or _tree == null:
		return
	var m := _slab.material as ShaderMaterial
	var into := _slab.get_global_transform().affine_inverse() * _light.get_global_transform()
	if not _light.current.is_empty():
		var l: Vector4 = _light.current[0]
		var at := into * Vector2(l.x, l.y)
		m.set_shader_parameter(&"lamp", Vector3(at.x, at.y, l.z))
		m.set_shader_parameter(&"lamp_energy", l.w)
	var f: Array = _light.flash_state()
	var fp := _slab.get_global_transform().affine_inverse() * Vector2(f[0].x, f[0].y)
	m.set_shader_parameter(&"flash", Vector4(fp.x, fp.y, 0.0, f[0].z))
	m.set_shader_parameter(&"rect_size", _slab.size)
	m.set_shader_parameter(&"offset", _canvas.slab_offset())
	_eye.focus = _canvas.node_global(_canvas.selected)


func _on_changed() -> void:
	_canvas.update_flow()
	_refresh()


func _refresh() -> void:
	var free := player.passive_points_free()
	_points.text = "Points %d / %d" % [free, player.passive_points_total()]
	var node: Dictionary = _tree.nodes[_canvas.selected]
	var taken := _tree.allocated.has(node.id)
	_refund.visible = taken and not node.heart
	_refund.disabled = not _tree.can_refund(node.id)
	if node.heart:
		_node_name.text = "Heart"
		_node_kind.text = "Start"
		_node_text.text = "Where the veins start. Blood runs out along every vein you take."
		_node_hint.text = ""
	else:
		var attribute: PassiveTree.Attribute = node.attribute
		_node_name.text = node.name if node.name != "" else PassiveTree.get_attribute_name(attribute)
		var tint: Color = PassiveTree.get_attribute_color(attribute)
		if node.cluster >= 0:
			tint = _tree.clusters[node.cluster].tint
		_node_name.add_theme_color_override("font_color", tint.lightened(0.35))
		var kind: String = ["Travel", "Notable", "Big node"][node.size]
		if node.kind == "cluster" and node.size == 0:
			kind = _tree.clusters[node.cluster].name + " cluster"
		_node_kind.text = kind + (", taken" if taken else "")
		if node.stat != "" and node.kind != "travel":
			_node_text.text = node.stat + "."
			var unread := StatText.unread(node.stat)
			if not unread.is_empty():
				_node_text.text += "\n(Not active yet: %s.)" % "; ".join(unread)
		else:
			_node_text.text = "+%d %s (%s)." % [node.value, PassiveTree.get_attribute_name(attribute),
					PassiveTree.get_attribute_effect(attribute)]
		if taken:
			_node_hint.text = "" if _tree.can_refund(node.id) else "Other taken nodes hang on this one"
			_node_hint.add_theme_color_override("font_color", DIM)
		elif not _tree.can_allocate(node.id):
			_node_hint.text = "Not reached yet: take a node next to it first"
			_node_hint.add_theme_color_override("font_color", BAD)
		elif free <= 0:
			_node_hint.text = "No points left"
			_node_hint.add_theme_color_override("font_color", BAD)
		else:
			_node_hint.text = "Tap again to take it"
			_node_hint.add_theme_color_override("font_color", GOOD)
	if node.heart:
		_node_name.add_theme_color_override("font_color", BONE)
	_totals.text = "STR %d   DEX %d   INT %d" % [_tree.get_attribute(PassiveTree.Attribute.STRENGTH),
			_tree.get_attribute(PassiveTree.Attribute.DEXTERITY), _tree.get_attribute(PassiveTree.Attribute.INTELLIGENCE)]
	_canvas.queue_redraw()


func _label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label


func _button(text: String, size: int) -> Button:
	var button := Button.new()
	button.text = text
	button.add_theme_font_size_override("font_size", size)
	button.add_theme_font_override("font", UiFonts.header())
	for key in ["font_color", "font_pressed_color", "font_hover_color"]:
		button.add_theme_color_override(key, BONE)
	button.add_theme_color_override("font_disabled_color", DIM)
	button.add_theme_stylebox_override("normal", UiFrames.style(&"button"))
	button.add_theme_stylebox_override("hover", UiFrames.style(&"button_hover"))
	button.add_theme_stylebox_override("pressed", UiFrames.style(&"button_pressed"))
	button.add_theme_stylebox_override("disabled", UiFrames.style(&"button_disabled"))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	return button


## The drawn body: outline, muscle lines and seams, veins with the blood flow,
## nodes and the heart. Pan and zoom live here.
class BodyCanvas:
	extends Control

	const TREE_HEIGHT := 610.0 * PassiveTree.BODY_SCALE  ## Tree units that fit the height at zoom 1 (the whole body).
	const MIN_ZOOM := 0.9
	const MAX_ZOOM := 45.0  ## Jacob: zoom far in so the nodes feel big.
	const START_ZOOM := 2.6  ## The Heart button: centred on the heart, chest and shoulders.
	const HEAD_ZOOM := 8.0  ## On opening: the head fills the frame.
	const HEAD_CENTER := Vector2(0, -237)  ## Body units.
	const SPLAT_TIME := 0.5
	const SINEW := Color(0.62, 0.52, 0.4)  ## Links inside a cluster (not veins).
	const TRAVEL_FILL := Color(0.16, 0.08, 0.07)
	const BONE_RIM := Color(0.75, 0.66, 0.5)
	const UNTAKEN_FILL := Color(0.11, 0.1, 0.095)  ## Cluster nodes not taken: dark grey.
	const UNTAKEN_INK := Color(0.62, 0.58, 0.52, 0.55)
	const UNTAKEN_RIM := Color(0.27, 0.25, 0.23)
	const ZOOM_STEP := 1.15  ## Per mouse wheel notch.
	const DRAG_THRESHOLD := 12.0  ## Pixels before a press counts as a drag, not a tap.
	const NODE_RADIUS := 2.2  ## Tree units...
	const NODE_MIN_PX := 4.5  ## ...but never smaller than this on screen (fingers).
	const TAP_PX := 26.0  ## A tap this close picks a node.
	const NODE_SIZES: Array[float] = [1.0, 1.6, 2.0]  ## Small, notable, major.
	const HEART_SIZE := 0.7  ## Body units per heart unit.
	const BODY_FILL := Color(0.09, 0.07, 0.065)
	const BODY_LINE := Color(0.32, 0.26, 0.22)
	const BODY_DETAIL := Color(0.19, 0.15, 0.13)
	const BODY_SEAM := Color(0.26, 0.21, 0.17)
	const VEIN_TAKEN := Color(0.8, 0.08, 0.06)
	const VEIN_OPEN := Color(0.45, 0.08, 0.07)
	const VEIN_LOCKED := Color(0.3, 0.08, 0.07)
	const VEIN_SURGE := Color(0.72, 0.09, 0.06)  ## A surge of blood passing: deep, not shiny.
	const VEIN_BULGE := Color(0.42, 0.04, 0.03)  ## The vein swelling round a surge.
	const VEIN_WALL := Color(0.07, 0.01, 0.015)  ## The dark wall round every vessel.
	const BEAT_PERIOD := 1.0
	const LUB_TIME := 0.06
	const SURGE_SPEED := 120.0 * PassiveTree.BODY_SCALE
	const SURGE_TAIL := 45.0 * PassiveTree.BODY_SCALE
	const SURGE_EDGE := 14.0 * PassiveTree.BODY_SCALE
	const RIPPLE_LENGTH := 30.0 * PassiveTree.BODY_SCALE
	const RIPPLE_SPEED := 25.0 * PassiveTree.BODY_SCALE
	const SURGE_FADE := 250.0 * PassiveTree.BODY_SCALE

	var view: BodyTreeView
	var tree: PassiveTree
	var selected: int = PassiveTree.HEART
	var _outline: Array[PackedVector2Array] = PassiveTree.get_body_outline()
	var _details: Array[Dictionary] = PassiveTree.get_body_details()
	var _zoom := START_ZOOM
	var _pan := Vector2.ZERO  ## Tree point at the centre.
	var _time := 0.0
	var _pressing := false
	var _dragging := false
	var _press_position := Vector2.ZERO
	var _touches: Dictionary = {}  ## Finger index -> position, for pinching.
	var _pinch_distance := 0.0
	var _flow_distance := {}  ## Taken node id -> distance from the heart along taken veins.
	var _flows: Array[Dictionary] = []  ## Taken veins: {points, distances, width}.
	var _pops: Dictionary = {}  ## Node id -> 0..1, swelling after it's taken.
	var _grid := false  ## Debug `--bodygrid`: draw a body-unit grid.
	var _splats: Array[Dictionary] = []  ## Blood flicked off a node as it's taken: {pos (tree), age, seed}.
	var _blooms: Dictionary = {}  ## Cluster index -> 0..1, the flash when the whole cluster is taken.
	static var _icons: Dictionary = {}  ## Icon name -> Texture2D (game-icons.net, white).
	static var _glow: Texture2D
	var _vessel_cache: Dictionary = {}  ## Link key -> wiggled points (tree units).
	# Drawing is split in layers (Jacob: zooming lagged with ~1,600 nodes). The
	# still layers (body; untaken veins and nodes) are drawn once at a
	# reference zoom and pan and only moved and scaled after that; they redraw
	# when the taken nodes change or a moment after zooming stops. The live
	# layers (cluster art; taken veins, taken, open and big nodes, the heart)
	# redraw every frame, skipping what is off-screen.
	var _ci: CanvasItem  ## The layer being drawn (every draw call goes to it).
	var _back: Layer  ## Still: the body outline and lines.
	var _art: Layer  ## Live: the cluster art.
	var _mid: Layer  ## Still: untaken veins and untaken, closed small nodes.
	var _top: Layer  ## Live: the blood, the live nodes, splats, the selection.
	var _still_dirty := true
	var _ref_zoom := 0.0  ## Zoom, pan and size the still layers were drawn at.
	var _ref_pan := Vector2.ZERO
	var _ref_size := Vector2.ONE
	var _seen_zoom := 0.0
	var _zoom_time := 0.0  ## When the zoom last changed.
	var _live_nodes: Array[int] = []
	var _still_nodes: Array[int] = []

	func _ready() -> void:
		mouse_filter = MOUSE_FILTER_STOP
		_back = _layer(_paint_back)
		_art = _layer(_paint_art)
		_mid = _layer(_paint_mid)
		_top = _layer(_paint_top)
		resized.connect(func() -> void: _still_dirty = true)

	func _layer(paint: Callable) -> Layer:
		var layer := Layer.new()
		layer.paint = paint
		add_child(layer)
		return layer

	## Puts the still layers where the current zoom and pan want them.
	func _place_still() -> void:
		if _ref_zoom <= 0.0 or _ref_size.y <= 0.0:
			return
		var s0 := _ref_size.y / TREE_HEIGHT * _ref_zoom
		var k := _scale() / s0
		var pos := size * 0.5 - _ref_size * 0.5 * k + (_ref_pan - _pan) * _scale()
		for layer in [_back, _mid]:
			layer.position = pos
			layer.scale = Vector2(k, k)

	func center_on_heart() -> void:
		_zoom = START_ZOOM
		_pan = tree.nodes[PassiveTree.HEART].pos
		queue_redraw()

	## The head filling the frame.
	func center_on_head() -> void:
		_zoom = HEAD_ZOOM
		_pan = HEAD_CENTER * PassiveTree.BODY_SCALE
		if OS.is_debug_build():  # Debug: `-- --bodyzoom=20 --bodyat=-7.5,-241` (body units) for close-ups.
			for arg in OS.get_cmdline_user_args():
				if arg.begins_with("--bodyzoom="):
					_zoom = float(arg.trim_prefix("--bodyzoom="))
				if arg.begins_with("--bodyat="):
					var xy := arg.trim_prefix("--bodyat=").split(",")
					_pan = Vector2(float(xy[0]), float(xy[1])) * PassiveTree.BODY_SCALE
				if arg == "--bodygrid":
					_grid = true
		queue_redraw()

	func pop(id: int) -> void:
		_pops[id] = 1.0
		_splats.append({"pos": tree.nodes[id].pos, "age": 0.0, "seed": randi()})

	func bloom(cluster: int) -> void:
		_blooms[cluster] = 1.0

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		_time += delta
		for id in _pops.keys():
			_pops[id] = maxf(0.0, _pops[id] - delta * 4.0)
			if _pops[id] <= 0.0:
				_pops.erase(id)
		for c in _blooms.keys():
			_blooms[c] = maxf(0.0, _blooms[c] - delta * 1.4)
			if _blooms[c] <= 0.0:
				_blooms.erase(c)
		for splat in _splats:
			splat.age += delta
		_splats = _splats.filter(func(s: Dictionary) -> bool: return s.age < SPLAT_TIME)
		if tree == null:
			return
		if _zoom != _seen_zoom:
			_seen_zoom = _zoom
			_zoom_time = _time
		if _zoom != _ref_zoom and _time - _zoom_time > 0.15:
			_still_dirty = true  # Sharp again once zooming stops.
		if _still_dirty:
			_still_dirty = false
			_ref_zoom = _zoom
			_ref_pan = _pan
			_ref_size = size
			_back.queue_redraw()
			_mid.queue_redraw()
		_place_still()
		_art.queue_redraw()  # The heartbeat and the blood.
		_top.queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if tree == null:
			return
		if event is InputEventScreenTouch:
			if event.pressed:
				_touches[event.index] = event.position
			else:
				_touches.erase(event.index)
			if _touches.size() == 2:
				_pinch_distance = _touches.values()[0].distance_to(_touches.values()[1])
				_dragging = true  # No tap after a pinch.
		elif event is InputEventScreenDrag:
			_touches[event.index] = event.position
			if _touches.size() == 2:
				var a: Vector2 = _touches.values()[0]
				var b: Vector2 = _touches.values()[1]
				var distance := a.distance_to(b)
				if _pinch_distance > 1.0:
					_zoom_at((a + b) * 0.5, distance / _pinch_distance)
				_pinch_distance = distance
		elif event is InputEventMagnifyGesture:
			_zoom_at(event.position, event.factor)
		elif event is InputEventMouseButton:
			match event.button_index:
				MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
					if event.pressed:
						_zoom_at(event.position, ZOOM_STEP if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / ZOOM_STEP)
				MOUSE_BUTTON_LEFT:
					if event.pressed:
						_pressing = true
						_dragging = false
						_press_position = event.position
					elif _pressing:
						_pressing = false
						if not _dragging:
							var id := _node_at(event.position)
							if id >= 0:
								view.tapped(id)
			accept_event()
		elif event is InputEventMouseMotion and _pressing and _touches.size() < 2:
			if not _dragging and event.position.distance_to(_press_position) > DRAG_THRESHOLD:
				_dragging = true
			if _dragging:
				_pan -= event.relative / _scale()
				_clamp_pan()

	## Zooms by `factor`, keeping the tree point under `at` (screen) still.
	func _zoom_at(at: Vector2, factor: float) -> void:
		var before := _to_tree(at)
		_zoom = clampf(_zoom * factor, MIN_ZOOM, MAX_ZOOM)
		_pan += before - _to_tree(at)
		_clamp_pan()

	## Pixels per tree unit.
	func _scale() -> float:
		return size.y / TREE_HEIGHT * _zoom

	## The slab under the tree moves at half the pan (px), whatever the zoom.
	func slab_offset() -> Vector2:
		return _pan * size.y / TREE_HEIGHT * 0.5

	## Where node `id` is on the screen (global px).
	func node_global(id: int) -> Vector2:
		return get_global_transform() * _to_screen(tree.nodes[id].pos)

	func _to_screen(point: Vector2) -> Vector2:
		return size * 0.5 + (point - _pan) * _scale()

	func _to_tree(screen_point: Vector2) -> Vector2:
		return _pan + (screen_point - size * 0.5) / _scale()

	func _clamp_pan() -> void:
		_pan = _pan.clamp(Vector2(-160, -280) * PassiveTree.BODY_SCALE, Vector2(160, 280) * PassiveTree.BODY_SCALE)

	func _radius(node: Dictionary) -> float:
		return maxf(NODE_RADIUS * _scale(), NODE_MIN_PX) * NODE_SIZES[node.size]

	func _node_at(screen_point: Vector2) -> int:
		var best := -1
		var best_distance := INF
		for node in tree.nodes:
			var distance := screen_point.distance_to(_to_screen(node.pos))
			if distance <= maxf(TAP_PX, _radius(node) * 1.3) and distance < best_distance:
				best = node.id
				best_distance = distance
		return best

	## Line width: `units` tree units, kept between `low` and `high` pixels.
	func _width(units: float, low: float, high: float) -> float:
		return clampf(units * _scale(), low, high)

	## Still: the body, its muscle lines and seams.
	func _paint_back(ci: CanvasItem) -> void:
		_ci = ci
		if tree == null:
			return
		for part in _outline:
			var shape := PackedVector2Array()
			for point in part:
				shape.append(_to_screen(point))
			_ci.draw_colored_polygon(shape, BODY_FILL)
			shape.append(shape[0])
			_ci.draw_polyline(shape, BODY_LINE, 2.0, true)
		_draw_details()

	## Live: the cluster art (it brightens and beats with what is taken).
	func _paint_art(ci: CanvasItem) -> void:
		_ci = ci
		if tree != null:
			_draw_cluster_art()

	## Still: untaken veins and the nodes that don't move (untaken, not open, small).
	func _paint_mid(ci: CanvasItem) -> void:
		_ci = ci
		if tree == null:
			return
		_draw_still_veins()
		for id in _still_nodes:
			_draw_node(tree.nodes[id])

	## Live: the blood in the taken veins, the live nodes, splats, the selection.
	func _paint_top(ci: CanvasItem) -> void:
		_ci = ci
		if tree == null:
			return
		var view := Rect2(_to_tree(Vector2.ZERO), size / _scale()).grow(60.0 / _scale())
		_draw_flows(view)
		var screen := Rect2(Vector2.ZERO, size).grow(60.0)
		for id in _live_nodes:
			var node: Dictionary = tree.nodes[id]
			if not screen.has_point(_to_screen(node.pos)):
				continue
			if node.heart:
				_draw_heart(_to_screen(node.pos))
			else:
				_draw_node(node)
		_draw_splats()
		if _grid:
			_draw_grid()
		if selected >= 0 and selected < tree.nodes.size():
			var node: Dictionary = tree.nodes[selected]
			var r := 26.0 if node.heart else _radius(node) + 6.0
			_ci.draw_arc(_to_screen(node.pos), r, 0.0, TAU, 32, BONE, 2.0, true)

	## Debug (`--bodygrid`): a line every 5 body units, labelled every 10, for laying out clusters.
	func _draw_grid() -> void:
		var font := ThemeDB.fallback_font
		for k in range(-60, 61):
			var v := k * 5.0
			var color := Color(0.3, 0.9, 1.0, 0.35 if k % 2 == 0 else 0.15)
			var x := _to_screen(Vector2(v, 0) * PassiveTree.BODY_SCALE).x
			_ci.draw_line(Vector2(x, 0), Vector2(x, size.y), color, 1.0)
			var y := _to_screen(Vector2(0, -150.0 + v) * PassiveTree.BODY_SCALE).y
			_ci.draw_line(Vector2(0, y), Vector2(size.x, y), color, 1.0)
			if k % 2 == 0:
				_ci.draw_string(font, Vector2(x + 2, 14), str(int(v)), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, color * 2.0)
				_ci.draw_string(font, Vector2(2, y - 2), str(int(-150.0 + v)), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, color * 2.0)

	func _draw_details() -> void:
		var width := _width(0.8, 1.0, 8.0)
		for detail in _details:
			var points := PackedVector2Array()
			for point in detail.points:
				points.append(_to_screen(point))
			if detail.get("closed", false):
				points.append(points[0])
			if detail.get("seam", false):
				for i in range(1, points.size()):
					_ci.draw_dashed_line(points[i - 1], points[i], BODY_SEAM, width, _width(4.0, 4.0, 24.0), true, true)
			else:
				_ci.draw_polyline(points, BODY_DETAIL, width, true)

	## Every link is a blood vessel: one line, a dark wall round a body, wiggling
	## a little (not ruler-straight). Untaken ones are thin and slack (dark, or
	## tinted by their cluster); taken ones swell with blood that surges out
	## from the heart on every beat. (No highlight line or capillaries: Jacob
	## found the extra lines made links look doubled.)
	func _draw_still_veins() -> void:
		var open_width := _width(0.7, 2.0, 30.0)
		var locked_width := _width(0.5, 1.4, 22.0)
		var to_screen := Transform2D(0.0, Vector2.ONE * _scale(), 0.0, size * 0.5 - _pan * _scale())
		var batches := {}  ## Width -> [segments, one colour per segment]: a few big draws, not one per link.
		for a in tree.links:
			for b in tree.links[a]:
				var taken := int(tree.allocated.has(a)) + int(tree.allocated.has(b))
				if b < a or taken == 2:
					continue  # Each link once; taken ones are live (_draw_flows).
				var points: PackedVector2Array = to_screen * _link_points(a, b)
				var curve: Dictionary = tree.link_curves.get(Vector2i(a, b), {})
				var color := VEIN_OPEN if taken == 1 else VEIN_LOCKED
				var c: int = tree.nodes[a].cluster if tree.nodes[a].cluster >= 0 else tree.nodes[b].cluster
				if curve.get("sinew", false) and c >= 0:
					color = color.lerp(tree.clusters[c].tint.darkened(0.3), 0.35)
				var w: float = snappedf((open_width if taken == 1 else locked_width) * float(curve.get("width", 1.0)), 0.05)
				if not batches.has(w):
					batches[w] = [PackedVector2Array(), PackedColorArray()]
				var batch: Array = batches[w]
				for i in range(1, points.size()):
					batch[0].append(points[i - 1])
					batch[0].append(points[i])
					batch[1].append(color)
		for w in batches:
			_ci.draw_multiline(batches[w][0], VEIN_WALL, w * 1.6, true)
		for w in batches:
			_ci.draw_multiline_colors(batches[w][0], batches[w][1], w, true)

	## Taken vessels: dark blood with each heartbeat's surge running out through
	## them. Only those inside `view` (tree units).
	func _draw_flows(view: Rect2) -> void:
		var taken_width := _width(1.1, 3.0, 40.0)
		var to_screen := Transform2D(0.0, Vector2.ONE * _scale(), 0.0, size * 0.5 - _pan * _scale())
		for flow in _flows:
			if not view.intersects(flow.rect):
				continue
			var points: PackedVector2Array = to_screen * (flow.points as PackedVector2Array)
			var colors := PackedColorArray()
			var bulge := PackedColorArray()
			for i in flow.points.size():
				var distance: float = flow.distances[i]
				var surge := _surge(distance)
				var ripple := 0.08 * sin((distance - _time * RIPPLE_SPEED) * TAU / RIPPLE_LENGTH)
				var color := VEIN_TAKEN.darkened(0.5 - ripple).lerp(VEIN_SURGE, surge)
				colors.append(color)
				bulge.append(Color(VEIN_BULGE, surge))
			var w: float = taken_width * flow.width
			_ci.draw_polyline_colors(points, bulge, w * 2.0, true)
			_ci.draw_polyline(points, VEIN_WALL, w * 1.45, true)
			_ci.draw_polyline_colors(points, colors, w, true)

	## A link's vessel (tree units), from node `a` to node `b`: its curve,
	## resampled and given a slight organic wiggle (fixed per link).
	func _link_points(a: int, b: int) -> PackedVector2Array:
		var key := Vector2i(mini(a, b), maxi(a, b))
		if not _vessel_cache.has(key):
			var curve: Dictionary = tree.link_curves.get(key, {})
			var raw: PackedVector2Array = curve.get("points", PackedVector2Array([tree.nodes[key.x].pos, tree.nodes[key.y].pos]))
			if raw[0].distance_to(tree.nodes[key.x].pos) > raw[0].distance_to(tree.nodes[key.y].pos):
				raw = raw.duplicate()
				raw.reverse()
			var length := _length(raw)
			var count := clampi(roundi(length / (0.5 * PassiveTree.BODY_SCALE)), 4, 40)
			var rng := RandomNumberGenerator.new()
			rng.seed = key.x * 92821 + key.y
			var phase := rng.randf() * TAU
			var waves := rng.randf_range(1.0, 2.0)
			var amplitude := minf(length * 0.035, 0.35 * PassiveTree.BODY_SCALE)
			var out := PackedVector2Array()
			for i in count + 1:
				var t := float(i) / count
				var p := _along(raw, length * t)
				var dir := (_along(raw, minf(length * t + 1.0, length)) - _along(raw, maxf(length * t - 1.0, 0.0))).normalized()
				out.append(p + dir.orthogonal() * sin(t * PI) * sin(phase + t * waves * TAU) * amplitude)
			_vessel_cache[key] = out
		var points: PackedVector2Array = _vessel_cache[key]
		if a > b:
			points = points.duplicate()
			points.reverse()
		return points

	## The point `distance` along `points`.
	static func _along(points: PackedVector2Array, distance: float) -> Vector2:
		for i in range(1, points.size()):
			var span := points[i - 1].distance_to(points[i])
			if distance <= span:
				return points[i - 1].lerp(points[i], distance / maxf(span, 0.0001))
			distance -= span
		return points[-1]

	## Each taken node's distance from the heart along the taken veins, and the
	## taken veins with that distance along them (for the surges).
	func update_flow() -> void:
		_live_nodes.clear()
		_still_nodes.clear()
		for node in tree.nodes:
			if node.heart or node.size > 0 or tree.allocated.has(node.id) or tree.can_allocate(node.id):
				_live_nodes.append(node.id)  # They pulse, breathe or turn.
			else:
				_still_nodes.append(node.id)
		_still_dirty = true
		_flow_distance = {PassiveTree.HEART: 0.0}
		var open: Array[int] = [PassiveTree.HEART]
		while not open.is_empty():  # Dijkstra over the taken veins.
			var nearest := 0
			for i in open.size():
				if _flow_distance[open[i]] < _flow_distance[open[nearest]]:
					nearest = i
			var id: int = open.pop_at(nearest)
			for other in tree.links[id]:
				if not tree.allocated.has(other):
					continue
				var distance: float = _flow_distance[id] + _length(_link_points(id, other))
				if distance < _flow_distance.get(other, INF):
					_flow_distance[other] = distance
					if not other in open:
						open.append(other)
		_flows.clear()
		for a in tree.links:
			for b in tree.links[a]:
				if b < a or not (_flow_distance.has(a) and _flow_distance.has(b)):
					continue
				var start: int = a if _flow_distance[a] <= _flow_distance[b] else b
				var points := _link_points(start, b if start == a else a)
				var distances := PackedFloat32Array([_flow_distance[start]])
				for i in range(1, points.size()):
					distances.append(distances[-1] + points[i - 1].distance_to(points[i]))
				var rect := Rect2(points[0], Vector2.ZERO)
				for p in points:
					rect = rect.expand(p)
				_flows.append({"points": points, "distances": distances, "rect": rect.grow(2.0 * PassiveTree.BODY_SCALE),
						"width": tree.link_curves.get(Vector2i(a, b), {}).get("width", 1.0)})

	static func _length(points: PackedVector2Array) -> float:
		var length := 0.0
		for i in range(1, points.size()):
			length += points[i - 1].distance_to(points[i])
		return length

	## Heartbeat strength now, 0..1: a strong "lub", then a softer "dub".
	func _beat() -> float:
		var phase := fmod(_time, BEAT_PERIOD)
		return exp(-pow((phase - LUB_TIME) / 0.05, 2.0)) + 0.6 * exp(-pow((phase - 0.27) / 0.05, 2.0))

	## Brightness 0..1 of the blood surges at `distance` from the heart.
	func _surge(distance: float) -> float:
		var total := 0.0
		var age := fmod(_time, BEAT_PERIOD) - LUB_TIME
		while true:
			var behind := age * SURGE_SPEED - distance
			if behind > SURGE_TAIL * 5.0:
				break
			if behind >= 0.0:
				total += exp(-behind / SURGE_TAIL)
			else:
				total += exp(-pow(behind / SURGE_EDGE, 2.0))
			age += BEAT_PERIOD
		return minf(total / (1.0 + distance / SURGE_FADE), 1.0)

	func _draw_node(node: Dictionary) -> void:
		var center := _to_screen(node.pos)
		var taken: bool = tree.allocated.has(node.id)
		var open := not taken and tree.can_allocate(node.id)
		var radius := _radius(node) * (1.0 + 0.3 * float(_pops.get(node.id, 0.0)))
		var surge := _surge(_flow_distance.get(node.id, 0.0)) if taken else 0.0
		radius *= 1.0 + 0.15 * surge
		var pulse := 0.6 + 0.4 * sin(_time * 5.0)
		if node.kind == "travel":  # PoE's travel nodes: small, plain, easy to tell apart.
			radius *= 0.8
			if taken:
				_ci.draw_circle(center, radius, VEIN_TAKEN.darkened(0.3).lerp(VEIN_SURGE, surge))
				_ci.draw_arc(center, radius, 0.0, TAU, 20, BONE_RIM.lerp(VEIN_SURGE, 0.5 * surge), 1.5, true)
			else:
				_ci.draw_circle(center, radius, TRAVEL_FILL)
				_ci.draw_arc(center, radius, 0.0, TAU, 20, Color(VEIN_OPEN.lightened(0.3), pulse) if open else VEIN_LOCKED, 2.0 if open else 1.2, true)
			return
		var tint := PassiveTree.get_attribute_color(node.attribute)
		if node.cluster >= 0:
			tint = tree.clusters[node.cluster].tint
		if taken:  # A halo in the cluster's colour, breathing with the heart.
			_ci.draw_circle(center, radius * (1.9 + 0.3 * _beat()), Color(tint, 0.2 + 0.12 * surge))
		elif open:
			_ci.draw_circle(center, radius * 1.6, Color(tint, 0.06 * pulse))
		if node.size > 0:  # Big nodes: a ring of bone teeth round an iron rim.
			var teeth := 10 if node.size == 2 else 7
			for i in teeth:
				var a := TAU * i / teeth + _time * 0.15 * (1.0 if node.size == 2 else -1.0)
				var dir := Vector2.from_angle(a)
				var side := dir.orthogonal() * radius * 0.16
				var base := center + dir * radius * 1.08
				_ci.draw_colored_polygon(PackedVector2Array([base + side, center + dir * radius * 1.38, base - side]),
						BONE_RIM if taken else BONE_RIM.darkened(0.55))
			_ci.draw_circle(center, radius * 1.1, SkillTreeView.IRON_DARK)
		# Untaken: dark grey with a dim icon (Jacob: it must be clear what is picked);
		# open ones only get a lit rim; taken ones their colour, a bright icon, a halo.
		var fill := tint.darkened(0.15).lerp(VEIN_SURGE, 0.3 * surge) if taken else UNTAKEN_FILL
		_ci.draw_circle(center, radius, fill)
		var icon := _icon(node.icon)
		if icon != null and radius >= 6.5:
			var s := radius * (1.25 if node.size > 0 else 1.15)
			var ink := Color(1, 0.97, 0.9, 0.95) if taken else (UNTAKEN_INK if open else Color(UNTAKEN_INK, 0.3))
			_ci.draw_texture_rect(icon, Rect2(center - Vector2(s, s) * 0.5, Vector2(s, s)), false, ink)
		var rim := BONE_RIM.lerp(VEIN_SURGE, 0.5 * surge) if taken else (Color(tint.lightened(0.2), pulse) if open else UNTAKEN_RIM)
		_ci.draw_arc(center, radius, 0.0, TAU, 28, rim, 2.2 if taken or open else 1.3, true)

	## Behind each cluster: a soft glow and its organ (game-icons.net art) in the
	## cluster's colour, nearly dark until you take nodes there (Jacob: it must
	## be clear what is picked), brighter the more of it is taken; a whole
	## cluster beats with the heart and flashes when completed. Backdrops (the
	## brain behind its lobes) light up the same way over all their clusters.
	func _draw_cluster_art() -> void:
		var glow := _glow_texture()
		for backdrop in tree.backdrops:
			var center := _to_screen(backdrop.center)
			var r: float = backdrop.radius * _scale()
			if not Rect2(Vector2.ZERO, size).grow(r).has_point(center):
				continue
			var have := 0
			var total := 0
			var flash := 0.0
			for c in backdrop.clusters:
				flash = maxf(flash, _blooms.get(c, 0.0))
				for id in tree.clusters[c].nodes:
					total += 1
					if tree.allocated.has(id):
						have += 1
			var share: float = float(have) / maxi(total, 1)
			var beat := _beat() if have == total else 0.0
			var tint: Color = backdrop.tint
			var g := r * 2.4
			_ci.draw_texture_rect(glow, Rect2(center - Vector2(g, g) * 0.5, Vector2(g, g)), false,
					Color(tint, 0.02 + 0.2 * share + 0.08 * beat + 0.2 * flash))
			var art := _icon(backdrop.art)
			if art != null:
				var s := r * 2.1 * (1.0 + 0.02 * beat)
				_ci.draw_texture_rect(art, Rect2(center - Vector2(s, s) * 0.5, Vector2(s, s)), false,
						Color(tint.lerp(Color.WHITE, 0.1), 0.04 + 0.2 * share + 0.06 * beat + 0.15 * flash))
		for c in tree.clusters.size():
			var cluster: Dictionary = tree.clusters[c]
			var center := _to_screen(cluster.center)
			var r: float = cluster.radius * _scale()
			if not Rect2(Vector2.ZERO, size).grow(r).has_point(center):
				continue
			var have := 0
			for id in cluster.nodes:
				if tree.allocated.has(id):
					have += 1
			var share: float = float(have) / cluster.nodes.size()
			var full: bool = have == cluster.nodes.size()
			var flash: float = _blooms.get(c, 0.0)
			var tint: Color = cluster.tint
			var beat := _beat() if full else 0.0
			var g := r * (2.6 + 0.25 * beat + 0.8 * flash)
			_ci.draw_texture_rect(glow, Rect2(center - Vector2(g, g) * 0.5, Vector2(g, g)), false,
					Color(tint, 0.03 + 0.32 * share + 0.15 * beat + 0.5 * flash))
			var art := _icon(cluster.art)
			if art != null:
				var s := r * 2.1 * (1.0 + 0.04 * beat)
				if cluster.flip:
					_ci.draw_set_transform(center, 0.0, Vector2(-1, 1))
				else:
					_ci.draw_set_transform(center, 0.0, Vector2.ONE)
				_ci.draw_texture_rect(art, Rect2(-Vector2(s, s) * 0.5, Vector2(s, s)), false,
						Color(tint.lerp(Color.WHITE, 0.15), 0.05 + 0.3 * share + 0.12 * beat + 0.4 * flash))
				_ci.draw_set_transform(Vector2.ZERO)
			if flash > 0.0:  # A ring rushing out as the cluster completes.
				_ci.draw_arc(center, r * (1.0 + 1.2 * (1.0 - flash)), 0.0, TAU, 48, Color(tint.lightened(0.4), flash), 3.0 * flash + 1.0, true)

	## Blood flicked off a node as it's taken: drops flying out and a soft ring.
	func _draw_splats() -> void:
		for splat in _splats:
			var t: float = splat.age / SPLAT_TIME
			var center := _to_screen(splat.pos)
			var rng := RandomNumberGenerator.new()
			rng.seed = splat.seed
			_ci.draw_arc(center, 8.0 + 40.0 * t, 0.0, TAU, 32, Color(VEIN_SURGE, 0.6 * (1.0 - t)), 3.0 * (1.0 - t) + 0.5, true)
			for i in 9:
				var dir := Vector2.from_angle(rng.randf() * TAU)
				var reach := rng.randf_range(18.0, 46.0)
				var drop := center + dir * reach * (1.0 - pow(1.0 - t, 2.0)) + Vector2(0, 18.0 * t * t)
				_ci.draw_circle(drop, rng.randf_range(2.0, 4.5) * (1.0 - t * 0.7), Color(VEIN_TAKEN.darkened(0.2), 1.0 - t))

	static func _icon(name: StringName) -> Texture2D:
		if name == &"":
			return null
		if not _icons.has(name):
			_icons[name] = load("res://assets/icons/game_icons/%s.svg" % name)
		return _icons[name]

	static func _glow_texture() -> Texture2D:
		if _glow == null:
			var gradient := Gradient.new()
			gradient.set_color(0, Color(1, 1, 1, 1))
			gradient.set_color(1, Color(1, 1, 1, 0))
			gradient.add_point(0.45, Color(1, 1, 1, 0.35))
			var texture := GradientTexture2D.new()
			texture.gradient = gradient
			texture.fill = GradientTexture2D.FILL_RADIAL
			texture.fill_from = Vector2(0.5, 0.5)
			texture.fill_to = Vector2(1.0, 0.5)
			texture.width = 128
			texture.height = 128
			_glow = texture
		return _glow

	## An anatomical heart in dried-blood colours, squeezing on a heavy beat.
	func _draw_heart(center: Vector2) -> void:
		var beat := _beat()
		var squeeze := Vector2(1.0 - 0.06 * beat, 1.0 + 0.03 * beat)
		var unit := maxf(_scale() * PassiveTree.BODY_SCALE * HEART_SIZE, 0.6)  # Pixels per heart unit.
		var to_screen := func(p: Vector2) -> Vector2: return center + p * squeeze * unit
		var blob := func(points: Array) -> PackedVector2Array:
			var result := PackedVector2Array()
			for p in points:
				result.append(to_screen.call(p))
			return PassiveTree._chaikin(result, 2)
		var line := func(points: Array) -> PackedVector2Array:
			var result: Array[Vector2] = []
			for p in points:
				result.append(to_screen.call(p))
			return PackedVector2Array(PassiveTree._catmull_rom(result, 4))
		var line_width := func(units: float) -> float: return maxf(units * unit, 1.0)
		# Great vessels behind it: vena cava, pulmonary trunk, aorta and branches.
		_ci.draw_polyline(line.call([Vector2(-10, -9), Vector2(-11, -18), Vector2(-11, -27)]), Color(0.22, 0.05, 0.07), line_width.call(5.0), true)
		_ci.draw_polyline(line.call([Vector2(5, -9), Vector2(8, -16), Vector2(12, -20)]), Color(0.3, 0.05, 0.06), line_width.call(5.0), true)
		for branch in [[Vector2(1, -28), Vector2(-1, -35)], [Vector2(5, -30), Vector2(5, -37)], [Vector2(9, -30), Vector2(11, -36)]]:
			_ci.draw_polyline(line.call(branch), Color(0.38, 0.06, 0.05), line_width.call(2.5), true)
		_ci.draw_polyline(line.call([Vector2(-1, -10), Vector2(-2, -20), Vector2(1, -28), Vector2(8, -30), Vector2(13, -26), Vector2(15, -18)]),
				Color(0.45, 0.07, 0.06), line_width.call(5.5), true)
		var body: PackedVector2Array = blob.call([Vector2(-13, -9), Vector2(-17, -2), Vector2(-17, 7), Vector2(-13, 15), Vector2(-6, 21),
				Vector2(3, 26), Vector2(11, 29), Vector2(15, 27), Vector2(17, 20), Vector2(18, 10), Vector2(16, 0), Vector2(12, -7),
				Vector2(6, -11), Vector2(-2, -12), Vector2(-8, -12)])
		_ci.draw_colored_polygon(body, Color(0.4, 0.06, 0.05))
		_ci.draw_colored_polygon(blob.call([Vector2(-17, 7), Vector2(-13, 15), Vector2(-6, 21), Vector2(3, 26), Vector2(11, 29),
				Vector2(6, 20), Vector2(-1, 10), Vector2(-9, 4), Vector2(-16, 2)]), Color(0.27, 0.03, 0.03))  # Shadowed side.
		_ci.draw_colored_polygon(blob.call([Vector2(-17, -4), Vector2(-19, 2), Vector2(-18, 9), Vector2(-14, 13), Vector2(-11, 8),
				Vector2(-11, -2), Vector2(-14, -6)]), Color(0.3, 0.05, 0.06))  # Right atrium.
		_ci.draw_colored_polygon(blob.call(Array(PassiveTree._ellipse(Vector2(6, -2), Vector2(6, 4), 12))), Color(0.62, 0.22, 0.17, 0.28))  # Dull sheen.
		for vessel in [[Vector2(-6, -8), Vector2(-3, 0), Vector2(2, 10), Vector2(7, 20), Vector2(12, 26)],
				[Vector2(-15, 1), Vector2(-6, -2), Vector2(4, -5), Vector2(14, -1)],
				[Vector2(2, 10), Vector2(9, 12)], [Vector2(-3, 0), Vector2(-10, 8)]]:
			_ci.draw_polyline(line.call(vessel), Color(0.16, 0.02, 0.02), line_width.call(0.9), true)
		body.append(body[0])
		_ci.draw_polyline(body, Color(0.12, 0.02, 0.02), line_width.call(0.8), true)


## One drawing layer of the body canvas: draws whatever its `paint` draws. A
## Node2D, not a Control: Godot hides a Control once its own (empty) rect is
## off-screen, which made the moved still layers vanish while panning.
class Layer:
	extends Node2D

	var paint: Callable

	func _draw() -> void:
		paint.call(self)
