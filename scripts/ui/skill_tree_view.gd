class_name SkillTreeView
extends Control
## A skill's own tree, full screen over the skill picker (opened by its "Skill
## tree" button). The tree is drawn in the skill's shape (Jacob: Fireball's is
## the fireball: start at the tail's tip, strands into the ball, spikes round
## it): a dark iron silhouette, links as grooves that glow orange once both ends
## are taken, nodes as iron studs (big ones larger) that light up hot with a
## cyan glass edge when taken. Tap a node to read it; tap it again to spend a
## point. Top: the name, points left, Reset, close. Bottom: the tapped node.

signal closed

const BONE := Color(0.88, 0.8, 0.68)
const DIM := Color(0.5, 0.4, 0.38)
const GOOD := Color(0.6, 0.85, 0.5)
const BAD := Color(0.95, 0.45, 0.4)
const IRON_DARK := Color(0.09, 0.07, 0.07)
const IRON := Color(0.3, 0.27, 0.26)
const IRON_EDGE := Color(0.55, 0.48, 0.4)
const HEAT := Color(1.0, 0.55, 0.15)
const HOT := Color(1.0, 0.88, 0.6)

var player: Player

var _tree: SkillTree
var _skill: SkillData
var _canvas: TreeCanvas
var _title: Label
var _points: Label
var _node_name: Label
var _node_kind: Label
var _node_text: Label
var _node_hint: Label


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
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 12)
	add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	margin.add_child(column)

	# Top: name, points left, Reset, close.
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	column.add_child(top)
	_title = _label("", 30, BONE)
	_title.add_theme_font_override("font", UiFonts.header())
	_title.size_flags_horizontal = SIZE_EXPAND_FILL
	_title.size_flags_vertical = SIZE_SHRINK_CENTER
	top.add_child(_title)
	_points = _label("", 24, HOT)
	_points.add_theme_font_override("font", UiFonts.header())
	_points.size_flags_vertical = SIZE_SHRINK_CENTER
	top.add_child(_points)
	var reset := _button("Reset", 22)
	reset.custom_minimum_size = Vector2(120, 56)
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

	# The tree, in an iron frame.
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UiFrames.style(&"panel"))
	frame.size_flags_vertical = SIZE_EXPAND_FILL
	column.add_child(frame)
	_canvas = TreeCanvas.new()
	_canvas.view = self
	frame.add_child(_canvas)

	# The tapped node.
	var info := PanelContainer.new()
	info.add_theme_stylebox_override("panel", UiFrames.style(&"panel"))
	info.custom_minimum_size = Vector2(0, 210)
	column.add_child(info)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	info.add_child(box)
	var line := HBoxContainer.new()
	box.add_child(line)
	_node_name = _label("", 28, BONE)
	_node_name.add_theme_font_override("font", UiFonts.header())
	_node_name.size_flags_horizontal = SIZE_EXPAND_FILL
	line.add_child(_node_name)
	_node_kind = _label("", 22, DIM)
	_node_kind.size_flags_vertical = SIZE_SHRINK_CENTER
	line.add_child(_node_kind)
	_node_text = _label("", 24, BONE)
	_node_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_node_text.size_flags_vertical = SIZE_EXPAND_FILL
	box.add_child(_node_text)
	_node_hint = _label("", 22, GOOD)
	box.add_child(_node_hint)


## Shows `skill`'s tree.
func open(skill: SkillData) -> void:
	if _tree != null and _tree.changed.is_connected(_refresh):
		_tree.changed.disconnect(_refresh)
	_skill = skill
	_tree = player.skill_tree(skill.id)
	_tree.changed.connect(_refresh)
	_canvas.tree = _tree
	_canvas.selected = _tree.start
	_title.text = skill.name
	visible = true
	_refresh()


## Called by the canvas when a node is tapped.
func tapped(id: StringName) -> void:
	if id == _canvas.selected and _tree.can_add(id, player.points_free_for(_tree.skill)):
		Sfx.play(&"ui_confirm")
		_tree.add_point(id)  # Refreshes through `changed`.
		_canvas.pop(id)
		return
	Sfx.play(&"ui_press")
	_canvas.selected = id
	_refresh()


func _refresh() -> void:
	# Free / total, the skill's own level points included (shown as "Lv N").
	var lv := player.skill_level(_tree.skill)
	_points.text = "%s%s %d / %d" % ["Lv %d · " % lv if lv > 0 else "", "Support" if _skill.support else "Points",
			player.points_free_for(_tree.skill), player.points_total_for(_tree.skill)]
	var node := _tree.node(_canvas.selected)
	_node_name.text = node.name
	var have := _tree.points_in(node.id)
	match node.kind:
		SkillTree.Kind.START:
			_node_kind.text = "Start"
			_node_text.text = node.text
		SkillTree.Kind.BIG:
			_node_kind.text = "Big node" + (", taken" if have > 0 else "")
			_node_text.text = node.text
		_:
			_node_kind.text = "%d / %d" % [have, node.max_points]
			var per := _tree.stat_line(node)
			_node_text.text = "Each point: %s." % per if node.max_points > 1 else per[0].to_upper() + per.substr(1) + "."
	if node.kind == SkillTree.Kind.START:
		_node_hint.text = ""
	elif have >= node.max_points:
		_node_hint.text = "Full"
		_node_hint.add_theme_color_override("font_color", DIM)
	elif _tree.can_add(node.id, player.points_free_for(_tree.skill)):
		_node_hint.text = "Tap again to spend a point"
		_node_hint.add_theme_color_override("font_color", GOOD)
	elif _tree.blocked(node.id):
		_node_hint.text = "Only one choice on this side"
		_node_hint.add_theme_color_override("font_color", BAD)
	elif player.points_free_for(_tree.skill) <= 0:
		_node_hint.text = "No points left"
		_node_hint.add_theme_color_override("font_color", BAD)
	else:
		_node_hint.text = "Not reached yet: take a node next to it first"
		_node_hint.add_theme_color_override("font_color", BAD)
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
	button.add_theme_stylebox_override("normal", UiFrames.style(&"button"))
	button.add_theme_stylebox_override("hover", UiFrames.style(&"button_hover"))
	button.add_theme_stylebox_override("pressed", UiFrames.style(&"button_pressed"))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	return button


## The drawn tree: silhouette, links and nodes, fitted to its rect.
class TreeCanvas:
	extends Control

	var view: SkillTreeView
	var tree: SkillTree
	var selected: StringName
	var _scale := 100.0
	var _offset := Vector2.ZERO
	var _pops: Dictionary = {}  # id -> 0..1, a node swelling after a point
	var _time := 0.0

	func _ready() -> void:
		mouse_filter = MOUSE_FILTER_STOP
		resized.connect(queue_redraw)

	func pop(id: StringName) -> void:
		_pops[id] = 1.0

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		_time += delta
		for id in _pops.keys():
			_pops[id] = maxf(0.0, _pops[id] - delta * 4.0)
			if _pops[id] <= 0.0:
				_pops.erase(id)
		queue_redraw()  # Taken nodes flicker like fire.

	func _gui_input(event: InputEvent) -> void:
		if tree == null or not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
			return
		var best: StringName = &""
		var best_d := 1e9
		for id in tree.nodes:
			var d := _to_screen((tree.nodes[id] as SkillTree.TreeNode).pos).distance_to(event.position)
			if d < best_d:
				best_d = d
				best = id
		if best != &"" and best_d < _radius(tree.node(best)) + 14.0:
			view.tapped(best)
			accept_event()

	func _fit() -> void:
		var lo := Vector2(1e9, 1e9)
		var hi := -lo
		for id in tree.nodes:
			var p: Vector2 = (tree.nodes[id] as SkillTree.TreeNode).pos
			lo = lo.min(p)
			hi = hi.max(p)
		lo -= Vector2(0.45, 0.45)
		hi += Vector2(0.45, 0.45)
		_scale = minf(size.x / (hi.x - lo.x), size.y / (hi.y - lo.y))
		_offset = size * 0.5 - (lo + hi) * 0.5 * _scale

	func _to_screen(p: Vector2) -> Vector2:
		return _offset + p * _scale

	func _radius(node: SkillTree.TreeNode) -> float:
		match node.kind:
			SkillTree.Kind.BIG:
				return 25.0
			SkillTree.Kind.START:
				return 23.0
		return 15.0

	func _draw() -> void:
		if tree == null:
			return
		_fit()
		_draw_silhouette()
		var free := view.player.points_free_for(tree.skill)
		# Links: grooves, glowing once both ends are taken.
		for id in tree.nodes:
			var a := tree.node(id)
			for other in a.links:
				if String(other) < String(id):
					continue
				var lit := tree.taken(id) and tree.taken(other)
				var p := _to_screen(a.pos)
				var q := _to_screen(tree.node(other).pos)
				draw_line(p, q, IRON_DARK, 9.0, true)
				draw_line(p, q, Color(HEAT, 0.9) if lit else IRON, 4.0 if lit else 3.0, true)
		# Nodes.
		for id in tree.nodes:
			var node := tree.node(id)
			var at := _to_screen(node.pos)
			var r: float = _radius(node) * (1.0 + 0.25 * float(_pops.get(id, 0.0)))
			var taken := tree.taken(id)
			var open := tree.can_add(id, free)
			if taken:  # A fiery glow under it, flickering.
				var flick := 0.8 + 0.2 * sin(_time * 9.0 + node.pos.x * 7.0)
				draw_circle(at, r * 2.0, Color(HEAT, 0.12 * flick))
				draw_circle(at, r * 1.45, Color(HEAT, 0.25 * flick))
			draw_circle(at, r + 3.0, IRON_DARK)
			draw_circle(at, r, (HEAT.lerp(HOT, 0.35) if taken else IRON))
			if taken:
				draw_circle(at, r * 0.5, HOT)
			var rim := TechFX.CYAN if taken else (Color(HOT, 0.6 + 0.4 * sin(_time * 5.0)) if open else IRON_EDGE)
			draw_arc(at, r, 0.0, TAU, 32, rim, 2.5 if taken or open else 1.5, true)
			if node.kind == SkillTree.Kind.BIG:
				draw_arc(at, r - 6.0, 0.0, TAU, 32, Color(IRON_DARK, 0.6), 2.0, true)
			if id == selected:
				draw_arc(at, r + 7.0, 0.0, TAU, 40, BONE, 2.0, true)
			if node.kind == SkillTree.Kind.SMALL and node.max_points > 1:
				var font := UiFonts.body()
				var text := "%d/%d" % [tree.points_in(id), node.max_points]
				draw_string(font, at + Vector2(-30, r + 20), text, HORIZONTAL_ALIGNMENT_CENTER, 60, 17, BONE if taken else DIM)

	## The skill's shape behind the nodes (SkillTree.shapes and bands), in
	## dark iron with a worn edge.
	func _draw_silhouette() -> void:
		var filled: Array[PackedVector2Array] = []
		for shape in tree.shapes:
			var points := PackedVector2Array()
			for p in shape:
				points.append(_to_screen(p))
			filled.append(points)
			draw_colored_polygon(points, IRON_DARK)
		for points in filled:
			draw_polyline(_closed(points), Color(IRON_EDGE, 0.35), 2.0, true)
		for band in tree.bands:
			var points := PackedVector2Array()
			for p in band[0]:
				points.append(_to_screen(p))
			draw_polyline(points, Color(IRON, 0.5), float(band[1]), true)

	func _closed(points: PackedVector2Array) -> PackedVector2Array:
		var out := points.duplicate()
		out.append(points[0])
		return out
