class_name SkillPicker
extends Control
## Full-screen skill picker (built in code). Left: one box per play style
## (Warrior, Archer, Mage). Right: that style's tree, 3 skills per row, 5 rows;
## the bottom row is open from the start, higher rows open with level (the
## level is shown at each row's left). Skills whose other needs aren't met
## (the right weapon) are greyed out. Bottom: details of the tapped skill and
## an Equip button. The game keeps running behind it.
## Set `player` before adding it; show it with open().

signal closed

const BG := Color(0.07, 0.03, 0.04, 0.96)
const PANEL := Color(0.16, 0.07, 0.08)
const PANEL_LIGHT := Color(0.24, 0.1, 0.1)
const BLOOD := Color(0.5, 0.13, 0.13)
const BONE := Color(0.88, 0.8, 0.68)
const DIM := Color(0.5, 0.4, 0.38)
const GOLD := Color(0.96, 0.76, 0.3)
const GOOD := Color(0.6, 0.85, 0.5)
const BAD := Color(0.95, 0.45, 0.4)
const SLOT_SIZE := 120
const STYLE_SIZE := 140
const ROW_LABEL_WIDTH := 64

var player: Player

var _style: StringName = &"warrior"
var _spot := Vector2i(0, 1)  # (row, col) of the tapped spot.
var _style_buttons: Dictionary = {}  # style -> Button
var _slots: Array = []  # [row][col] -> Button
var _row_labels: Array[Label] = []
var _equipped_label: Label
var _detail_name: Label
var _detail_need: Label
var _detail_text: Label
var _detail_stats: Label
var _equip_button: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP  # Taps don't fall through to the game.
	_build()
	player.loadout_changed.connect(_refresh)


## Shows the picker on the equipped skill's tree, with that skill selected.
func open() -> void:
	var equipped := SkillCatalog.find(player.equipped_skill)
	if equipped != null:
		_style = equipped.style
		_spot = Vector2i(equipped.row, equipped.col)
	visible = true
	_refresh()


func close() -> void:
	visible = false
	closed.emit()


func _build() -> void:
	var bg := Panel.new()
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	bg.add_theme_stylebox_override("panel", _box(BG, BLOOD, 0))
	add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	margin.add_child(column)

	# Header: title, close.
	var header := HBoxContainer.new()
	var title := _label("Skills", 46, BONE)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	header.add_child(title)
	var close_button := _button("X", 40)
	close_button.custom_minimum_size = Vector2(88, 88)
	close_button.pressed.connect(close)
	header.add_child(close_button)
	column.add_child(header)
	_equipped_label = _label("", 26, GOLD)
	column.add_child(_equipped_label)

	# Body: play styles on the left, the tree on the right.
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 18)
	column.add_child(body)
	var styles := VBoxContainer.new()
	styles.add_theme_constant_override("separation", 14)
	body.add_child(styles)
	var style_group := ButtonGroup.new()
	for entry in SkillCatalog.STYLES:
		var style: StringName = entry[0]
		var button := _button(entry[1], 22)
		button.custom_minimum_size = Vector2(STYLE_SIZE, STYLE_SIZE)
		button.toggle_mode = true
		button.button_group = style_group
		button.icon = UiArt.icon(style)
		_icon_on_top(button)
		button.pressed.connect(_on_style_pressed.bind(style))
		styles.add_child(button)
		_style_buttons[style] = button

	var tree := VBoxContainer.new()
	tree.add_theme_constant_override("separation", 8)
	tree.size_flags_horizontal = SIZE_EXPAND_FILL
	body.add_child(tree)
	_slots.resize(SkillCatalog.ROWS)
	_row_labels.resize(SkillCatalog.ROWS)
	var slot_group := ButtonGroup.new()
	for row in range(SkillCatalog.ROWS - 1, -1, -1):  # Top row first; row 0 at the bottom.
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 12)
		var level_label := _label("Lv %d" % SkillCatalog.ROW_LEVELS[row], 20, DIM)
		level_label.custom_minimum_size = Vector2(ROW_LABEL_WIDTH, 0)
		level_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		line.add_child(level_label)
		_row_labels[row] = level_label
		var buttons: Array[Button] = []
		for col in SkillCatalog.COLUMNS:
			var slot := _button("", 18)
			slot.custom_minimum_size = Vector2(SLOT_SIZE, SLOT_SIZE)
			slot.toggle_mode = true
			slot.button_group = slot_group
			_icon_on_top(slot)
			slot.pressed.connect(_on_spot_pressed.bind(row, col))
			line.add_child(slot)
			buttons.append(slot)
		_slots[row] = buttons
		tree.add_child(line)

	# Details of the tapped skill.
	var details := PanelContainer.new()
	details.size_flags_vertical = SIZE_EXPAND_FILL
	details.add_theme_stylebox_override("panel", _box(PANEL, BLOOD, 3, 20))
	column.add_child(details)
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 6)
	details.add_child(info)
	_detail_name = _label("", 34, BONE)
	_detail_need = _label("", 24, GOOD)
	_detail_text = _label("", 24, BONE)
	_detail_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_stats = _label("", 24, GOLD)
	for label in [_detail_name, _detail_need, _detail_text, _detail_stats]:
		info.add_child(label)
	var spacer := Control.new()
	spacer.size_flags_vertical = SIZE_EXPAND_FILL
	info.add_child(spacer)
	_equip_button = _button("Equip", 32)
	_equip_button.custom_minimum_size = Vector2(0, 84)
	_equip_button.pressed.connect(_on_equip_pressed)
	info.add_child(_equip_button)


func _refresh() -> void:
	if not visible or player == null:
		return
	var equipped := SkillCatalog.find(player.equipped_skill)
	_equipped_label.text = "Equipped: %s" % (equipped.name if equipped != null else "nothing")
	if equipped != null and not player.can_use(equipped):
		_equipped_label.text += "  (can't use it with this weapon)"
	(_style_buttons[_style] as Button).button_pressed = true

	for row in SkillCatalog.ROWS:
		var open: bool = player.level >= SkillCatalog.ROW_LEVELS[row]
		_row_labels[row].add_theme_color_override("font_color", BONE if open else DIM)
		for col in SkillCatalog.COLUMNS:
			_fill_slot(_slots[row][col], SkillCatalog.at(_style, row, col), open)
	(_slots[_spot.x][_spot.y] as Button).button_pressed = true
	_show_details()


## One grid spot: a closed row shows locks, an empty open spot is "?", a skill
## whose needs aren't met is greyed out, the equipped one is framed gold.
func _fill_slot(slot: Button, skill: SkillData, row_open: bool) -> void:
	var usable := skill != null and player.can_use(skill)
	slot.modulate = Color.WHITE if usable else Color(0.55, 0.5, 0.5)
	if not row_open:
		slot.icon = UiArt.icon(&"lock")
		slot.text = skill.name if skill != null else ""
		slot.add_theme_font_size_override("font_size", 18)
	elif skill == null:
		slot.icon = null
		slot.text = "?"
		slot.add_theme_font_size_override("font_size", 44)
	else:
		slot.icon = UiArt.icon(skill.id)
		slot.text = skill.name
		slot.add_theme_font_size_override("font_size", 18)
	var equipped := skill != null and skill.id == player.equipped_skill
	slot.add_theme_stylebox_override("normal", _box(PANEL, GOLD if equipped else BLOOD, 4 if equipped else 3))


func _show_details() -> void:
	var skill := SkillCatalog.at(_style, _spot.x, _spot.y)
	var row_level: int = SkillCatalog.ROW_LEVELS[_spot.x]
	if skill == null:
		_detail_name.text = "Unknown skill"
		_detail_need.text = "Opens at level %d" % row_level if player.level < row_level else ""
		_detail_need.add_theme_color_override("font_color", BAD)
		_detail_text.text = "A %s skill still to be discovered." % SkillCatalog.style_name(_style).to_lower()
		_detail_stats.text = ""
		_equip_button.text = "Equip"
		_equip_button.disabled = true
		return
	_detail_name.text = skill.name
	var needs: Array[String] = []
	var met := true
	if player.level < row_level:
		needs.append("level %d" % row_level)
		met = false
	if skill.weapon != SkillData.Weapon.ANY:
		needs.append(skill.weapon_text().to_lower())
		met = met and skill.weapon == player.weapon_kind()
	_detail_need.text = "Needs: " + (", ".join(needs) if not needs.is_empty() else "nothing")
	_detail_need.add_theme_color_override("font_color", GOOD if met else BAD)
	_detail_text.text = skill.description
	_detail_stats.text = "\n".join(skill.stats)
	var equipped := skill.id == player.equipped_skill
	_equip_button.text = "Equipped" if equipped else "Equip"
	_equip_button.disabled = equipped or not met


func _on_style_pressed(style: StringName) -> void:
	_style = style
	_spot = Vector2i(0, 1)
	for row in SkillCatalog.ROWS:  # Select its first skill, if it has one.
		for col in SkillCatalog.COLUMNS:
			if SkillCatalog.at(style, row, col) != null:
				_spot = Vector2i(row, col)
				break
	_refresh()


func _on_spot_pressed(row: int, col: int) -> void:
	_spot = Vector2i(row, col)
	_show_details()


func _on_equip_pressed() -> void:
	var skill := SkillCatalog.at(_style, _spot.x, _spot.y)
	if skill != null and player.can_use(skill):
		player.equip_skill(skill.id)  # Refreshes through loadout_changed.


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
	button.add_theme_color_override("font_color", BONE)
	button.add_theme_color_override("font_pressed_color", BONE)
	button.add_theme_color_override("font_hover_color", BONE)
	button.add_theme_color_override("font_disabled_color", DIM)
	button.add_theme_stylebox_override("normal", _box(PANEL, BLOOD, 3))
	button.add_theme_stylebox_override("hover", _box(PANEL_LIGHT, BLOOD, 3))
	button.add_theme_stylebox_override("pressed", _box(PANEL_LIGHT, BONE, 4))
	button.add_theme_stylebox_override("hover_pressed", _box(PANEL_LIGHT, BONE, 4))
	button.add_theme_stylebox_override("disabled", _box(Color(0.1, 0.05, 0.05), Color(0.25, 0.1, 0.1), 3))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	return button


## Icon above the text, scaled up crisp to fill the button.
func _icon_on_top(button: Button) -> void:
	button.expand_icon = true
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	button.add_theme_constant_override("icon_max_width", 72)


func _box(color: Color, border: Color, width: int, padding: int = 8) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.border_color = border
	box.set_border_width_all(width)
	box.set_corner_radius_all(6)
	box.set_content_margin_all(padding)
	return box
