class_name SkillPicker
extends Control
## Full-screen skill picker (built in code; layout after PoE 2's skill gem
## window, look in metal, bone and gore with D2 / grimdark ornament: UiFrames).
## Top: a small "Skills" plate in iron scrollwork, close X on the right; a
## proper skull sits on the tree frame's top edge (its jaw shifts now and then,
## embers in its sockets flare on the heartbeat). Panel edges are big bones
## (BoneFrame) lit by a flickering lamp (UiLight); a beetle now and then on the
## dark behind, dust in the light, a slow drip off the tree frame.
## Left: one tab per attribute (STR, DEX, INT), the equipped skill
## under them. Right: that style's tree in an iron frame, one recessed band per
## row (3 skills each, 5 rows, lowest level at the bottom), a bone plaque with
## the row's level. Closed rows still show their skills, dimmed. Skills whose
## other needs aren't met (the right weapon) are greyed out; the equipped one
## sits in a blood frame. Bottom: a short description of the tapped skill and
## three buttons: Equip, Skill tree (SkillTreeView; Fireball only so far), Info (an overlay with every
## number). The game keeps running behind it.
## Set `player` before adding it; show it with open().

signal closed

const PANEL := Color(0.16, 0.07, 0.08)
const PANEL_LIGHT := Color(0.24, 0.1, 0.1)
const BLOOD := Color(0.5, 0.13, 0.13)
const BONE := Color(0.88, 0.8, 0.68)
const DIM := Color(0.5, 0.4, 0.38)
const GOLD := Color(0.96, 0.76, 0.3)
const GOOD := Color(0.6, 0.85, 0.5)
const BAD := Color(0.95, 0.45, 0.4)
## The equipped skill: blood, not gold (metal, bone and gore look).
const EQUIPPED := Color(0.92, 0.42, 0.36)
const PLAQUE_TEXT := Color(0.2, 0.1, 0.08)
const SLOT_SIZE := 126
const TAB_WIDTH := 176
const TAB_HEIGHT := 92
const PLAQUE_WIDTH := 48
const HEADER_HEIGHT := 64
## No spot picked: the bottom panel shows the equipped skills instead.
const NONE := Vector2i(-1, -1)
const LOADOUT_SIZE := 104

var player: Player

var _style: StringName = &"str"
var _spot := NONE  # (row, col) of the tapped spot; NONE: nothing picked (the loadout shows).
var _name_line: HBoxContainer
var _buttons_line: HBoxContainer
var _loadout: HBoxContainer  # The four skill slots (Player.slots), shown when nothing is picked.
var _loadout_buttons: Array[Button] = []
var _style_buttons: Dictionary = {}  # style -> Button
var _slots: Array = []  # [row][col] -> Button
var _row_labels: Array[Label] = []
var _row_bands: Array[PanelContainer] = []
var _equipped_name: Label
var _detail_name: Label
var _detail_need: Label
var _detail_text: Label
var _level_line: HBoxContainer
var _detail_level: Label
var _detail_xp: Control
var _equip_button: Button
var _info_button: Button
var _tree_button: Button
var _tree_view: SkillTreeView
var _info: Control
var _info_name: Label
var _info_need: Label
var _info_text: Label
var _info_grid: GridContainer
var _tab_plates: Dictionary = {}  # style -> Label
# Light and motion (see _process).
var _light: ShaderMaterial
var _glow: TextureRect
var _strips: Array[TextureRect] = []
var _ui_light: UiLight
var _skull: Control  # The skull on the tree frame (and its jaw, embers).
var _jaw: TextureRect
var _embers: Array[TextureRect] = []
var _jaw_wait := 3.0
var _eyes: Array[GoreEye] = []
var _tree: VBoxContainer  # The rows (faded in on a tab switch).
var _tree_frame: PanelContainer
var _equipped_slot: Button
var _flicker := 1.0
var _flicker_target := 1.0
var _flicker_wait := 0.0


func _ready() -> void:
	texture_filter = TEXTURE_FILTER_LINEAR  # Painted at full resolution (Phase 4): smooth.
	theme = Theme.new()  # Body text in Alegreya Sans; headers set Cinzel (UiFonts).
	theme.default_font = UiFonts.body()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP  # Taps don't fall through to the game.
	_build()
	_build_info()
	_tree_view = SkillTreeView.new()
	_tree_view.player = player
	add_child(_tree_view)
	player.loadout_changed.connect(_refresh)
	player.skill_leveled.connect(func(_skill: StringName, _level: int) -> void:
		if visible:
			_refresh())


## Shows the picker with nothing picked (the bottom panel shows the equipped
## skills), on the first equipped skill's tab.
func open() -> void:
	for id in player.slots:
		var skill := SkillCatalog.find(id)
		if skill != null:
			_style = skill.style
			break
	_spot = NONE
	_info.visible = false
	visible = true
	_refresh()
	_drop_in()
	if OS.is_debug_build() and "--skillinfo" in OS.get_cmdline_user_args():
		_pick_first()
		_show_info()  # Debug: open with the Info overlay up.
	if OS.is_debug_build() and "--skilltree" in OS.get_cmdline_user_args():
		_pick_first()
		_open_tree()  # Debug: open on the tab's first skill's tree.


## Debug: picks the tab's first skill.
func _pick_first() -> void:
	for row in SkillCatalog.ROWS:
		for col in SkillCatalog.COLUMNS:
			if SkillCatalog.at(_style, row, col) != null:
				_spot = Vector2i(row, col)
				_refresh()
				return


func close() -> void:
	var tween := create_tween()  # A quick fade, then gone.
	tween.tween_property(self, "modulate:a", 0.0, 0.12)
	tween.tween_callback(func() -> void:
		visible = false
		modulate.a = 1.0
		closed.emit())


func _build() -> void:
	# Near black with faint veins.
	var bg := TextureRect.new()
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	bg.texture = UiFrames.veins_texture()
	bg.stretch_mode = TextureRect.STRETCH_TILE
	_ui_light = UiLight.new()
	_ui_light.add_light(Vector2(360, 10), Color(1.0, 0.7, 0.45), 0.55, 320.0, 0.15, 30.0)
	_ui_light.ambient = 0.72
	add_child(_ui_light)
	bg.texture_filter = TEXTURE_FILTER_LINEAR
	add_child(bg)
	var beetles := Beetles.new()  # On the dark behind the panels (seen in the gaps).
	beetles.max_count = 1
	beetles.respawn = Vector2(10.0, 25.0)
	add_child(beetles)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 12)
	add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	margin.add_child(column)
	var ornaments := Control.new()  # Corner caps over the frames (see _corner_caps).
	ornaments.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	ornaments.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(ornaments)
	_ui_light.add_dust(ornaments)

	# Header (Jacob: smaller): a bone "Skills" plate in curled iron scrollwork
	# (Jacob: no horned skulls), a round medallion to close on the right.
	var header := HBoxContainer.new()
	header.custom_minimum_size = Vector2(0, HEADER_HEIGHT)
	header.add_theme_constant_override("separation", 0)
	column.add_child(header)
	var left_space := Control.new()
	left_space.custom_minimum_size = Vector2(68, 0)
	left_space.size_flags_horizontal = SIZE_EXPAND_FILL
	header.add_child(left_space)
	header.add_child(_sprite(UiOrnaments.scroll(false)))
	var title := _label("Skills", 28, PLAQUE_TEXT)
	_header(title)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.custom_minimum_size = Vector2(150, 0)
	title.size_flags_vertical = SIZE_SHRINK_CENTER
	title.add_theme_stylebox_override("normal", UiFrames.style(&"label"))
	header.add_child(title)
	header.add_child(_sprite(UiOrnaments.scroll(true)))
	var right_space := HBoxContainer.new()
	right_space.size_flags_horizontal = SIZE_EXPAND_FILL
	right_space.alignment = BoxContainer.ALIGNMENT_END
	header.add_child(right_space)
	var close_button := _medallion()
	close_button.pressed.connect(func() -> void:
		Sfx.play(&"ui_press")
		close())
	right_space.add_child(close_button)

	# Body: play style tabs (and the equipped skill) on the left, the tree on the right.
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 10)
	column.add_child(body)
	var styles := VBoxContainer.new()
	styles.add_theme_constant_override("separation", 8)
	body.add_child(styles)
	var style_group := ButtonGroup.new()
	for entry in SkillCatalog.STYLES:
		var style: StringName = entry[0]
		var button := _button("", 22)
		button.custom_minimum_size = Vector2(TAB_WIDTH, TAB_HEIGHT)
		button.toggle_mode = true
		button.button_group = style_group
		button.icon = UiArt.icon(style)
		button.expand_icon = true
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		button.add_theme_constant_override("icon_max_width", 62)  # Painted icons keep a margin round the art.
		for state in ["normal", "hover", "disabled"]:
			button.add_theme_stylebox_override(state, UiFrames.style(&"tab"))
		for state in ["pressed", "hover_pressed"]:
			button.add_theme_stylebox_override(state, UiFrames.style(&"tab_active"))
		button.pressed.connect(_on_style_pressed.bind(style))
		styles.add_child(button)
		_style_buttons[style] = button
		# The name on a bone plate right of the icon (lit up on the active tab).
		var plate := _label(entry[1], 18, PLAQUE_TEXT)
		_header(plate)
		plate.resize_font_to_fit = true  # Godot 4.8: long class names ("Juggernaut") shrink to fit.
		plate.minimum_font_size = 11
		plate.maximum_font_size = 18
		plate.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		plate.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		plate.add_theme_stylebox_override("normal", UiFrames.style(&"label"))
		plate.mouse_filter = MOUSE_FILTER_IGNORE
		plate.anchor_right = 1.0
		plate.anchor_top = 0.5
		plate.anchor_bottom = 0.5
		plate.offset_left = 62
		plate.offset_right = -8
		plate.offset_top = -22
		plate.offset_bottom = 22
		button.add_child(plate)
		_tab_plates[style] = plate
	var tab_gap := Control.new()
	tab_gap.custom_minimum_size = Vector2(0, 16)
	styles.add_child(tab_gap)
	var equipped_title := _label("Equipped", 20, DIM)
	equipped_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	styles.add_child(equipped_title)
	_equipped_name = _label("", 24, EQUIPPED)
	_equipped_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_equipped_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_equipped_name.custom_minimum_size = Vector2(TAB_WIDTH, 0)
	styles.add_child(_equipped_name)

	# The tree: an iron frame holding one recessed band per row, lowest level
	# at the bottom, a bone plaque with the row's level at its top left.
	var frame := PanelContainer.new()
	frame.size_flags_horizontal = SIZE_EXPAND_FILL
	frame.add_theme_stylebox_override("panel", UiFrames.style(&"panel"))
	body.add_child(frame)
	_corner_caps(frame, ornaments, true)
	_add_skull(frame, ornaments)
	ornaments.add_child(UiDrips.new(frame))
	_pin(frame, ornaments, UiOrnaments.splatter(1), Vector2(0.78, 0.0), Vector2(0, 14))
	_pin(frame, ornaments, UiOrnaments.splatter(2), Vector2(1.0, 0.55), Vector2(-14, 0))
	var tree := VBoxContainer.new()
	tree.add_theme_constant_override("separation", 6)
	frame.add_child(tree)
	_tree = tree
	_tree_frame = frame
	frame.gui_input.connect(_on_empty_input)  # A tap on nothing: back to the equipped skills.
	tree.add_child(_rune_strip(1))
	_slots.resize(SkillCatalog.ROWS)
	_row_labels.resize(SkillCatalog.ROWS)
	_row_bands.resize(SkillCatalog.ROWS)
	var slot_group := ButtonGroup.new()
	slot_group.allow_unpress = true  # Tap the picked skill again: nothing picked.
	for row in range(SkillCatalog.ROWS - 1, -1, -1):  # Top row first; row 0 at the bottom.
		var band := PanelContainer.new()
		tree.add_child(band)
		_row_bands[row] = band
		band.gui_input.connect(_on_empty_input)
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 6)
		band.add_child(line)
		var plaque_column := VBoxContainer.new()
		plaque_column.custom_minimum_size = Vector2(PLAQUE_WIDTH, 0)
		line.add_child(plaque_column)
		var plaque := _label(str(SkillCatalog.ROW_LEVELS[row]), 22, PLAQUE_TEXT)
		_header(plaque)
		plaque.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		plaque.add_theme_stylebox_override("normal", UiFrames.style(&"plaque"))
		plaque_column.add_child(plaque)
		_row_labels[row] = plaque
		var buttons: Array[Button] = []
		for col in SkillCatalog.COLUMNS:
			var slot := _button("", 19)
			slot.custom_minimum_size = Vector2(0, SLOT_SIZE)
			slot.size_flags_horizontal = SIZE_EXPAND_FILL
			slot.toggle_mode = true
			slot.button_group = slot_group
			slot.clip_text = true
			slot.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			_icon_on_top(slot)
			slot.add_child(_level_tag())
			slot.pressed.connect(_on_spot_pressed.bind(row, col))
			line.add_child(slot)
			buttons.append(slot)
		_slots[row] = buttons

	# The tapped skill (Jacob: smaller): name, needs, a short description, and
	# three buttons. The numbers are in the Info overlay.
	var details := PanelContainer.new()
	details.size_flags_vertical = SIZE_EXPAND_FILL
	details.add_theme_stylebox_override("panel", UiFrames.style(&"panel"))
	column.add_child(details)
	_corner_caps(details, ornaments)
	_pin(details, ornaments, UiOrnaments.splatter(3), Vector2(0.0, 0.3), Vector2(14, 0))
	_pin(details, ornaments, UiOrnaments.splatter(4), Vector2(0.62, 1.0), Vector2(0, -12))
	# Sinew stapled across the gap between the tree and the details (biomass).
	_pin(details, ornaments, UiOrnaments.sinew(150, 5), Vector2(0.3, 0.0), Vector2(0, 2))
	_pin(details, ornaments, UiOrnaments.sinew(110, 6), Vector2(0.86, 0.0), Vector2(0, 0))
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 2)
	details.add_child(info)
	var name_line := HBoxContainer.new()
	_name_line = name_line
	info.add_child(name_line)
	_detail_name = _label("", 28, BONE)
	_header(_detail_name)
	_detail_name.size_flags_horizontal = SIZE_EXPAND_FILL
	name_line.add_child(_detail_name)
	_detail_need = _label("", 22, GOOD)
	_detail_need.size_flags_vertical = SIZE_SHRINK_CENTER
	name_line.add_child(_detail_need)
	# The skill's level and a thin XP bar toward the next (Jacob, 2026-12-11).
	_level_line = HBoxContainer.new()
	_level_line.add_theme_constant_override("separation", 10)
	info.add_child(_level_line)
	_detail_level = _label("", 18, GOLD)
	_header(_detail_level)
	_level_line.add_child(_detail_level)
	_detail_xp = _xp_bar(Vector2(0, 8))
	_detail_xp.size_flags_horizontal = SIZE_EXPAND_FILL
	_detail_xp.size_flags_vertical = SIZE_SHRINK_CENTER
	_level_line.add_child(_detail_xp)
	_detail_text = _label("", 24, BONE)
	_detail_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_text.size_flags_vertical = SIZE_EXPAND_FILL
	info.add_child(_detail_text)
	# Nothing picked: the four skill slots (Jacob, 2026-12-11).
	_loadout = HBoxContainer.new()
	_loadout.alignment = BoxContainer.ALIGNMENT_CENTER
	_loadout.add_theme_constant_override("separation", 14)
	_loadout.size_flags_vertical = SIZE_EXPAND_FILL
	info.add_child(_loadout)
	for i in Player.SLOTS:
		var square := _button("", 15)
		square.custom_minimum_size = Vector2(LOADOUT_SIZE, LOADOUT_SIZE)
		square.size_flags_vertical = SIZE_SHRINK_CENTER
		square.clip_text = true
		square.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_icon_on_top(square)
		square.add_child(_level_tag())
		var xp := _xp_bar(Vector2.ZERO)  # Its XP toward the next level, along the bottom.
		xp.name = "Xp"
		xp.anchor_left = 0.0
		xp.anchor_right = 1.0
		xp.anchor_top = 1.0
		xp.anchor_bottom = 1.0
		xp.offset_left = 10.0
		xp.offset_right = -10.0
		xp.offset_top = -12.0
		xp.offset_bottom = -6.0
		square.add_child(xp)
		square.pressed.connect(_on_loadout_pressed.bind(i))
		var fill := ColorRect.new()  # Life Flask: its blood rising in the square.
		fill.name = "Fill"
		fill.color = Color(0.7, 0.04, 0.03, 0.45)
		fill.mouse_filter = MOUSE_FILTER_IGNORE
		fill.anchor_left = 0.0
		fill.anchor_right = 1.0
		fill.anchor_top = 1.0
		fill.anchor_bottom = 1.0
		fill.offset_left = 6
		fill.offset_right = -6
		fill.offset_bottom = -6
		square.add_child(fill)
		_loadout.add_child(square)
		_loadout_buttons.append(square)
	info.add_child(_rune_strip(2))
	var buttons_line := HBoxContainer.new()
	_buttons_line = buttons_line
	buttons_line.add_theme_constant_override("separation", 8)
	info.add_child(buttons_line)
	_equip_button = _button("Equip", 26)
	_equip_button.pressed.connect(_on_equip_pressed)
	# The main action in blood red (like a dark fantasy kit's forge button).
	_equip_button.add_theme_stylebox_override("normal", UiFrames.style(&"slot_equipped"))
	_equip_button.add_theme_stylebox_override("hover", UiFrames.style(&"slot_equipped_selected"))
	_equip_button.add_theme_stylebox_override("pressed", UiFrames.style(&"slot_equipped_selected"))
	_equip_button.add_theme_stylebox_override("hover_pressed", UiFrames.style(&"slot_equipped_selected"))
	_tree_button = _button("Skill tree", 22)
	_tree_button.pressed.connect(_open_tree)  # Its own tree (SkillTreeView); greyed out for skills without one yet.
	_info_button = _button("Info", 26)
	_info_button.pressed.connect(_show_info)
	for button in [_equip_button, _tree_button, _info_button]:
		button.custom_minimum_size = Vector2(0, 64)
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		buttons_line.add_child(button)

	# Light: a lamp pool from the top centre into a dark vignette (multiplied,
	# smooth), and a faint warm glow added in the pool.
	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	shade.mouse_filter = MOUSE_FILTER_IGNORE
	_light = ShaderMaterial.new()
	_light.shader = preload("res://shaders/ui_light.gdshader")
	shade.material = _light
	shade.resized.connect(func() -> void: _light.set_shader_parameter("rect_size", shade.size))
	add_child(shade)
	_glow = TextureRect.new()
	_glow.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	_glow.offset_bottom = 720
	_glow.texture = _glow_texture()
	_glow.stretch_mode = TextureRect.STRETCH_SCALE
	_glow.texture_filter = TEXTURE_FILTER_LINEAR
	_glow.mouse_filter = MOUSE_FILTER_IGNORE
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = add
	_glow.modulate = Color(1.0, 0.6, 0.4, 0.16)
	add_child(_glow)


## The Info overlay: the tapped skill's every number in a framed panel with
## skulls on its top corners; a tap outside it or its X closes it.
func _build_info() -> void:
	_info = Control.new()
	_info.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_info.visible = false
	add_child(_info)
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	dim.color = Color(0, 0, 0, 0.7)
	dim.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			_info.visible = false)
	_info.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	center.mouse_filter = MOUSE_FILTER_IGNORE
	_info.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(600, 0)
	panel.add_theme_stylebox_override("panel", UiFrames.style(&"panel"))
	center.add_child(panel)
	var ornaments := Control.new()
	ornaments.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	ornaments.mouse_filter = MOUSE_FILTER_IGNORE
	_info.add_child(ornaments)
	_corner_caps(panel, ornaments)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)
	var top := HBoxContainer.new()
	box.add_child(top)
	_info_name = _label("", 32, BONE)
	_header(_info_name)
	_info_name.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(_info_name)
	var x := _medallion()
	x.pressed.connect(func() -> void:
		Sfx.play(&"ui_press")
		_info.visible = false)
	top.add_child(x)
	_info_need = _label("", 24, GOOD)
	box.add_child(_info_need)
	_info_text = _label("", 25, BONE)
	_info_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_info_text)
	box.add_child(_rune_strip(3))
	_info_grid = GridContainer.new()
	_info_grid.columns = 2
	_info_grid.add_theme_constant_override("h_separation", 24)
	_info_grid.add_theme_constant_override("v_separation", 4)
	box.add_child(_info_grid)


func _refresh() -> void:
	if not visible or player == null:
		return
	var names: Array[String] = []
	for id in player.slots:
		var skill := SkillCatalog.find(id)
		if skill != null:
			names.append(skill.name + ("" if player.can_use(skill) else " (wrong weapon)"))
	_equipped_name.text = "\n".join(names) if not names.is_empty() else "nothing"
	(_style_buttons[_style] as Button).button_pressed = true
	for style in _tab_plates:  # The active tab's name plate lit, the others in shadow.
		(_tab_plates[style] as Label).modulate = Color.WHITE if style == _style else Color(0.6, 0.55, 0.52)

	if _equipped_slot != null:
		_equipped_slot.self_modulate = Color.WHITE
	_equipped_slot = null
	for row in SkillCatalog.ROWS:
		var open: bool = player.level >= SkillCatalog.ROW_LEVELS[row]
		_row_labels[row].modulate = Color.WHITE if open else Color(0.55, 0.5, 0.48)
		_row_bands[row].add_theme_stylebox_override("panel", UiFrames.style(&"band" if open else &"band_locked"))
		for col in SkillCatalog.COLUMNS:
			var rune_seed := posmod(String(_style).hash(), 50) + row * SkillCatalog.COLUMNS + col
			_fill_slot(_slots[row][col], SkillCatalog.at(_style, row, col), open, rune_seed)
	if _spot == NONE:
		for row in SkillCatalog.ROWS:
			for col in SkillCatalog.COLUMNS:
				(_slots[row][col] as Button).set_pressed_no_signal(false)
	else:
		(_slots[_spot.x][_spot.y] as Button).button_pressed = true
	_show_details()


## The four skill slots in the bottom panel (nothing picked): each equipped
## skill's icon in a blood frame (tap: pick it in the grid), empty open slots
## in plain iron, locked ones in rust with the boss that opens them.
func _fill_loadout() -> void:
	for i in Player.SLOTS:
		var square := _loadout_buttons[i]
		var skill := SkillCatalog.find(player.slots[i])
		var style: StringName = &"slot"
		square.modulate = Color.WHITE
		square.icon = null
		if i >= player.slots_open:
			square.text = "Act %d\nboss" % (i - Player.SLOTS_AT_START + 1)
			style = &"slot_locked"
			square.modulate = Color(0.6, 0.55, 0.52)
		elif skill == null:
			square.text = "Empty"
			square.modulate = Color(0.75, 0.7, 0.66)
		else:
			square.icon = UiArt.icon(skill.id)
			square.text = skill.name
			style = &"slot_equipped"
			if not player.can_use(skill):
				square.modulate = Color(0.62, 0.55, 0.55)
		square.add_theme_font_size_override("font_size", 15 if skill == null or skill.name.length() <= 8 else 12)
		square.add_theme_stylebox_override("normal", UiFrames.style(style))
		square.add_theme_stylebox_override("hover", UiFrames.style(&"slot_equipped_selected" if skill != null else style))
		square.add_theme_stylebox_override("pressed", UiFrames.style(style))
		square.add_theme_stylebox_override("hover_pressed", UiFrames.style(style))
		square.add_theme_stylebox_override("disabled", UiFrames.style(style))
		square.disabled = skill == null
		var open_skill := skill if i < player.slots_open else null
		_show_level_tag(square, open_skill)
		var xp := square.get_node("Xp") as Control
		xp.visible = open_skill != null
		if open_skill != null:
			_set_xp(xp, player.skill_xp_ratio(skill.id))
	_update_flask_fill()


## The Life Flask's square fills with blood as kills fill the flask.
func _update_flask_fill() -> void:
	for i in Player.SLOTS:
		var fill := _loadout_buttons[i].get_node("Fill") as ColorRect
		fill.visible = player.slots[i] == &"life_flask" and i < player.slots_open
		fill.offset_top = -6.0 - (LOADOUT_SIZE - 12.0) * player.flask_fill
		fill.color.a = 0.6 if player.flask_fill >= 1.0 else 0.4


func _on_loadout_pressed(i: int) -> void:
	var skill := SkillCatalog.find(player.slots[i])
	if skill == null:
		return
	Sfx.play(&"ui_press")
	var switched := skill.style != _style
	_style = skill.style
	_spot = Vector2i(skill.row, skill.col)
	_refresh()
	if switched:
		_pop_slots()


## One grid spot. Every skill shows, also in closed rows (Jacob: show all the
## skills): there it's dimmed on rusty iron. An empty spot is "?", a skill whose
## weapon is missing is greyed out, the equipped one sits in a blood frame.
func _fill_slot(slot: Button, skill: SkillData, row_open: bool, rune_seed: int) -> void:
	if skill == null:  # A rune cut in iron: a skill still to be discovered.
		slot.icon = UiOrnaments.rune(rune_seed)
		slot.text = ""
	else:
		slot.icon = UiArt.icon(skill.id)
		slot.text = skill.name
		slot.add_theme_font_size_override("font_size", _fitting_size(slot, skill.name))  # Long names (Frost Bloom) fit.
	_show_level_tag(slot, skill)
	if not row_open:
		slot.modulate = Color(0.45, 0.4, 0.4)
	elif skill != null and not player.can_use(skill):
		slot.modulate = Color(0.62, 0.55, 0.55)
	else:
		slot.modulate = Color.WHITE
	var equipped := skill != null and player.is_equipped(skill.id)
	if equipped and _equipped_slot == null:
		_equipped_slot = slot  # Its blood frame throbs with the heartbeat.
	var normal: StringName = &"slot_equipped" if equipped else (&"slot" if row_open else &"slot_locked")
	var picked: StringName = &"slot_equipped_selected" if equipped else &"slot_selected"
	slot.add_theme_stylebox_override("normal", UiFrames.style(normal))
	slot.add_theme_stylebox_override("hover", UiFrames.style(normal if equipped or not row_open else &"slot_hover"))
	slot.add_theme_stylebox_override("pressed", UiFrames.style(picked))
	slot.add_theme_stylebox_override("hover_pressed", UiFrames.style(picked))


## What the tapped skill needs, and whether the character has it all.
func _needs(skill: SkillData) -> Array:
	var row_level: int = SkillCatalog.ROW_LEVELS[skill.row]
	var needs: Array[String] = []
	var met := true
	if player.level < row_level:
		needs.append("level %d" % row_level)
		met = false
	if skill.weapon != SkillData.Weapon.ANY:
		needs.append(skill.weapon_text().to_lower())
		met = met and skill.weapon == player.weapon_kind()
	var text := "Needs: " + (", ".join(needs) if not needs.is_empty() else "nothing")
	if skill.mana_cost > 0.0:  # Every skill costs mana (Jacob).
		text = "%d mana · %s" % [roundi(skill.mana_cost), text]
	return [text, met]


func _show_details() -> void:
	var nothing := _spot == NONE
	_loadout.visible = nothing
	_detail_text.visible = not nothing
	var shown := SkillCatalog.at(_style, _spot.x, _spot.y) if not nothing else null
	_level_line.visible = shown != null
	if shown != null:
		_detail_level.text = _level_text(shown)
		_set_xp(_detail_xp, player.skill_xp_ratio(shown.id))
	_buttons_line.visible = not nothing
	if nothing:  # The equipped skills (Jacob: when no skill is picked).
		_detail_name.text = "Equipped skills"
		_detail_need.text = "%d / %d slots open" % [player.slots_open, Player.SLOTS]
		_detail_need.add_theme_color_override("font_color", DIM)
		_fill_loadout()
		return
	var skill := SkillCatalog.at(_style, _spot.x, _spot.y)
	if skill == null:
		var row_level: int = SkillCatalog.ROW_LEVELS[_spot.x]
		_detail_name.text = "Unknown skill"
		_detail_need.text = "Opens at level %d" % row_level if player.level < row_level else ""
		_detail_need.add_theme_color_override("font_color", BAD)
		_detail_text.text = "%s skill still to be discovered." % SkillCatalog.style_name(_style)
		_equip_button.text = "Equip"
		_equip_button.disabled = true
		_info_button.disabled = true
		_tree_button.disabled = true
		return
	_detail_name.text = skill.name
	var needs := _needs(skill)
	_detail_need.text = needs[0]
	_detail_need.add_theme_color_override("font_color", GOOD if needs[1] else BAD)
	_detail_text.text = skill.description
	# Equip puts it in the first free open slot; Remove takes it out.
	if player.is_equipped(skill.id):
		_equip_button.text = "Remove"
		_equip_button.disabled = false
	elif player.slots.slice(0, player.slots_open).count(&"") == 0:
		_equip_button.text = "Slots full"
		_equip_button.disabled = true
	else:
		_equip_button.text = "Equip"
		_equip_button.disabled = not needs[1]
	_info_button.disabled = false
	_tree_button.disabled = player.skill_tree(skill.id) == null


func _open_tree() -> void:
	var skill := SkillCatalog.at(_style, _spot.x, _spot.y)
	if skill == null or player.skill_tree(skill.id) == null:
		return
	Sfx.play(&"ui_press")
	_tree_view.open(skill)


func _show_info() -> void:
	Sfx.play(&"ui_press")
	var skill := SkillCatalog.at(_style, _spot.x, _spot.y)
	if skill == null:
		return
	_info_name.text = skill.name
	var needs := _needs(skill)
	_info_need.text = needs[0]
	_info_need.add_theme_color_override("font_color", GOOD if needs[1] else BAD)
	_info_text.text = skill.description
	for child in _info_grid.get_children():
		child.queue_free()
	var rows: Array = skill.info if not skill.info.is_empty() else Array(skill.stats).map(func(s: String) -> Array: return [s, ""])
	for pair in rows:
		_info_grid.add_child(_label(pair[0], 24, DIM))
		var value := _label(pair[1], 24, BONE)
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		value.size_flags_horizontal = SIZE_EXPAND_FILL
		_info_grid.add_child(value)
	_info.visible = true


func _on_style_pressed(style: StringName) -> void:
	Sfx.play(&"ui_press")
	_style = style
	_spot = Vector2i(0, 1)
	for row in SkillCatalog.ROWS:  # Select its first skill, if it has one.
		for col in SkillCatalog.COLUMNS:
			if SkillCatalog.at(style, row, col) != null:
				_spot = Vector2i(row, col)
				break
	_refresh()
	_pop_slots()


func _on_spot_pressed(row: int, col: int) -> void:
	Sfx.play(&"ui_press")
	# Again, or an undiscovered spot: nothing picked (the equipped skills show).
	var again := Vector2i(row, col) == _spot
	_spot = NONE if again or SkillCatalog.at(_style, row, col) == null else Vector2i(row, col)
	if _spot == NONE:
		_refresh()
	else:
		_show_details()


## A tap on nothing in the grid (between the spots, round the frame): nothing
## picked, so the bottom panel shows the equipped skills again (Jacob).
func _on_empty_input(event: InputEvent) -> void:
	var press := event as InputEventMouseButton
	if press == null or not press.pressed or press.button_index != MOUSE_BUTTON_LEFT or _spot == NONE:
		return
	Sfx.play(&"ui_press")
	_spot = NONE
	_refresh()


func _on_equip_pressed() -> void:
	var skill := SkillCatalog.at(_style, _spot.x, _spot.y)
	if skill != null and player.is_equipped(skill.id):
		Sfx.play(&"ui_press")
		player.unequip_skill(skill.id)  # Refreshes through loadout_changed.
	elif skill != null and player.can_use(skill) and player.equip_skill(skill.id):
		Sfx.play(&"ui_confirm")
		var slot := _slots[_spot.x][_spot.y] as Button
		_blood_burst(slot.get_global_rect().get_center())
		_pop(slot, 1.18, 0.0)
		get_tree().create_timer(0.12).timeout.connect(func() -> void: _pop(slot, 1.0))
	else:
		Sfx.play(&"ui_press")


## Light and motion while open: the lamp flickers, the runes and the equipped
## skill's blood frame throb with the world's heartbeat, the skull's embers flare
## on the beat, its jaw moves now and then.
func _process(delta: float) -> void:
	if not visible:
		return
	if _spot == NONE:
		_update_flask_fill()
	var beat := Heartbeat.pulse()
	_flicker_wait -= delta
	if _flicker_wait <= 0.0:
		_flicker_wait = randf_range(0.06, 0.25)
		_flicker_target = randf_range(0.97, 1.03) if randf() < 0.9 else randf_range(0.85, 0.92)  # A rare dip.
	_flicker = lerpf(_flicker, _flicker_target, minf(delta * 12.0, 1.0))
	_light.set_shader_parameter("flicker", _flicker)
	_glow.modulate.a = 0.14 * _flicker + 0.05 * beat
	for strip in _strips:
		strip.modulate = Color(1.0 + 0.12 * beat, 1.0, 1.0)  # Carved: only a faint warmth on the beat.
	if _equipped_slot != null:
		_equipped_slot.self_modulate = Color(1.0 + 0.3 * beat, 1.0, 1.0)
	if _spot != NONE and _spot.x < _slots.size() and _slots[_spot.x] != null:  # The eyes glance at the picked skill when idle.
		var picked := (_slots[_spot.x][_spot.y] as Control).get_global_rect().get_center()
		for eye in _eyes:
			eye.focus = picked
	# The skull: embers in its sockets glow faintly, flaring on the beat.
	for ember in _embers:
		ember.modulate.a = 0.1 + 0.3 * beat + 0.05 * sin(Time.get_ticks_msec() * 0.003)
	# Its jaw slackens a little and shuts again now and then.
	_jaw_wait -= delta
	if _jaw_wait <= 0.0 and _jaw != null:
		_jaw_wait = randf_range(4.0, 10.0)
		var tween := _jaw.create_tween()
		tween.tween_property(_jaw, "position:y", BoneArt.JAW_AT.y + randf_range(3.0, 6.0), 0.5).set_trans(Tween.TRANS_SINE)
		tween.tween_interval(randf_range(0.3, 1.2))
		tween.tween_property(_jaw, "position:y", BoneArt.JAW_AT.y, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


## An ornament as a TextureRect, at its own size, centred in its box.
func _sprite(texture: Texture2D) -> TextureRect:
	var sprite := TextureRect.new()
	sprite.texture = texture
	sprite.texture_filter = TEXTURE_FILTER_LINEAR
	sprite.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	sprite.mouse_filter = MOUSE_FILTER_IGNORE
	sprite.size_flags_vertical = SIZE_SHRINK_CENTER
	return sprite


## A strip of blood runes in an iron groove, full width (throbs in _process).
func _rune_strip(p_seed: int) -> TextureRect:
	var strip := TextureRect.new()
	strip.texture = UiOrnaments.rune_strip(p_seed)
	strip.stretch_mode = TextureRect.STRETCH_TILE
	strip.texture_filter = TEXTURE_FILTER_LINEAR
	strip.mouse_filter = MOUSE_FILTER_IGNORE
	strip.custom_minimum_size = Vector2(0, strip.texture.get_height())
	strip.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_strips.append(strip)
	return strip


## The round iron close medallion (blood centre, bone X).
func _medallion() -> TextureButton:
	var button := TextureButton.new()
	button.texture_normal = UiOrnaments.medallion(&"normal")
	button.texture_hover = UiOrnaments.medallion(&"hover")
	button.texture_pressed = UiOrnaments.medallion(&"pressed")
	button.texture_filter = TEXTURE_FILTER_LINEAR
	button.size_flags_vertical = SIZE_SHRINK_CENTER
	return button


## A soft warm spot for the lamp's glow.
func _glow_texture() -> Texture2D:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1, 1, 1, 1))
	gradient.set_color(1, Color(1, 1, 1, 0))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.0)
	texture.fill_to = Vector2(0.5, 0.75)
	texture.width = 180
	texture.height = 180
	return texture


## Big bones round `target`'s edges (BoneFrame; Jacob: no iron brackets or
## horned skulls), and gory eyes in flesh on its top corners if `eyes`; put on
## `layer` (drawn over the frames, under anything added after it).
func _corner_caps(target: Control, layer: Control, eyes: bool = false) -> void:
	layer.add_child(BoneFrame.new(target, _ui_light))
	if not eyes:
		return
	for corner in 2:
		var left := corner == 0
		var anchor := Vector2(0.0 if left else 1.0, 0.0)
		var eye := GoreEye.new(not left)  # Flesh grown over the corner, an eye in it.
		layer.add_child(eye)
		_eyes.append(eye)
		var into := eye.corner_point() - GoreEye.SIZE * 0.5  # From its centre to its corner point.
		_pin_node(target, eye, anchor, -into + Vector2(4.0 if left else -4.0, 4.0))


## The skull on the middle of `target`'s top edge (Jacob: a proper skull in
## the skill menu): lit by the lamp, a faint ember deep in each socket that
## flares on the heartbeat, a jaw that slackens and shuts now and then.
func _add_skull(target: Control, layer: Control) -> void:
	_skull = Control.new()
	_skull.mouse_filter = MOUSE_FILTER_IGNORE
	_skull.size = BoneArt.SKULL_SIZE + Vector2(0, 30)
	_skull.custom_minimum_size = _skull.size
	layer.add_child(_skull)
	var jaw_art := BoneArt.jaw()
	_jaw = TextureRect.new()
	_jaw.texture = jaw_art[0]
	_jaw.material = _ui_light.lit_for(jaw_art[1])
	_jaw.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_jaw.stretch_mode = TextureRect.STRETCH_SCALE
	_jaw.size = BoneArt.JAW_SIZE
	_jaw.position = BoneArt.JAW_AT
	_jaw.mouse_filter = MOUSE_FILTER_IGNORE
	_skull.add_child(_jaw)
	var art := BoneArt.skull()
	var head := TextureRect.new()
	head.texture = art[0]
	head.material = _ui_light.lit_for(art[1])
	head.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	head.stretch_mode = TextureRect.STRETCH_SCALE
	head.size = BoneArt.SKULL_SIZE
	head.mouse_filter = MOUSE_FILTER_IGNORE
	_skull.add_child(head)
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	for sgn: float in [-1.0, 1.0]:
		var ember := TextureRect.new()
		ember.texture = FX.soft_dot_texture()
		ember.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ember.stretch_mode = TextureRect.STRETCH_SCALE
		ember.size = Vector2(14, 12)
		ember.position = Vector2(48 + sgn * 17.5, 63.0) - ember.size * 0.5
		ember.material = add
		ember.modulate = Color(1.0, 0.25, 0.08, 0.0)
		ember.mouse_filter = MOUSE_FILTER_IGNORE
		_skull.add_child(ember)
		_embers.append(ember)
	# Sits on the frame's top edge, over the bones, a little above it.
	_pin_node(target, _skull, Vector2(0.57, 0.0), Vector2(0, -6))


## A decal (`texture`) on `layer`, centred at `anchor` (0..1 of `target`'s
## rect) plus `offset` pixels.
func _pin(target: Control, layer: Control, texture: Texture2D, anchor: Vector2, offset: Vector2) -> void:
	var piece := _sprite(texture)
	layer.add_child(piece)
	_pin_node(target, piece, anchor, offset)


## Keeps `piece` centred at `anchor` of `target`'s rect plus `offset` when the
## target moves or resizes.
func _pin_node(target: Control, piece: Control, anchor: Vector2, offset: Vector2) -> void:
	var place := func() -> void:
		var r := target.get_global_rect()
		var s: Vector2 = (piece as TextureRect).texture.get_size() if piece is TextureRect else piece.size
		piece.global_position = r.position + r.size * anchor + offset - s * 0.5
		piece.size = s
	target.item_rect_changed.connect(place)
	target.visibility_changed.connect(place)
	place.call_deferred()


## Headers, names, labels and buttons: Cinzel (UiFonts.header).
func _header(control: Control) -> void:
	control.add_theme_font_override("font", UiFonts.header())


func _label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label


## A skill's level in the top right corner of its spot or square ("Level" child).
func _level_tag() -> Label:
	var tag := _label("", 17, GOLD)
	_header(tag)
	tag.name = "Level"
	tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tag.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tag.offset_left = -50.0
	tag.offset_right = -9.0
	tag.offset_top = 5.0
	tag.offset_bottom = 27.0
	tag.add_theme_color_override("font_outline_color", Color(0.05, 0.01, 0.01))
	tag.add_theme_constant_override("outline_size", 5)
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tag


## Shows a skill's level on its spot or square (empty for no skill or level 0).
func _show_level_tag(button: Button, skill: SkillData) -> void:
	var tag := button.get_node("Level") as Label
	var lv := player.skill_level(skill.id) if skill != null else 0
	tag.text = str(lv) if lv > 0 else ""


## A thin XP bar (a dark groove, a gold fill: `_set_xp`), `size` minimum.
func _xp_bar(size: Vector2) -> Control:
	var groove := ColorRect.new()
	groove.color = Color(0.06, 0.03, 0.03, 0.9)
	groove.custom_minimum_size = size
	groove.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fill := ColorRect.new()
	fill.name = "Fill"
	fill.color = GOLD.darkened(0.15)
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fill.anchor_bottom = 1.0
	fill.offset_left = 1.0
	fill.offset_top = 1.0
	fill.offset_bottom = -1.0
	groove.add_child(fill)
	return groove


## Fills an XP bar to `ratio` (0..1).
func _set_xp(bar: Control, ratio: float) -> void:
	var fill := bar.get_node("Fill") as ColorRect
	fill.anchor_right = clampf(ratio, 0.0, 1.0)
	fill.offset_right = -1.0 if ratio >= 1.0 else 0.0


## A skill's level as the details show it.
func _level_text(skill: SkillData) -> String:
	var lv := player.skill_level(skill.id)
	if lv >= Progression.SKILL_MAX_LEVEL:
		return "Level %d (top) · +%d tree points" % [lv, player.skill_bonus_points(skill.id)]
	return "Level %d · +%d tree points" % [lv, player.skill_bonus_points(skill.id)]


## The biggest font size (21 down to 11) at which `text` fits across a skill
## spot (Buttons have no `resize_font_to_fit`, only Labels do in 4.8).
func _fitting_size(slot: Button, text: String) -> int:
	var font := slot.get_theme_font("font")
	var room := (slot.size.x if slot.size.x > 0.0 else 150.0) - 14.0
	for size: int in [21, 17, 15, 14, 13, 12]:
		if font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x <= room:
			return size
	return 11


func _button(text: String, size: int) -> Button:
	var button := Button.new()
	button.text = text
	button.add_theme_font_size_override("font_size", size)
	button.add_theme_color_override("font_color", BONE)
	button.add_theme_color_override("font_pressed_color", BONE)
	button.add_theme_color_override("font_hover_color", BONE)
	button.add_theme_color_override("font_disabled_color", DIM)
	button.add_theme_stylebox_override("normal", UiFrames.style(&"button"))
	button.add_theme_stylebox_override("hover", UiFrames.style(&"button_hover"))
	button.add_theme_stylebox_override("pressed", UiFrames.style(&"button_pressed"))
	button.add_theme_stylebox_override("hover_pressed", UiFrames.style(&"button_pressed"))
	button.add_theme_stylebox_override("disabled", UiFrames.style(&"button_disabled"))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_header(button)
	_squish(button)
	return button


## Icon above the text, scaled up to fill the button.
func _icon_on_top(button: Button) -> void:
	button.expand_icon = true
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	button.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	button.add_theme_constant_override("icon_max_width", 64)


# --- Juice ------------------------------------------------------------------

## Opening: the picker drops in with a heavy little bounce, the rows pop in,
## and dust shakes off the frame as it lands.
func _drop_in() -> void:
	position.y = -70.0
	modulate.a = 0.0
	var tween := create_tween().set_parallel()
	tween.tween_property(self, "position:y", 0.0, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "modulate:a", 1.0, 0.16)
	get_tree().create_timer(0.24).timeout.connect(_dust)
	_pop_slots()


## Dust shaken off the top of the tree's frame.
func _dust() -> void:
	var r := _tree_frame.get_global_rect()
	var p := CPUParticles2D.new()
	p.texture = FX.soft_dot_texture()
	p.one_shot = true
	p.explosiveness = 0.85
	p.amount = 40
	p.lifetime = 1.4
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(r.size.x * 0.5, 4.0)
	p.direction = Vector2(0, -1)
	p.spread = 70.0
	p.initial_velocity_min = 20.0
	p.initial_velocity_max = 90.0
	p.gravity = Vector2(0, 60)
	p.damping_min = 20.0
	p.damping_max = 40.0
	p.scale_amount_min = 0.04
	p.scale_amount_max = 0.12
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.55, 0.47, 0.38, 0.5))
	ramp.set_color(1, Color(0.4, 0.34, 0.28, 0.0))
	p.color_ramp = ramp
	add_child(p)
	p.global_position = Vector2(r.get_center().x, r.position.y + 6.0)
	p.emitting = true
	p.finished.connect(p.queue_free)


## The rows' skills pop in one after another, bottom row first.
func _pop_slots() -> void:
	_tree.modulate.a = 0.4
	create_tween().tween_property(_tree, "modulate:a", 1.0, 0.18)
	for row in SkillCatalog.ROWS:
		for col in SkillCatalog.COLUMNS:
			var slot := _slots[row][col] as Button
			var tween := create_tween()
			tween.tween_callback(func() -> void:  # After layout, so the pivot is the middle.
				slot.pivot_offset = slot.size * 0.5
				slot.scale = Vector2(0.8, 0.8))
			tween.tween_interval(row * 0.035 + col * 0.02)
			tween.tween_property(slot, "scale", Vector2.ONE, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Buttons lift a little under the pointer and squish when pressed.
func _squish(button: Button) -> void:
	button.resized.connect(func() -> void: button.pivot_offset = button.size * 0.5)
	button.mouse_entered.connect(func() -> void:
		if not button.disabled:
			_pop(button, 1.04))
	button.mouse_exited.connect(func() -> void: _pop(button, 1.0))
	button.button_down.connect(func() -> void: _pop(button, 0.93, 0.06))
	button.button_up.connect(func() -> void: _pop(button, 1.04 if button.is_hovered() else 1.0))


## Springs `control` to `to` times its size (`time` 0 = at once).
func _pop(control: Control, to: float, time: float = 0.14) -> void:
	var old: Tween = control.get_meta(&"pop") if control.has_meta(&"pop") else null
	if old != null and old.is_valid():
		old.kill()
	control.pivot_offset = control.size * 0.5
	if time <= 0.0:
		control.scale = Vector2(to, to)
		return
	var tween := control.create_tween()
	tween.tween_property(control, "scale", Vector2(to, to), time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	control.set_meta(&"pop", tween)


## Equipping: a burst of blood flies out of the slot and splashes down.
func _blood_burst(at: Vector2) -> void:
	var p := CPUParticles2D.new()
	p.texture = FX.soft_dot_texture()
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = 34
	p.lifetime = 0.8
	p.direction = Vector2(0, -1)
	p.spread = 180.0
	p.initial_velocity_min = 140.0
	p.initial_velocity_max = 380.0
	p.gravity = Vector2(0, 1100)
	p.scale_amount_min = 0.08
	p.scale_amount_max = 0.24
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.85, 0.15, 0.12, 1.0))
	ramp.set_color(1, Color(0.3, 0.02, 0.03, 0.0))
	ramp.add_point(0.5, Color(0.55, 0.05, 0.06, 0.9))
	p.color_ramp = ramp
	add_child(p)
	p.global_position = at
	p.emitting = true
	p.finished.connect(p.queue_free)
