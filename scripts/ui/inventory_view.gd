class_name InventoryView
extends Control
## The inventory, full screen (HUD "Inventory" button), in the Body screen's
## look. Top: the title, a Gear | Body toggle, close. Middle: a paper doll (gear
## slots, or body part slots on the Body tab) over that tab's backpack (10 x 4
## cells: items on Gear, spare limbs on Body; switching tabs puts the held
## thing back). Bottom: the item you hold or last touched.
## Drag an item to move it (Jacob: tap-to-pick-up clashed with double-tap):
## let go on a cell or a slot to put it there; on one other item they swap;
## anywhere else, or refused, it goes back. Let go on the left edge (the drop
## zone, DROP_ZONE, shown while dragging) to drop it on the ground (Jacob:
## gear and body parts; the character never picks it up again). Tap to read
## an item, double-tap to wear it or take it off. The game keeps running
## (design doc). Logic from ProjectWorldscar (ItemData, InventoryGrid, Equipment).

signal closed
## An item let go on the drop zone: it goes on the ground (Hud -> World.drop_item).
signal item_dropped(item: ItemData)

const BONE := SkillTreeView.BONE
const DIM := SkillTreeView.DIM
const GOOD := SkillTreeView.GOOD
## Stat lines on items (the classic ARPG mod blue).
const MOD_BLUE := Color(0.53, 0.6, 1.0)
const BAD := SkillTreeView.BAD
const HOT := SkillTreeView.HOT
## Layout units (the slot rects in Equipment and the backpack below them).
const LAYOUT_SIZE := Vector2(620, 845)
const GRID_ORIGIN := Vector2(10, 600)
const CELL := 60.0
const DOUBLE_TAP := 0.35  # Seconds.
## The drop zone (layout units): the strip left of the doll's slots, down to
## the backpack, and out past the left edge (anything left of x 0 counts too).
const DROP_ZONE := Rect2(-600, 0, 636, 585)
const GEAR := 0
const BODY := 1

var player: Player
var inventory: InventoryGrid
## The limb backpack (body parts only), shown on the Body tab.
var limbs: InventoryGrid
var gear: Equipment
var body: Equipment
var tab := GEAR

## The item in your hand (picked up, not yet put down), and where it came
## from: {where = "grid", pos} or {where = "slot", tab, id}.
var held: ItemData
var held_from := {}
## The item last touched (shown below when nothing is held).
var selected: ItemData

var _canvas: InventoryCanvas
var _plate_style: StyleBoxFlat
var _rule: ColorRect
var _last_target := {}
var _gear_tab: Button
var _body_tab: Button
var _name: Label
var _kind: Label
var _text: Label
var _stat_lines: Label
## The base's own lines (damage, armour / evasion / force field), white above the blue.
var _base_lines: Label
## Opens the advanced info (Jacob: tooltip simple; a little button for item
## tier, item level, prefix / suffix tiers).
var _details_button: Button
var _details: Control
var _details_text: RichTextLabel
var _stats_button: Button
var _sheet: StatsSheet
var _frame: Control
## The screen's light (UiLight) and the beetles on the frame's surface (the canvas tunes both per tab).
var light: UiLight
var beetles: Beetles
var _info: Control
var _hint: Label
var _last_key := ""
var _last_time := -9.0
var _press := {}  # Where the finger went down (a target), until it lets go.
var _drag_from := {}  # Where the dragged item came from (held_from at pick-up).
var _warning := ""  # Why the last move was refused (shown in red below).
var _dropped_note := ""  # "Dropped <name>" after a drop, until the next touch.
var _empty_slot := ""  # An empty slot tapped (named below).

static var _icons := {}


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
	# The light (Jacob: more alive, lit): a lamp over the Gear tab, the candles
	# on the Body tab (the canvas moves them), shading the frame, lighting the bones.
	light = UiLight.new()
	light.add_light(Vector2(360, 200), Color(1.0, 0.75, 0.5), 0.8, 300.0, 0.12, 40.0)
	light.add_light(Vector2(-999, -999), Color(1.0, 0.6, 0.3), 0.0, 120.0, 0.55)
	light.add_light(Vector2(-999, -999), Color(1.0, 0.6, 0.3), 0.0, 120.0, 0.55)
	light.ambient = 0.72
	add_child(light)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 12)
	add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	margin.add_child(column)

	# Top: title, Gear | Body, close.
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	column.add_child(top)
	var title := _label("Inventory", 30, BONE)
	title.add_theme_font_override("font", UiFonts.header())
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	title.size_flags_vertical = SIZE_SHRINK_CENTER
	top.add_child(title)
	var group := ButtonGroup.new()
	_gear_tab = _button("Gear", 22)
	_body_tab = _button("Body", 22)
	for b in [_gear_tab, _body_tab]:
		var button: Button = b
		button.custom_minimum_size = Vector2(110, 56)
		button.toggle_mode = true
		button.button_group = group
		top.add_child(button)
	_gear_tab.button_pressed = true
	_gear_tab.pressed.connect(set_tab.bind(GEAR))
	_body_tab.pressed.connect(set_tab.bind(BODY))
	_stats_button = _button("Stats", 22)  # The stats sheet, in place of the doll and the tooltip.
	_stats_button.custom_minimum_size = Vector2(100, 56)
	_stats_button.toggle_mode = true
	_stats_button.toggled.connect(show_stats)
	top.add_child(_stats_button)
	var filter_button := _button("Loot\n" + Loot.FILTER_NAMES[Loot.current_filter()], 16)  # The loot filter: tap to cycle.
	filter_button.custom_minimum_size = Vector2(84, 56)
	filter_button.pressed.connect(func() -> void:
		Sfx.play(&"ui_press")
		Loot.next_filter()
		filter_button.text = "Loot\n" + Loot.FILTER_NAMES[Loot.current_filter()])
	top.add_child(filter_button)
	var close_button := TextureButton.new()
	close_button.texture_normal = UiOrnaments.medallion(&"normal")
	close_button.texture_hover = UiOrnaments.medallion(&"hover")
	close_button.texture_pressed = UiOrnaments.medallion(&"pressed")
	close_button.size_flags_vertical = SIZE_SHRINK_CENTER
	close_button.pressed.connect(func() -> void:
		Sfx.play(&"ui_press")
		close())
	top.add_child(close_button)

	# The doll and the backpack, in an iron frame.
	_sheet = StatsSheet.new()
	_sheet.player = player
	_sheet.size_flags_vertical = SIZE_EXPAND_FILL
	_sheet.visible = false
	column.add_child(_sheet)
	var frame := PanelContainer.new()
	_frame = frame
	frame.add_theme_stylebox_override("panel", UiFrames.style(&"panel"))
	frame.size_flags_vertical = SIZE_EXPAND_FILL
	column.add_child(frame)
	var backdrop := ColorRect.new()  # Leather or altar stone (a shader; the canvas sets it).
	backdrop.mouse_filter = MOUSE_FILTER_IGNORE
	frame.add_child(backdrop)
	_canvas = InventoryCanvas.new()
	_canvas.view = self
	beetles = Beetles.new()  # On the stone / leather, under the slots and tools.
	frame.add_child(beetles)
	_canvas.backdrop = backdrop
	frame.add_child(_canvas)
	light.add_dust(frame, 14)
	light.shade_over(frame, 0.72)

	# The item in hand, or last touched, as an ARPG tooltip: a name plate in
	# the rarity colour, the type line, a rule, the text, a hint.
	var info := PanelContainer.new()
	_info = info
	info.add_theme_stylebox_override("panel", UiFrames.style(&"panel"))
	info.custom_minimum_size = Vector2(0, 272)  # Jacob: a fixed size (the screen moved when tapping items): fits a rare (a base line + 4 lines).
	column.add_child(info)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	info.add_child(box)
	_plate_style = StyleBoxFlat.new()
	_plate_style.set_border_width_all(2)
	_plate_style.set_corner_radius_all(3)
	_plate_style.content_margin_top = 2
	_plate_style.content_margin_bottom = 2
	_plate_style.shadow_size = 4
	_plate_style.shadow_color = Color(0, 0, 0, 0.5)
	var plate_row := HBoxContainer.new()  # The name plate, the Details button at its right.
	plate_row.add_theme_constant_override("separation", 8)
	box.add_child(plate_row)
	var plate := PanelContainer.new()
	plate.add_theme_stylebox_override("panel", _plate_style)
	plate.size_flags_horizontal = SIZE_EXPAND_FILL
	plate_row.add_child(plate)
	_details_button = _button("Details", 16)
	_details_button.custom_minimum_size = Vector2(92, 40)
	_details_button.size_flags_vertical = SIZE_SHRINK_CENTER
	_details_button.pressed.connect(_open_details)
	_details_button.visible = false
	plate_row.add_child(_details_button)
	_name = _label("", 28, BONE)
	_name.add_theme_font_override("font", UiFonts.header())
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	plate.add_child(_name)
	_kind = _label("", 20, DIM)
	_kind.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_kind)  # Empty slots only (Jacob: name and icon say what an item is).
	_base_lines = _label("", 22, BONE)
	_base_lines.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_base_lines)
	_rule = ColorRect.new()  # Between the base lines and the prefixes / suffixes (Jacob).
	_rule.custom_minimum_size = Vector2(0, 2)
	box.add_child(_rule)
	_stat_lines = _label("", 22, MOD_BLUE)  # The item's stat lines, in ARPG mod blue.
	_stat_lines.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_stat_lines)
	_text = _label("", 23, BONE)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text.size_flags_vertical = SIZE_EXPAND_FILL
	box.add_child(_text)
	_hint = _label("", 20, GOOD)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_hint)
	# Big bones round the panels (Jacob: the edges of the UI made of bones), a slow drip off the frame.
	var ornaments := Control.new()
	ornaments.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	ornaments.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(ornaments)
	for panel: Control in [frame, info, _sheet]:
		ornaments.add_child(BoneFrame.new(panel, light))
	ornaments.add_child(UiDrips.new(frame))


## Uses the player's backpack and dolls (or ones set beforehand, for tests).
func open() -> void:
	if inventory == null:
		inventory = player.inventory
		limbs = player.limbs
		gear = player.gear
		body = player.body_parts
		for source in [inventory, limbs, gear, body]:
			source.changed.connect(_refresh)
	visible = true
	_refresh()


## Puts back what you hold, then hides.
func close() -> void:
	stow()
	visible = false
	closed.emit()


## Shows the stats sheet in place of the doll, the backpack and the tooltip (or back).
func show_stats(on: bool) -> void:
	if on:
		stow()
	Sfx.play(&"ui_press")
	_sheet.visible = on
	_frame.visible = not on
	_info.visible = not on
	_stats_button.set_pressed_no_signal(on)


func set_tab(which: int) -> void:
	if is_node_ready() and _sheet.visible:
		show_stats(false)
	_empty_slot = ""
	if which != tab:
		Sfx.play(&"ui_press")
		stow()  # The held thing goes back first: each tab has its own backpack.
	tab = which
	if is_node_ready():
		_gear_tab.set_pressed_no_signal(which == GEAR)
		_body_tab.set_pressed_no_signal(which == BODY)
	_refresh()


func doll() -> Equipment:
	return body if tab == BODY else gear


## The doll that takes this item (body parts go on the body).
func doll_for(item: ItemData) -> Equipment:
	return body if item.is_body_part() else gear


## The backpack on screen: items on the Gear tab, limbs on the Body tab.
func pack() -> InventoryGrid:
	return limbs if tab == BODY else inventory


## The backpack this item belongs in.
func pack_for(item: ItemData) -> InventoryGrid:
	return limbs if item.is_body_part() else inventory


## What is at a layout point: {kind = "slot", id} on the doll, {kind = "cell",
## cell} on the backpack, {kind = "drop"} on the drop zone, or {} (nothing).
func target_at(p: Vector2) -> Dictionary:
	for s in doll().slots:
		if (s.rect as Rect2).has_point(p):
			return {kind = "slot", id = s.id}
	if p.x < 0.0 or DROP_ZONE.has_point(p):
		return {kind = "drop"}
	var cell := Vector2i(((p - GRID_ORIGIN) / CELL).floor())
	if cell.x >= 0 and cell.y >= 0 and cell.x < pack().width and cell.y < pack().height:
		return {kind = "cell", cell = cell}
	return {}


## The finger (or mouse button) goes down on a target (see `target_at`).
func press(target: Dictionary) -> void:
	_dropped_note = ""
	_press = target


## The finger moved far enough from where it went down: pick up what is
## there and drag it. Returns true if something is now held.
func begin_drag() -> bool:
	if held != null or _press.is_empty():
		return held != null
	_warning = ""
	_empty_slot = ""
	_pick_up(_press)
	_drag_from = held_from.duplicate()
	_refresh()
	return held != null


## The finger lets go over `target`. Dragging: the item goes there (or back).
## Not dragging, in the spot it went down: a tap. `now` in seconds (tests
## pass their own).
func release(target: Dictionary, now: float = Time.get_ticks_msec() / 1000.0) -> void:
	var pressed := _press
	_press = {}
	if held != null:
		_drop(target)
	elif not pressed.is_empty() and str(pressed) == str(target):
		_tap(target, now)


## A tap: press and let go in one spot (tests use it too).
func tap(target: Dictionary, now: float = Time.get_ticks_msec() / 1000.0) -> void:
	press(target)
	release(target, now)


## Drag from one target to another (tests).
func drag(from: Dictionary, to: Dictionary) -> void:
	press(from)
	if begin_drag():
		release(to)


## A tap reads what is there; a second tap on it soon after wears it or takes
## it off.
func _tap(target: Dictionary, now: float) -> void:
	var key := str(target)
	var double := key == _last_key and now - _last_time < DOUBLE_TAP
	_last_target = target
	_last_key = key
	_last_time = now
	_warning = ""
	_empty_slot = ""
	if double:
		_last_key = ""
		quick_move(target)
		return
	selected = _item_at(target)
	if selected != null:
		Sfx.play(&"ui_press")
	elif target.get("kind") == "slot":
		_show_slot(target.id)
	_refresh()


func _item_at(target: Dictionary) -> ItemData:
	if target.get("kind") == "slot":
		return doll().get_item(target.id)
	if target.get("kind") == "cell":
		var entry := pack().get_entry_at(target.cell)
		return null if entry.is_empty() else entry.item
	return null


## Lets go of the dragged item over `target`: it goes there if it can; on one
## other item they swap (the other goes where the dragged one came from, else
## the first free spot); anywhere else, or refused, it goes back.
func _drop(target: Dictionary) -> void:
	_last_target = target
	_last_key = ""  # A drop is never half a double-tap.
	if target.get("kind") == "drop":
		_drop_to_ground()
		return
	if target.get("kind") == "cell":
		_drop_in_grid(target.cell)
	elif target.get("kind") == "slot":
		_drop_in_slot(target.id)
	if held != null:
		held_from = _drag_from
		stow()
	_drag_from = {}
	_refresh()


## Let go on the drop zone: the held item leaves the inventory and goes on the
## ground by the character (World.drop_item; never picked up again). It was
## already out of its slot or backpack since it was picked up.
func _drop_to_ground() -> void:
	var item := held
	held = null
	held_from = {}
	_drag_from = {}
	selected = null
	_warning = ""
	_dropped_note = "Dropped " + item.display_name
	Sfx.play(&"gore" if item.is_body_part() else &"arrow_hit")
	if is_node_ready():
		_canvas.dropped(item)
	item_dropped.emit(item)
	_refresh()


## Double-tap: equip a backpack item (its old one goes to the backpack), or
## take a worn one off into the backpack.
func quick_move(target: Dictionary) -> void:
	_warning = ""
	if target.get("kind") == "cell":
		var entry := pack().get_entry_at(target.cell)
		if entry.is_empty():
			return
		var item: ItemData = entry.item
		var to := doll_for(item)
		var slot := to.find_slot_for(item)
		if slot.is_empty():
			_fail("Nowhere to wear that")
			return
		var bag := pack_for(item)
		var pos: Vector2i = entry.pos
		bag.remove(entry)
		var old := to.equip(slot, item)
		if old != null and not bag.add(old):
			to.equip(slot, old)
			bag.place(item, pos)
			_fail("No room in the backpack for what you wear there")
			return
		_landed(item, InventoryCanvas.item_rect(to.get_slot(slot).rect, item))
		selected = item
	elif target.get("kind") == "slot":
		var item := doll().get_item(target.id)
		if item == null:
			return
		doll().unequip(target.id)
		if not pack_for(item).add(item):
			doll().equip(target.id, item)
			_fail("The backpack is full")
			return
		_landed(item, _rect_in_bag(item))
		selected = item
	_refresh()


## Puts the held item somewhere: where it came from, else the backpack, else
## a free slot that takes it. Keeps holding it if there's no room anywhere.
func stow() -> void:
	if held == null:
		return
	_put_back()
	if held != null and pack_for(held).add(held):
		held = null
	if held != null:
		var to := doll_for(held)
		var slot := to.find_slot_for(held)
		if slot != "" and to.get_item(slot) == null:
			to.equip(slot, held)
			held = null
	if held == null:
		held_from = {}
	_refresh()


func _pick_up(target: Dictionary) -> void:
	var from := Rect2()
	if target.kind == "cell":
		var entry := pack().get_entry_at(target.cell)
		if entry.is_empty():
			selected = null
			return
		held = entry.item
		held_from = {where = "grid", pos = entry.pos}
		from = Rect2(GRID_ORIGIN + Vector2(entry.pos) * CELL, Vector2(held.size) * CELL)
		pack().remove(entry)
	else:
		held = doll().unequip(target.id)
		if held == null:
			selected = null
			_show_slot(target.id)
			return
		held_from = {where = "slot", tab = tab, id = target.id}
		from = InventoryCanvas.item_rect(doll().get_slot(target.id).rect, held)
	selected = held
	_picked(held, from)


## Puts the held item down with the tapped cell as its middle (kept inside
## the backpack). Over one item: swaps with it. Over more: refused.
func _drop_in_grid(cell: Vector2i) -> void:
	if pack_for(held) != pack():
		_fail("Body parts go in the limb backpack" if held.is_body_part() else "Only body parts go here")
		return
	var bag := pack()
	var pos := cell - (held.size - Vector2i.ONE) / 2
	pos = pos.clamp(Vector2i.ZERO, Vector2i(bag.width, bag.height) - held.size)
	var under := bag.get_overlapping(held, pos)
	if under.size() > 1:
		_fail("Too many things in the way")
		return
	var item := held
	if under.size() == 1:
		var other: Dictionary = under[0]
		bag.remove(other)
		held = other.item
		held_from = {where = "grid", pos = other.pos}
	else:
		held = null
		held_from = {}
	bag.place(item, pos)
	selected = item if held == null else held
	_landed(item, Rect2(GRID_ORIGIN + Vector2(pos) * CELL, Vector2(item.size) * CELL))


func _drop_in_slot(id: String) -> void:
	var on := doll()
	if not on.fits(id, held):
		var want: ItemData.SlotType = on.get_slot(id).type
		_fail("That slot takes: %s" % ItemData.get_slot_name(want))
		return
	var item := held
	held = on.equip(id, item)
	held_from = {where = "slot", tab = tab, id = id} if held != null else {}
	selected = item if held == null else held
	_landed(item, InventoryCanvas.item_rect(on.get_slot(id).rect, item))


## Returns the held item to where it was picked up (if that spot is still free).
func _put_back() -> void:
	if held == null or held_from.is_empty():
		return
	if held_from.where == "grid":
		if pack_for(held).place(held, held_from.pos):
			held = null
	else:
		var on: Equipment = body if held_from.tab == BODY else gear
		if on.get_item(held_from.id) == null and on.fits(held_from.id, held):
			on.equip(held_from.id, held)
			held = null
	if held == null:
		held_from = {}


func _fail(why: String) -> void:
	Sfx.play(&"ui_press")
	_warning = why
	if is_node_ready():
		var at := Rect2()
		var key := "held" if held != null else ""
		if _last_target.get("kind") == "slot":
			at = doll().get_slot(_last_target.id).rect
			if key == "":
				key = "slot:" + _last_target.id
		elif _last_target.get("kind") == "cell":
			var cell: Vector2i = _last_target.cell
			var s := held.size if held != null else Vector2i.ONE
			var pos := (cell - (s - Vector2i.ONE) / 2).clamp(Vector2i.ZERO, Vector2i(pack().width, pack().height) - s)
			at = Rect2(GRID_ORIGIN + Vector2(pos) * CELL, Vector2(s) * CELL)
		_canvas.refused(key, at)
	_refresh()


## Picked up: a sound (a wet one for flesh), and the canvas pops it up.
func _picked(item: ItemData, from: Rect2) -> void:
	Sfx.play(&"flesh_hit" if item.is_body_part() else &"ui_press")
	if is_node_ready():
		_canvas.picked(item, from)


## Put down at `at` (layout units): a thud (a clank for metal, gore for
## flesh), and the canvas squashes it and throws sparks, dust or blood.
func _landed(item: ItemData, at: Rect2) -> void:
	Sfx.play(&"gore" if item.is_body_part() else &"arrow_hit")
	if is_node_ready():
		_canvas.landed(item, at)


## Where an item sits in its backpack (layout units).
func _rect_in_bag(item: ItemData) -> Rect2:
	for entry in pack_for(item).entries:
		if entry.item == item:
			return Rect2(GRID_ORIGIN + Vector2(entry.pos) * CELL, Vector2(item.size) * CELL)
	return Rect2()


## An empty slot tapped: name it (shown by `_refresh`).
func _show_slot(id: String) -> void:
	_empty_slot = id


func _refresh() -> void:
	if not is_node_ready() or inventory == null:
		return
	_canvas.queue_redraw()
	var item := held if held != null else selected
	if item == null and _empty_slot != "" and not doll().get_slot(_empty_slot).is_empty():
		var type: ItemData.SlotType = doll().get_slot(_empty_slot).type
		_name.text = "Empty slot"
		_stat_lines.visible = false
		_base_lines.visible = false
		_details_button.visible = false
		_name.add_theme_color_override("font_color", DIM)
		_kind.text = ItemData.get_slot_name(type)
		_kind.visible = true
		_rule.visible = false
		_text.text = "Drag a %s here to wear it." % ItemData.get_slot_name(type).to_lower()
		_text.visible = true
		_hint.text = ""
	elif item == null:
		_name.text = "Body" if tab == BODY else "Gear"
		_stat_lines.visible = false
		_base_lines.visible = false
		_details_button.visible = false
		_name.add_theme_color_override("font_color", BONE)
		_kind.visible = false
		_rule.visible = false
		_text.text = "Body parts do nothing yet." if tab == BODY else ""
		_text.visible = _text.text != ""
		_hint.text = ""
	else:
		_show_item(item)
	_hint.visible = _warning != "" or _dropped_note != ""  # Only a refused move's reason (Jacob: no help text). Or "Dropped ...".
	if _warning != "":
		_hint.text = _warning
		_hint.add_theme_color_override("font_color", BAD)
	elif _dropped_note != "":
		_hint.text = _dropped_note
		_hint.add_theme_color_override("font_color", DIM)
	var tint := item.get_rarity_color() if item != null else DIM
	_plate_style.bg_color = Color(tint.darkened(0.84), 0.95)
	_plate_style.border_color = Color(tint, 0.75)
	_rule.color = Color(tint, 0.4)


func _show_item(item: ItemData) -> void:
	_name.text = item.display_name
	_name.add_theme_color_override("font_color", item.get_rarity_color())
	_kind.visible = false  # Jacob: the name and the icon say what it is.
	_details_button.visible = item.base_name != ""
	var base := PackedStringArray()
	if item.damage != Vector2.ZERO:
		base.append("Damage %d–%d" % [item.damage.x, item.damage.y])
	base.append_array(item.base_stats)
	_base_lines.text = "\n".join(base)
	_base_lines.visible = not base.is_empty()
	var lines := PackedStringArray()
	for line in item.stats:
		lines.append(line if not StatText.parse(line).is_empty() else line + " (not active yet)")
	_stat_lines.text = "\n".join(lines)
	_stat_lines.visible = not lines.is_empty()
	_rule.visible = not base.is_empty() and not lines.is_empty()
	_text.text = item.description if item.description != "" else ("" if not lines.is_empty() or not base.is_empty() else "No stats.")
	_text.visible = _text.text != ""


## An icon at 160 px with mipmaps (the SVGs import at 512 px; drawn ~60-130
## px they would shimmer, and the icon shader reads its edges in texels).
static func icon(icon_name: StringName) -> Texture2D:
	if not _icons.has(icon_name):
		var tex: Texture2D = load("res://assets/icons/game_icons/%s.svg" % icon_name)
		if tex != null:
			var img := tex.get_image()
			img.convert(Image.FORMAT_RGBA8)
			img.resize(160, 160, Image.INTERPOLATE_LANCZOS)
			img.generate_mipmaps()
			tex = ImageTexture.create_from_image(img)
		_icons[icon_name] = tex
	return _icons[icon_name]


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



## The advanced info for the item in the tooltip (Jacob: a little button that
## pops the item up with its base version, item level and the tier of each
## prefix and suffix). A tap anywhere closes it.
func _open_details() -> void:
	var item := held if held != null else selected
	if item == null:
		return
	Sfx.play(&"ui_press")
	if _details == null:
		_details = Control.new()
		_details.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		_details.mouse_filter = MOUSE_FILTER_STOP
		_details.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton and event.pressed or event is InputEventScreenTouch and event.pressed:
				Sfx.play(&"ui_press")
				_details.visible = false)
		add_child(_details)
		var dim := ColorRect.new()
		dim.color = Color(0, 0, 0, 0.6)
		dim.mouse_filter = MOUSE_FILTER_IGNORE
		dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		_details.add_child(dim)
		var panel := PanelContainer.new()
		var style := UiFrames.style(&"panel").duplicate() as StyleBox
		style.content_margin_left = 28.0
		style.content_margin_right = 28.0
		style.content_margin_top = 22.0
		style.content_margin_bottom = 22.0
		panel.add_theme_stylebox_override("panel", style)
		panel.mouse_filter = MOUSE_FILTER_IGNORE
		panel.set_anchors_preset(PRESET_CENTER)
		panel.anchor_left = 0.5
		panel.anchor_right = 0.5
		panel.anchor_top = 0.5
		panel.anchor_bottom = 0.5
		panel.offset_left = -310.0
		panel.offset_right = 310.0
		panel.grow_vertical = Control.GROW_DIRECTION_BOTH
		_details.add_child(panel)
		_details_text = RichTextLabel.new()
		_details_text.bbcode_enabled = true
		_details_text.fit_content = true
		_details_text.scroll_active = false
		_details_text.mouse_filter = MOUSE_FILTER_IGNORE
		_details_text.add_theme_font_size_override("normal_font_size", 22)
		_details_text.add_theme_font_size_override("bold_font_size", 22)
		_details_text.add_theme_font_override("bold_font", UiFonts.header())
		_details_text.add_theme_color_override("default_color", BONE)
		panel.add_child(_details_text)
	_details_text.text = _details_bbcode(item)
	_details.visible = true
	_details.move_to_front()


func _details_bbcode(item: ItemData) -> String:
	var dim := DIM.to_html(false)
	var blue := MOD_BLUE.to_html(false)
	var t := "[center][font_size=30][b][color=#%s]%s[/color][/b][/font_size]\n" % [item.get_rarity_color().to_html(false), item.display_name]
	t += "[color=#%s]%s %s[/color][/center]\n\n" % [dim, ItemData.RARITY_NAMES[item.rarity], item.base_name]
	t += "[b]Item level[/b]  %d   [color=#%s](affix tiers up to T%d)[/color]\n" % [item.item_level, dim, ItemGen.best_tier(item.item_level)]
	t += "[b]Base[/b]  version %d of %d   [color=#%s](item level %d+)[/color]\n" % [
			item.version + 1, ItemGen.VERSION_LEVELS.size(), dim, ItemGen.VERSION_LEVELS[item.version]]
	if item.defence != &"":
		t += "[b]Defence[/b]  %s\n" % ItemGen.DEFENCE_NAMES[item.defence]
	if item.damage != Vector2.ZERO:
		t += "Damage %d–%d\n" % [item.damage.x, item.damage.y]
	for line in item.base_stats:
		t += line + "\n"
	for prefix: bool in [true, false]:
		var rows := ""
		for i in mini(item.stats.size(), item.affix_info.size()):
			var info: Dictionary = item.affix_info[i]
			if info.prefix == prefix:
				var band: Vector2i = info.range
				rows += "[color=#%s]T%d[/color]   [color=#%s]%s[/color]   [color=#%s](%d–%d)[/color]\n" % [
						dim, info.tier, blue, item.stats[i], dim, band.x, band.y]
		if rows != "":
			t += "\n[b]%s[/b]\n%s" % ["Prefixes" if prefix else "Suffixes", rows]
	if item.rarity == ItemData.Rarity.UNIQUE:
		t += "\n[color=#%s]Unique: its powers aren't in yet.[/color]\n" % dim
	t += "\n[center][color=#%s]Tap anywhere to close[/color][/center]" % dim
	return t


## Debug (`-- --inventory --details`): adds a rare item level 92 chest and opens its details.
func debug_details() -> void:
	# `--unique`: a dummy unique instead (tooltip size checks).
	var item := ItemGen.unique(1, 92) if "--unique" in OS.get_cmdline_user_args() else ItemGen.make(ItemGen.line("Plated Hide"), 4, ItemData.Rarity.RARE, 92)
	if not inventory.add(item):
		inventory.entries.clear()
		inventory.add(item)
	selected = item
	_refresh()
	if not "--tooltip" in OS.get_cmdline_user_args():
		_open_details()
