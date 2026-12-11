class_name InventoryCanvas
extends Control
## Draws InventoryView's middle: the paper doll of the tab and that tab's
## backpack, in layout units (InventoryView.LAYOUT_SIZE) scaled to fit and
## centred; turns presses, drags and taps into InventoryView.press / begin_drag /
## release. Two looks (Jacob): Gear a
## classic ARPG inventory (leather, iron frames, rune circle); Body an
## operation on a temple altar (stone slab, blood, candles, a bone saw and
## other iron tools lying round).
## Layers over the canvas (Node2D, like the Body screen's): metal icons and
## flesh icons (InventoryIcon shader: bevel, shine, rust or wet flesh), an
## additive glow layer (sparks, embers, glints, pulsing slots, candle flames),
## an effects layer (dust, blood drops, shadows) and the held item on top.
## Juice: the held item pops up and follows the pointer; a put-down item
## lands with a squash and throws sparks and dust (metal) or blood (flesh);
## slots that take the held item pulse; a refused move shakes and flashes red;
## uniques smoulder with embers, rares glint now and then.

const CELL := InventoryView.CELL
const GRID_ORIGIN := InventoryView.GRID_ORIGIN
const LAYOUT_SIZE := InventoryView.LAYOUT_SIZE
const BONE := InventoryView.BONE
const GOOD := InventoryView.GOOD
const BAD := InventoryView.BAD
const ICON_SHADER := preload("res://shaders/inventory_icon.gdshader")
const BACKDROP_SHADER := preload("res://shaders/inventory_backdrop.gdshader")
## Body tab props, in layout units: [texture, centre, size, degrees], in the
## gaps the gear-only slots (amulet, rings, belt) leave empty.
const PROPS := [
	[&"candle", Vector2(62, 62), Vector2(40, 80), 0.0],
	[&"candle", Vector2(108, 82), Vector2(30, 60), 0.0],
	[&"candle", Vector2(558, 62), Vector2(40, 80), 0.0],
	[&"candle", Vector2(512, 82), Vector2(30, 60), 0.0],
	[&"bowl", Vector2(186, 92), Vector2(92, 50), 0.0],
	[&"bowl", Vector2(420, 100), Vector2(70, 38), 0.0],
	[&"scalpel", Vector2(205, 250), Vector2(150, 33), 82.0],
	[&"forceps", Vector2(415, 255), Vector2(150, 57), 96.0],
	[&"hook", Vector2(212, 445), Vector2(50, 95), -18.0],
	[&"bone_saw", Vector2(330, 455), Vector2(190, 73), -6.0],
]
## Where the candle flames burn (layout units), for the light and the flames.
## Screen pixels the finger must move before a press becomes a drag.
const DRAG_START := 12.0
const FLAMES := [Vector2(62, 37), Vector2(108, 63), Vector2(558, 37), Vector2(512, 63)]

var view: InventoryView
var backdrop: ColorRect

const NO_POINTER := Vector2(-99999, -99999)
var _pointer := NO_POINTER  # Layout units (may be left of 0: the drop zone).
var _down := false  # The finger / left button is down.
var _down_at := Vector2.ZERO  # Where it went down (screen pixels).
var _dragging := false
var _time := 0.0
var _picked_at := -9.0
var _landed := {}  # ItemData -> time it landed.
var _shake_key := ""
var _shake_at := -9.0
var _flash_rect := Rect2()
var _flash_at := -9.0
var _particles: Array[Dictionary] = []
var _stains: Array[Dictionary] = []
var _ember_clock := 0.0
var _icons := {0: [], 1: []}  # Shader mode -> [[texture, rect, tint, mirror]].
var _layers := {}


func _ready() -> void:
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	clip_contents = true
	backdrop.material = ShaderMaterial.new()
	(backdrop.material as ShaderMaterial).shader = BACKDROP_SHADER
	for layer_name: StringName in [&"metal", &"flesh", &"glow", &"fx", &"held"]:
		var layer := Layer.new()
		layer.paint = Callable(self, "_paint_" + layer_name)
		layer.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		if layer_name in [&"metal", &"flesh", &"held"]:
			var m := ShaderMaterial.new()
			m.shader = ICON_SHADER
			m.set_shader_parameter("mode", 1 if layer_name == &"flesh" else 0)
			layer.material = m
		elif layer_name == &"glow":
			var add := CanvasItemMaterial.new()
			add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
			layer.material = add
		add_child(layer)
		_layers[layer_name] = layer


func _scale() -> float:
	return minf(size.x / LAYOUT_SIZE.x, size.y / LAYOUT_SIZE.y)


func _origin() -> Vector2:
	return (size - LAYOUT_SIZE * _scale()) * 0.5


func to_layout(p: Vector2) -> Vector2:
	return (p - _origin()) / _scale()


func _body() -> bool:
	return view.tab == InventoryView.BODY


## The item rect inside a slot: its own cells, centred.
static func item_rect(slot_rect: Rect2, item: ItemData) -> Rect2:
	var s := Vector2(item.size) * CELL
	return Rect2(slot_rect.get_center() - s * 0.5, s)


func _gui_input(event: InputEvent) -> void:
	if view.inventory == null:
		return
	if event is InputEventMouseMotion:
		_pointer = to_layout(event.position)
		# Pressed and moved far enough: a drag (picks the item up).
		if _down and not _dragging and event.position.distance_to(_down_at) > DRAG_START:
			_dragging = view.begin_drag()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_pointer = to_layout(event.position)
		if event.pressed:
			_down = true
			_dragging = false
			_down_at = event.position
			view.press(view.target_at(_pointer))
		elif _down:
			_down = false
			_dragging = false
			view.release(view.target_at(_pointer))
		accept_event()


# --- Events from the view ---------------------------------------------------

func picked(item: ItemData, from: Rect2) -> void:
	_picked_at = _time
	if item.is_body_part():
		_blood(from, 6)


func landed(item: ItemData, at: Rect2) -> void:
	_landed[item] = _time
	if item.is_body_part():
		_blood(at, 20)
	else:
		_sparks(at, 18)
		_dust(at)


## Let go on the drop zone: it falls out of the inventory (blood for flesh, dust
## and sparks for gear) where it was let go.
func dropped(item: ItemData) -> void:
	var s := Vector2(item.size) * CELL
	var at := Rect2(_pointer - s * 0.5, s)
	if item.is_body_part():
		_blood(at, 14)
	else:
		_sparks(at, 10)
		_dust(at)


func refused(key: String, at: Rect2) -> void:
	_shake_key = key
	_shake_at = _time
	_flash_rect = at
	_flash_at = _time


# --- Frame ------------------------------------------------------------------

func _process(delta: float) -> void:
	if not is_visible_in_tree() or view == null or view.inventory == null:
		return
	_time += delta
	_step_particles(delta)
	_ember_clock += delta
	if _ember_clock > 0.22:
		_ember_clock = 0.0
		for pair in _visible_items():
			if (pair[0] as ItemData).rarity == ItemData.Rarity.UNIQUE:
				_ember(pair[1])
	_update_backdrop()
	_update_light()
	var s := _scale()
	for layer: Layer in _layers.values():
		layer.position = _origin()
		layer.scale = Vector2(s, s)
	if view.held != null:
		(_layers[&"held"].material as ShaderMaterial).set_shader_parameter("mode", 1 if view.held.is_body_part() else 0)
	queue_redraw()
	for layer: Layer in _layers.values():
		layer.queue_redraw()


func _update_backdrop() -> void:
	var m := backdrop.material as ShaderMaterial
	var s := _scale()
	var o := _origin()
	var doll := Rect2(20, 10, 580, 545) if not _body() else Rect2(30, 0, 560, 578)
	var grid := Rect2(GRID_ORIGIN, Vector2(view.pack().width, view.pack().height) * CELL).grow(10)
	m.set_shader_parameter("mode", 1 if _body() else 0)
	m.set_shader_parameter("size", backdrop.size)
	m.set_shader_parameter("unit", s)
	m.set_shader_parameter("doll_rect", Vector4(o.x + doll.position.x * s, o.y + doll.position.y * s, doll.size.x * s, doll.size.y * s))
	m.set_shader_parameter("grid_rect", Vector4(o.x + grid.position.x * s, o.y + grid.position.y * s, grid.size.x * s, grid.size.y * s))
	var far := Vector2(-9999, -9999)
	m.set_shader_parameter("candle_a", o + (FLAMES[0] + FLAMES[1]) * 0.5 * s if _body() else far)
	m.set_shader_parameter("candle_b", o + (FLAMES[2] + FLAMES[3]) * 0.5 * s if _body() else far)


## The screen's light per tab: the lamp drifting over the Gear tab, or the two
## pairs of candles on the Body tab (the bones and the shade follow them); more
## beetles on the altar.
func _update_light() -> void:
	var light := view.light
	if light == null:
		return
	var to_light := light.get_global_transform().affine_inverse() * get_global_transform()
	var s := _scale()
	var o := _origin()
	light.lights[0].pos = to_light * (size * Vector2(0.5, 0.18))
	light.lights[0].energy = 0.0 if _body() else 0.8
	for i in 2:
		var flame: Vector2 = (FLAMES[i * 2] + FLAMES[i * 2 + 1]) * 0.5
		light.lights[i + 1].pos = to_light * (o + flame * s)
		light.lights[i + 1].energy = 0.9 if _body() else 0.0
	view.beetles.max_count = 3 if _body() else 1


## [item, layout rect] for everything on screen (doll and backpack).
func _visible_items() -> Array:
	var out := []
	var on := view.doll()
	for s in on.slots:
		var item := on.get_item(s.id)
		if item != null:
			out.append([item, item_rect(s.rect, item)])
	for entry in view.pack().entries:
		var item: ItemData = entry.item
		out.append([item, Rect2(GRID_ORIGIN + Vector2(entry.pos) * CELL, Vector2(item.size) * CELL)])
	return out


# --- Drawing ----------------------------------------------------------------

func _draw() -> void:
	if view == null or view.inventory == null:
		return
	_icons = {0: [], 1: []}
	draw_set_transform(_origin(), 0.0, Vector2.ONE * _scale())
	if _body():
		_draw_props()
		for st in _stains:
			var k: float = 1.0 - clampf((_time - st.at) / 6.0, 0.0, 1.0)
			draw_circle(st.p, st.r, Color(0.42, 0.03, 0.04, 0.9 * k))
	var on := view.doll()
	for s in on.slots:
		_draw_slot(s, on.get_item(s.id))
	_draw_grid()


func _draw_props() -> void:
	for prop in PROPS:
		var tex := _prop_texture(prop[0])
		var centre: Vector2 = prop[1]
		var s: Vector2 = prop[2]
		draw_set_transform(_origin() + centre * _scale(), deg_to_rad(prop[3]), Vector2.ONE * _scale())
		draw_texture_rect(tex, Rect2(-s * 0.5 + Vector2(4, 6), s), false, Color(0, 0, 0, 0.45))  # Shadow.
		draw_texture_rect(tex, Rect2(-s * 0.5, s), false)
	draw_set_transform(_origin(), 0.0, Vector2.ONE * _scale())


static func _prop_texture(prop: StringName) -> Texture2D:
	match prop:
		&"candle": return InventoryArt.candle()
		&"bowl": return InventoryArt.bowl()
		&"bone_saw": return InventoryArt.bone_saw()
		&"scalpel": return InventoryArt.scalpel()
		&"forceps": return InventoryArt.forceps()
	return InventoryArt.hook()


func _shake(key: String) -> Vector2:
	var t := _time - _shake_at
	if key != _shake_key or t > 0.32:
		return Vector2.ZERO
	return Vector2(sin(t * 70.0) * 7.0 * (1.0 - t / 0.32), 0)


func _draw_slot(s: Dictionary, item: ItemData) -> void:
	var r: Rect2 = s.rect
	r.position += _shake("slot:" + s.id)
	var fits: bool = view.held != null and view.held.slot_type == s.type
	draw_style_box(InventoryArt.slot_style(_body(), fits), r.grow(4))
	var mirror := String(s.id).ends_with("_right")
	if item != null:
		var ir := item_rect(r, item)
		_draw_item(item, ir, mirror, item == view.selected)
	else:
		_icon(ItemData.SLOT_ICONS.get(s.type, &"drop"), r, Color(BONE, 0.13), mirror, 1 if _body() else 0)


func _draw_grid() -> void:
	var bag := view.pack()
	var area := Rect2(GRID_ORIGIN, Vector2(bag.width, bag.height) * CELL)
	draw_style_box(InventoryArt.slot_style(_body()), area.grow(14))
	var label := "Limbs" if _body() else "Backpack"
	var font := UiFonts.header()
	var at := Vector2(area.position.x, area.position.y - 19)
	draw_string(font, at + Vector2(1, 2), label, HORIZONTAL_ALIGNMENT_CENTER, area.size.x, 22, Color(0, 0, 0, 0.8))
	draw_string(font, at, label, HORIZONTAL_ALIGNMENT_CENTER, area.size.x, 22, Color(BONE, 0.55))
	var cell := InventoryArt.cell(_body())
	for y in bag.height:
		for x in bag.width:
			draw_texture_rect(cell, Rect2(GRID_ORIGIN + Vector2(x, y) * CELL, Vector2(CELL, CELL)), false)
	for entry in bag.entries:
		var item: ItemData = entry.item
		_draw_item(item, Rect2(GRID_ORIGIN + Vector2(entry.pos) * CELL, Vector2(item.size) * CELL), false, item == view.selected)
	# Where the held item would land (pointer over the backpack).
	if view.held != null:
		var target := view.target_at(_pointer)
		if target.get("kind") == "cell" and view.pack_for(view.held) == bag:
			var held := view.held
			var pos: Vector2i = target.cell - (held.size - Vector2i.ONE) / 2
			pos = pos.clamp(Vector2i.ZERO, Vector2i(bag.width, bag.height) - held.size)
			var ok := bag.get_overlapping(held, pos).size() <= 1
			var r := Rect2(GRID_ORIGIN + Vector2(pos) * CELL, Vector2(held.size) * CELL)
			draw_rect(r, Color(GOOD if ok else BAD, 0.16))
			draw_rect(r, Color(GOOD if ok else BAD, 0.75), false, 2.0)


## An item on its cells: a rarity-tinted backing over exactly its cells, a
## thin rarity edge (bright when selected), the icon (queued for its layer),
## squashed for a moment after it lands.
func _draw_item(item: ItemData, r: Rect2, mirror: bool, selected: bool) -> void:
	var squash := Vector2.ONE
	if _landed.has(item):
		var t: float = _time - _landed[item]
		if t < 0.4:
			var k := exp(-t * 11.0) * cos(t * 32.0) * 0.16
			squash = Vector2(1.0 + k, 1.0 - k)
		else:
			_landed.erase(item)
	var c := r.get_center()
	r = Rect2(c - r.size * squash * 0.5, r.size * squash)
	var tint := item.get_rarity_color()
	draw_rect(r.grow(-2), Color(tint.darkened(0.8), 0.5))
	draw_rect(r.grow(-2), Color(tint, 0.9 if selected else 0.35), false, 2.5 if selected else 1.2)
	_icon(item.icon, r, item.color, mirror, 1 if item.is_body_part() else 0)


## Queues an icon for its layer, kept square: bigger for long items (a sword
## in a 1x3 may stick out of its column a little, as in Diablo).
func _icon(icon_name: StringName, r: Rect2, tint: Color, mirror: bool, mode: int) -> void:
	var tex := InventoryView.icon(icon_name)
	if tex == null:
		return
	var short := minf(r.size.x, r.size.y)
	var aspect := maxf(r.size.x, r.size.y) / short
	var side := short * lerpf(0.8, 1.25, clampf((aspect - 1.0) / 2.0, 0.0, 1.0))
	var box := Rect2(r.get_center() - Vector2(side, side) * 0.5, Vector2(side, side))
	if mirror:
		box.size.x = -side  # Godot flips it in place.
	(_icons[mode] as Array).append([tex, box, tint])


func _paint_metal(layer: Layer) -> void:
	for cmd in _icons[0]:
		layer.draw_texture_rect(cmd[0], cmd[1], false, cmd[2])


func _paint_flesh(layer: Layer) -> void:
	for cmd in _icons[1]:
		layer.draw_texture_rect(cmd[0], cmd[1], false, cmd[2])


## Additive: pulsing slots for the held item, unique glow, rare glints,
## candle flames, sparks and embers.
func _paint_glow(layer: Layer) -> void:
	if view.inventory == null:
		return
	var pulse := 0.5 + 0.5 * sin(_time * 6.0)
	if view.held != null:
		for s in view.doll().slots:
			if view.held.slot_type == s.type:
				var hot := Color(0.9, 0.2, 0.15) if _body() else Color(0.95, 0.7, 0.35)
				layer.draw_rect((s.rect as Rect2).grow(-2), Color(hot, 0.08 + 0.1 * pulse))
		# The slot under the pointer that would take it lights up.
		var under := view.target_at(_pointer)
		if under.get("kind") == "slot":
			for s in view.doll().slots:
				if s.id == under.id and view.held.slot_type == s.type:
					var hot := Color(1.0, 0.3, 0.2) if _body() else Color(1.0, 0.8, 0.45)
					layer.draw_rect((s.rect as Rect2).grow(-2), Color(hot, 0.22 + 0.08 * pulse))
					layer.draw_rect((s.rect as Rect2).grow(-1), Color(hot, 0.6), false, 2.0)
	var k := 0
	for pair in _visible_items():
		var item: ItemData = pair[0]
		var r: Rect2 = pair[1]
		k += 1
		if item.rarity == ItemData.Rarity.UNIQUE:
			var glow := 0.18 + 0.1 * sin(_time * 3.0 + k)
			layer.draw_rect(r.grow(-3), Color(0.9, 0.4, 0.1, glow * 0.35))
		elif item.rarity == ItemData.Rarity.RARE:
			var phase := fmod(_time * 0.3 + k * 0.37, 1.0)
			var glint := maxf(0.0, 1.0 - absf(phase - 0.5) * 12.0)
			if glint > 0.0:
				layer.draw_rect(r.grow(-3), Color(1.0, 0.9, 0.5, glint * 0.25))
	if _body():
		for f in FLAMES:
			var flick := 0.8 + 0.2 * sin(_time * 17.0 + f.x) * sin(_time * 7.3 + f.y)
			var at: Vector2 = f + Vector2(sin(_time * 9.0 + f.x) * 0.8, 0)
			layer.draw_circle(at + Vector2(0, -2), 16.0 * flick, Color(1.0, 0.45, 0.12, 0.12))
			layer.draw_circle(at, 6.0 * flick, Color(1.0, 0.6, 0.2, 0.5))
			layer.draw_circle(at + Vector2(0, 1), 3.0, Color(1.0, 0.92, 0.7, 0.9))
	for p in _particles:
		var life: float = p.life / p.max
		if p.kind == "spark":
			layer.draw_line(p.p, p.p - (p.v as Vector2) * 0.025, Color(1.0, 0.8, 0.4, life), 3.0)
		elif p.kind == "ember":
			var a := life * (0.6 + 0.4 * sin(_time * 20.0 + p.seed))
			layer.draw_circle(p.p, p.size, Color(1.0, 0.5, 0.15, a))


## Normal blend: dust, blood drops, the held item's shadow, the refused flash,
## wax running slowly down the candles (Body tab).
func _paint_fx(layer: Layer) -> void:
	if _body():
		_paint_wax(layer)
	for p in _particles:
		var life: float = p.life / p.max
		if p.kind == "dust":
			layer.draw_circle(p.p, p.size * (1.6 - life), Color(0.45, 0.42, 0.38, 0.35 * life))
		elif p.kind == "blood":
			layer.draw_circle(p.p, p.size + 1.2, Color(0.08, 0.0, 0.0, 0.9))
			layer.draw_circle(p.p, p.size, Color(0.72, 0.06, 0.06))
			layer.draw_circle(p.p - Vector2(p.size, p.size) * 0.3, p.size * 0.35, Color(1.0, 0.6, 0.55, 0.8))
	if view.held != null:
		_paint_drop_zone(layer)
	var ft := _time - _flash_at
	if ft < 0.3:
		layer.draw_rect(_flash_rect, Color(0.9, 0.1, 0.1, 0.35 * (1.0 - ft / 0.3)))
	if view.held != null and _pointer != NO_POINTER:
		var r := _held_rect()
		layer.draw_rect(Rect2(r.position + Vector2(8, 14), r.size).grow(-4), Color(0, 0, 0, 0.35))


func _held_rect() -> Rect2:
	var held := view.held
	var t := _time - _picked_at
	var pop := 1.1 + 0.14 * exp(-t * 9.0) * cos(t * 24.0)
	var s := Vector2(held.size) * CELL * pop
	return Rect2(_pointer + _shake("held") - s * 0.5, s)


func _paint_held(layer: Layer) -> void:
	if view.held == null or _pointer == NO_POINTER:
		return
	var held := view.held
	var r := _held_rect()
	layer.draw_rect(r.grow(-2), Color(held.get_rarity_color().darkened(0.7), 0.45))
	var short := minf(r.size.x, r.size.y)
	var aspect := maxf(r.size.x, r.size.y) / short
	var side := short * lerpf(0.8, 1.25, clampf((aspect - 1.0) / 2.0, 0.0, 1.0))
	layer.draw_texture_rect(InventoryView.icon(held.icon), Rect2(r.get_center() - Vector2(side, side) * 0.5, Vector2(side, side)), false, held.color)


# --- Particles --------------------------------------------------------------

func _sparks(r: Rect2, count: int) -> void:
	for i in count:
		var from := Vector2(randf_range(r.position.x, r.end.x), r.end.y - randf() * 8.0)
		var v := Vector2(randf_range(-260, 260), randf_range(-380, -120))
		_particles.append({kind = "spark", p = from, v = v, life = randf_range(0.25, 0.5), max = 0.5, size = 1.0, seed = randf() * 9.0})


func _dust(r: Rect2) -> void:
	for side in [-1.0, 1.0]:
		for i in 4:
			var from := Vector2(r.get_center().x + side * r.size.x * 0.45, r.end.y - 4)
			var v := Vector2(side * randf_range(30, 90), randf_range(-30, -5))
			_particles.append({kind = "dust", p = from, v = v, life = 0.55, max = 0.55, size = randf_range(5, 9), seed = 0.0})


func _blood(r: Rect2, count: int) -> void:
	for i in count:
		var from := r.get_center() + Vector2(randf_range(-0.3, 0.3) * r.size.x, randf_range(-0.2, 0.3) * r.size.y)
		var v := Vector2(randf_range(-170, 170), randf_range(-320, -80))
		_particles.append({kind = "blood", p = from, v = v, life = randf_range(0.35, 0.7), max = 0.7, size = randf_range(2.6, 5.0), seed = 0.0})


func _ember(r: Rect2) -> void:
	var from := Vector2(randf_range(r.position.x + 6, r.end.x - 6), randf_range(r.get_center().y, r.end.y - 4))
	_particles.append({kind = "ember", p = from, v = Vector2(randf_range(-12, 12), randf_range(-55, -25)),
			life = randf_range(1.0, 1.8), max = 1.8, size = randf_range(1.2, 2.4), seed = randf() * 9.0})


func _step_particles(dt: float) -> void:
	var alive: Array[Dictionary] = []
	for p in _particles:
		p.life -= dt
		var gravity := 0.0
		match p.kind:
			"spark": gravity = 900.0
			"blood": gravity = 1100.0
			"dust": p.v *= 0.92
			"ember": p.v.x += sin(_time * 3.0 + p.seed) * 20.0 * dt
		p.v.y += gravity * dt
		p.p += p.v * dt
		if p.life > 0.0:
			alive.append(p)
		elif p.kind == "blood" and _body():
			_stains.append({p = p.p, r = p.size * 1.5, at = _time})
	_particles = alive
	_stains = _stains.filter(func(st: Dictionary) -> bool: return _time - st.at < 6.0)


## A canvas layer drawn by a callable (Node2D: a Control would be culled by its
## empty rect, as on the Body screen).
class Layer:
	extends Node2D
	var paint: Callable

	func _draw() -> void:
		paint.call(self)


## A bead of wax now and then runs slowly down a candle's side and sets.
func _paint_wax(layer: Layer) -> void:
	var k := 0
	for prop in PROPS:
		if prop[0] != &"candle":
			continue
		k += 1
		var centre: Vector2 = prop[1]
		var s: Vector2 = prop[2]
		var cycle := 7.0 + k * 1.7
		var t := fposmod(_time + k * 2.3, cycle) / cycle
		if t > 0.75:
			continue
		var run := t / 0.75
		var side := 1.0 if k % 2 == 0 else -1.0
		var at := centre + Vector2(side * s.x * 0.22, -s.y * 0.28 + run * s.y * 0.38)
		var fade := minf(run * 6.0, 1.0) * (1.0 - smoothstep(0.85, 1.0, run))
		layer.draw_line(centre + Vector2(side * s.x * 0.22, -s.y * 0.28), at, Color(0.8, 0.74, 0.58, 0.5 * fade), 1.6)
		layer.draw_circle(at, 2.2, Color(0.86, 0.8, 0.64, fade))
		layer.draw_circle(at - Vector2(0.6, 0.7), 0.8, Color(1.0, 0.96, 0.85, fade))


# --- Drop zone ----------------------------------------------------------------

## The drop zone on screen (layout units): from the canvas' left edge to just
## left of the slots, down to the backpack (InventoryView.DROP_ZONE).
func _drop_zone_rect() -> Rect2:
	var left := minf(to_layout(Vector2.ZERO).x, -4.0)
	var right := InventoryView.DROP_ZONE.end.x - 2.0
	return Rect2(left, 6.0, right - left, InventoryView.DROP_ZONE.end.y - 12.0)


## While an item is held: a dark red strip down the left edge, "DROP" written
## down it over falling chevrons; brighter, its edge throbbing, with the item over it.
func _paint_drop_zone(layer: Layer) -> void:
	var r := _drop_zone_rect()
	var over: bool = view.target_at(_pointer).get("kind") == "drop"
	var pulse := 0.5 + 0.5 * sin(_time * 7.0)
	layer.draw_rect(r, Color(0.16, 0.01, 0.01, 0.92 if over else 0.72))
	var edge := Color(0.85, 0.12, 0.08, (0.75 + 0.25 * pulse) if over else 0.45)
	layer.draw_line(Vector2(r.end.x, r.position.y), r.end, edge, 3.0 if over else 2.0)
	var font := UiFonts.header()
	var size := 26
	var cx := r.end.x - 17.0
	var top := r.get_center().y - 90.0
	var ink := Color(0.95, 0.75, 0.6) if over else Color(0.75, 0.45, 0.38)
	for i in 4:
		var ch := "DROP"[i]
		var w := font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		layer.draw_string(font, Vector2(cx - w * 0.5, top + i * 32.0), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, size, ink)
	for k in 3:  # Chevrons falling down.
		var y := top + 120.0 + fmod(_time * 30.0 + k * 22.0, 66.0)
		var a := ink
		a.a *= 1.0 - fmod(_time * 30.0 + k * 22.0, 66.0) / 66.0
		layer.draw_polyline(PackedVector2Array([Vector2(cx - 9, y), Vector2(cx, y + 9), Vector2(cx + 9, y)]), a, 3.0)
