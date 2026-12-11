class_name Hud
extends CanvasLayer
## 2D overlay: zone/distance at the top; at the bottom (within thumb reach) the
## menu buttons: Skills opens the skill picker, Body the passive tree;
## Inventory the backpack and paper dolls; Menu comes later.
## Main sets `player` before the HUD is ready.
## Look (asset pass, docs/systems/ui.md): the skill picker's painted parts. The
## zone on a bone name plate between iron scrolls; the bottom a riveted iron
## plate with one long bone along its top (lit by the torch); buttons of
## painted iron with Cinzel text that squish.

## Four buttons in a 2x2 grid between the globes (Jacob: the row of four ran off the
## screen; then: bigger, the globes pushed out to make room).
const BUTTON_SIZE := Vector2(190, 58)
## The globes are drawn at this scale (GlobeArt.SIZE 248 -> ~230 px), in the
## bottom corners on the ends of the slim bar, rising above it (Jacob's sketch),
## pushed out so about a third of each is off the side and a little off the bottom.
const GLOBE_SCALE := 0.93
const GLOBE_OFF := 0.33  ## Fraction of the globe off the side of the screen.
const GLOBE_DROP := 30.0  ## Pixels of it below the bottom.
## The Life Flask's top left: x from the left, y from the bottom.
const FLASK_AT := Vector2(28.0, -288.0)
## Red screen edges pulsing with the heartbeat at low life.
const LOW_LIFE_SHADER := "shader_type canvas_item;
uniform float strength = 0.0;
void fragment() {
	vec2 p = UV - 0.5;
	float d = length(p * vec2(1.0, 1.25));
	float edge = smoothstep(0.32, 0.7, d);
	COLOR = vec4(0.45, 0.0, 0.02, edge * strength);
}"

var act: int = 1
var area_level: int = 1
var zone: int = 1
var player: Player

var _picker: SkillPicker
var _skill_notes := 0  # Skill level notes on screen (they stack).
var _skill_note_labels := {}  # Skill -> its note while it's up.
var _body: BodyTreeView
## An item dropped from the inventory (World.drop_item puts it on the ground).
signal item_dropped(item: ItemData)

var _inventory: InventoryView
var _life_globe: HudGlobe
var _mana_globe: HudGlobe
var _flask: HudFlask
var _low_life: ColorRect
var _deco: Control  # The ornaments over the bottom plate.
var _bar_bone: NinePatchRect  # The long bone along the bar's top.
var _xp_bar: XpBar
var _death: Control  # "You died": fades in while the character is down.
var _death_fade := 0.0
## Test timer (Jacob: how long it takes to get somewhere): real time since
## launch, and since the run last started (death restarts at zone 1).
var _timer: Label
var _run_start_ms := 0
var _time_log: TimeLog
var _zone_start_ms := 0
var _act_start_ms := 0

@onready var _zone_label: Label = $TopBar/ZoneLabel
@onready var _bottom: PanelContainer = $BottomPanel
@onready var _buttons: GridContainer = $BottomPanel/Buttons


func _ready() -> void:
	_add_low_life()
	_dress_top()
	_dress_bottom()
	_add_globes()
	_add_xp_bar()
	_add_death_screen()
	_add_timer()
	if OS.is_debug_build() and "--flaskdemo" in OS.get_cmdline_user_args():
		_flask_demo.call_deferred()
	if "--timelog" in OS.get_cmdline_user_args():
		_debug_time_log.call_deferred()
	player.leveled_up.connect(_show_level)
	player.skill_leveled.connect(_show_skill_level)
	var skills := _menu_button("Skills")
	skills.pressed.connect(open_skills)
	var body := _menu_button("Body")
	body.pressed.connect(open_body)
	var inventory := _menu_button("Inventory")
	inventory.pressed.connect(open_inventory)
	_menu_button("Menu").disabled = true  # Not built yet.
	_add_settings()  # Before the full screens, so they cover the cog.
	_picker = SkillPicker.new()
	_picker.player = player
	_picker.visible = false
	add_child(_picker)  # After the panels, so it covers them.
	_body = BodyTreeView.new()
	_body.player = player
	add_child(_body)
	_inventory = InventoryView.new()
	_inventory.player = player
	_inventory.item_dropped.connect(item_dropped.emit)
	add_child(_inventory)
	# Debug: open the picker at start with `-- --skills` (for render checks).
	if OS.is_debug_build() and "--skills" in OS.get_cmdline_user_args():
		open_skills.call_deferred()
		if "--skillsint" in OS.get_cmdline_user_args():  # On the INT tab (Echo Rune).
			(func() -> void:
				_picker._on_style_pressed(&"int")
				for arg in OS.get_cmdline_user_args():  # And a skill's tree open (`--opentree=life_flask`).
					if arg == "--runetree" or arg.begins_with("--opentree="):
						_picker._tree_view.open(SkillCatalog.find(&"echo_rune" if arg == "--runetree" else StringName(arg.trim_prefix("--opentree="))))).call_deferred()
	if OS.is_debug_build() and "--body" in OS.get_cmdline_user_args():
		open_body.call_deferred()  # Debug: open the passive tree at start.
	if OS.is_debug_build() and "--inventory" in OS.get_cmdline_user_args():
		open_inventory.call_deferred()  # Debug: open the inventory at start.
		if "--inventorybody" in OS.get_cmdline_user_args():
			_inventory.set_tab.call_deferred(InventoryView.BODY)  # On the Body tab.
		if "--details" in OS.get_cmdline_user_args():
			_inventory.debug_details.call_deferred()  # A rare's details popup.
	if OS.is_debug_build() and "--hurt" in OS.get_cmdline_user_args():
		var timer := Timer.new()  # Debug: take a hit and spend mana every 0.7 s (globe checks).
		timer.wait_time = 0.7
		timer.autostart = true
		timer.timeout.connect(func() -> void:
			player.take_damage(9.0)
			player.spend_mana(5.0))
		add_child(timer)
	if OS.is_debug_build() and "--stats" in OS.get_cmdline_user_args():
		open_inventory.call_deferred()  # Debug: open the stats sheet at start.
		_inventory.show_stats.call_deferred(true)


func _process(delta: float) -> void:
	if player == null:
		return
	var max_life := maxf(player.stats.total(&"max_life"), 1.0)
	var low := clampf(1.0 - player.life / max_life / 0.3, 0.0, 1.0)
	var beat := Heartbeat.pulse()
	(_low_life.material as ShaderMaterial).set_shader_parameter(&"strength", low * (0.35 + 0.5 * beat))
	_update_torch()
	_update_timer()
	_death_fade = move_toward(_death_fade, 1.0 if player.dead else 0.0, delta * (0.8 if player.dead else 2.0))
	_death.visible = _death_fade > 0.0
	_death.modulate.a = _death_fade


## The light over the bottom of the screen (Jacob: the UI lit, so it feels alive): a
## warm torch that drifts slowly side to side and flickers. The globes' frames and
## hanging pieces are lit by it (HudGlobe.torch); the plate and buttons flicker with it.
func _update_torch() -> void:
	var t := Time.get_ticks_msec() * 0.001
	var flicker := 0.07 * sin(t * 7.3) + 0.05 * sin(t * 13.1 + 1.0) + 0.035 * sin(t * 23.7 + 2.0)
	if fposmod(t, 6.7) < 0.09:
		flicker -= 0.2  # Now and then it gutters.
	var screen := get_viewport().get_visible_rect().size
	HudGlobe.torch = Vector3(screen.x * (0.5 + 0.3 * sin(t * 0.13) + 0.08 * sin(t * 0.41)), screen.y - 260.0, 240.0)
	HudGlobe.torch_energy = 0.6 + flicker
	var k := 0.93 + flicker * 0.5
	var warm := Color(k * 1.04, k * 0.97, k * 0.9)
	_bottom.modulate = warm
	_deco.modulate = warm
	var mat := _bar_bone.material as ShaderMaterial
	mat.set_shader_parameter(&"light_count", 1)
	mat.set_shader_parameter(&"lights", [Vector4(HudGlobe.torch.x, HudGlobe.torch.y, HudGlobe.torch.z, HudGlobe.torch_energy)])
	mat.set_shader_parameter(&"light_colors", [Vector3(1.0, 0.62, 0.32)])
	mat.set_shader_parameter(&"light_reach", 300.0)


## Life globe bottom left, mana globe bottom right, rising over the plate.
func _add_globes() -> void:
	var layer := Control.new()
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(layer)
	var shown := GlobeArt.SIZE * GLOBE_SCALE
	for kind in [HudGlobe.Kind.LIFE, HudGlobe.Kind.MANA]:
		var globe := HudGlobe.new()
		globe.kind = kind
		globe.player = player
		globe.scale = Vector2(GLOBE_SCALE, GLOBE_SCALE)
		var right: bool = kind == HudGlobe.Kind.MANA
		globe.anchor_left = 1.0 if right else 0.0
		globe.anchor_right = globe.anchor_left
		globe.anchor_top = 1.0
		globe.anchor_bottom = 1.0
		globe.offset_left = -shown * (1.0 - GLOBE_OFF) if right else -shown * GLOBE_OFF
		globe.offset_top = -shown + GLOBE_DROP
		globe.offset_right = globe.offset_left + GlobeArt.SIZE
		globe.offset_bottom = globe.offset_top + GlobeArt.SIZE
		layer.add_child(globe)
		if right:
			_mana_globe = globe
		else:
			_life_globe = globe
	# The Life Flask stands on the life globe's rim (shown while it's equipped).
	_flask = HudFlask.new()
	_flask.player = player
	_flask.life_globe = _life_globe
	_flask.mana_globe = _mana_globe
	_flask.position = Vector2(FLASK_AT.x, layer.get_viewport_rect().size.y + FLASK_AT.y)
	layer.add_child(_flask)


func _add_low_life() -> void:
	_low_life = ColorRect.new()
	_low_life.set_anchors_preset(Control.PRESET_FULL_RECT)
	_low_life.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = LOW_LIFE_SHADER
	_low_life.material = mat
	add_child(_low_life)
	move_child(_low_life, 0)  # Under the bars.


## A new zone (World): act and zone from the run's zone number.
func set_zone(number: int) -> void:
	var az := Progression.act_and_zone(number)
	_zone_start_ms = Time.get_ticks_msec()  # The time log.
	if az.y == 1:
		_act_start_ms = _zone_start_ms
	area_level = Progression.area_level(number)
	act = az.x
	zone = az.y


## The zone line: act, zone, area level and how far through the zone (Jacob:
## see when the next zone comes; the run's total distance is in World.distance).
func set_distance(meters: float, zone_length: float) -> void:
	_zone_label.text = "Act %d · Zone %d · Lv %d   %d / %d m" % [act, zone, area_level, int(meters), int(zone_length)]


func open_skills() -> void:
	Sfx.play(&"ui_press")
	_picker.open()


func open_body() -> void:
	Sfx.play(&"ui_press")
	_body.open()


func open_inventory() -> void:
	Sfx.play(&"ui_press")
	_inventory.open()


## The zone line: a bone name plate between two iron scrolls, on a soft shade.
func _dress_top() -> void:
	var bar := $TopBar as PanelContainer
	var shade := StyleBoxFlat.new()  # Darkens the world behind it a little, fading down.
	shade.bg_color = Color(0.02, 0.01, 0.01, 0.55)
	shade.shadow_color = Color(0.02, 0.01, 0.01, 0.35)
	shade.shadow_size = 14
	bar.add_theme_stylebox_override("panel", shade)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 0)
	bar.remove_child(_zone_label)
	bar.add_child(row)
	row.add_child(_sprite(UiOrnaments.scroll(false)))
	_zone_label.add_theme_font_override("font", UiFonts.header())
	_zone_label.add_theme_font_size_override("font_size", 26)
	_zone_label.add_theme_color_override("font_color", SkillPicker.PLAQUE_TEXT)
	_zone_label.add_theme_stylebox_override("normal", UiFrames.style(&"label"))
	_zone_label.custom_minimum_size = Vector2(340, 0)
	_zone_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_zone_label)
	row.add_child(_sprite(UiOrnaments.scroll(true)))


## The bottom (Jacob's sketch: a slim bar, more world in view): riveted iron, a thin
## rune trim along the top, a skull in the middle; the globes sit on its ends.
func _dress_bottom() -> void:
	var plate := UiFrames.style(&"panel").duplicate() as StyleBox
	plate.content_margin_top = 24.0  # Under the bone along the top.
	plate.content_margin_bottom = 8.0
	_bottom.add_theme_stylebox_override("panel", plate)
	var top := _bottom.anchor_top
	var deco := Control.new()  # Ornaments over the plate (never catch taps).
	_deco = deco
	deco.set_anchors_preset(Control.PRESET_FULL_RECT)
	deco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(deco)
	# One long bone along the top edge (Jacob: bones, not the horned skull or
	# the rune trim), lit by the torch; the globes cover its ends.
	var art := BoneArt.long_bone()
	_bar_bone = NinePatchRect.new()
	_bar_bone.texture = art[0]
	_bar_bone.material = ShaderMaterial.new()
	(_bar_bone.material as ShaderMaterial).shader = preload("res://shaders/ui_lit.gdshader")
	(_bar_bone.material as ShaderMaterial).set_shader_parameter(&"normals", art[1])
	_bar_bone.patch_margin_left = int(BoneArt.LONG_END * BoneArt.RES_SCALE)
	_bar_bone.patch_margin_right = _bar_bone.patch_margin_left
	_bar_bone.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_bar_bone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var width := get_viewport().get_visible_rect().size.x
	_bar_bone.anchor_top = top
	_bar_bone.anchor_bottom = top
	_bar_bone.offset_left = 60.0
	_bar_bone.offset_top = 6.0 - BoneArt.LONG_SIZE.y * 0.5
	_bar_bone.size = Vector2(width - 120.0, BoneArt.LONG_SIZE.y) * BoneArt.RES_SCALE
	_bar_bone.scale = Vector2.ONE / BoneArt.RES_SCALE
	deco.add_child(_bar_bone)


func _menu_button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = BUTTON_SIZE
	button.add_theme_font_override("font", UiFonts.header())
	button.add_theme_font_size_override("font_size", 24)
	for state in ["font_color", "font_pressed_color", "font_hover_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(state, SkillPicker.BONE)
	button.add_theme_color_override("font_disabled_color", SkillPicker.DIM)
	button.add_theme_stylebox_override("normal", _slim(&"button"))
	button.add_theme_stylebox_override("hover", _slim(&"button_hover"))
	button.add_theme_stylebox_override("pressed", _slim(&"button_pressed"))
	button.add_theme_stylebox_override("hover_pressed", _slim(&"button_pressed"))
	button.add_theme_stylebox_override("disabled", _slim(&"button_disabled"))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	# Squish on press, swell a little on hover (as in the picker).
	button.resized.connect(func() -> void: button.pivot_offset = button.size * 0.5)
	button.mouse_entered.connect(func() -> void:
		if not button.disabled:
			_pop(button, 1.04))
	button.mouse_exited.connect(func() -> void: _pop(button, 1.0))
	button.button_down.connect(func() -> void: _pop(button, 0.93, 0.06))
	button.button_up.connect(func() -> void: _pop(button, 1.04 if button.is_hovered() else 1.0))
	_buttons.add_child(button)
	return button


func _sprite(texture: Texture2D) -> TextureRect:
	var sprite := TextureRect.new()
	sprite.texture = texture
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	sprite.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sprite.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return sprite


## Puts `piece` on `layer`, centred at `anchor` (0..1 of the screen) plus `offset` pixels.
func _pin(layer: Control, piece: Control, anchor: Vector2, offset: Vector2) -> void:
	layer.add_child(piece)
	var half := piece.get_combined_minimum_size() * 0.5
	piece.anchor_left = anchor.x
	piece.anchor_right = anchor.x
	piece.anchor_top = anchor.y
	piece.anchor_bottom = anchor.y
	piece.offset_left = offset.x - half.x
	piece.offset_right = offset.x + half.x
	piece.offset_top = offset.y - half.y
	piece.offset_bottom = offset.y + half.y


func _pop(control: Control, to: float, time: float = 0.14) -> void:
	var old: Tween = control.get_meta(&"pop") if control.has_meta(&"pop") else null
	if old != null and old.is_valid():
		old.kill()
	control.pivot_offset = control.size * 0.5
	var tween := control.create_tween()
	tween.tween_property(control, "scale", Vector2(to, to), time).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	control.set_meta(&"pop", tween)


## A button plate with thin padding, so the 2x2 grid fits the slim bar.
func _slim(kind: StringName) -> StyleBox:
	var box := UiFrames.style(kind).duplicate() as StyleBox
	box.content_margin_top = 4.0
	box.content_margin_bottom = 4.0
	box.content_margin_left = 6.0
	box.content_margin_right = 6.0
	return box


## The XP bar: between the globes, just over the bar's bone.
func _add_xp_bar() -> void:
	_xp_bar = XpBar.new()
	_xp_bar.player = player
	_xp_bar.anchor_top = _bottom.anchor_top
	_xp_bar.anchor_bottom = _bottom.anchor_top
	_xp_bar.anchor_left = 0.5
	_xp_bar.anchor_right = 0.5
	_xp_bar.offset_left = -185.0
	_xp_bar.offset_right = 185.0
	_xp_bar.offset_top = -24.0
	_xp_bar.offset_bottom = -24.0 + XpBar.HEIGHT
	add_child(_xp_bar)


## A level: "Level N" rises in the middle of the screen, swells and fades.
## A skill levelled (Jacob, 2026-12-11): a smaller note than the character's
## banner, lower down; several at once stack. "+1 point" is for its own tree.
func _show_skill_level(skill: StringName, new_level: int) -> void:
	var data := SkillCatalog.find(skill)
	if data == null:
		return
	if is_instance_valid(_skill_note_labels.get(skill)):  # Its note is still up: just raise the number.
		(_skill_note_labels[skill] as Label).text = "%s  Level %d" % [data.name, new_level]
		return
	var label := Label.new()
	_skill_note_labels[skill] = label
	label.text = "%s  Level %d" % [data.name, new_level]
	label.add_theme_font_override("font", UiFonts.header())
	label.add_theme_font_size_override("font_size", 30)
	label.add_theme_color_override("font_color", Color(0.96, 0.76, 0.3))
	label.add_theme_color_override("font_outline_color", Color(0.1, 0.02, 0.0))
	label.add_theme_constant_override("outline_size", 10)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	label.offset_left = -300
	label.offset_right = 300
	label.offset_top = 500 + 64 * _skill_notes
	label.offset_bottom = label.offset_top + 40
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gift := Label.new()
	gift.text = "+1 point in its tree each level"
	gift.add_theme_font_override("font", UiFonts.header())
	gift.add_theme_font_size_override("font_size", 18)
	gift.add_theme_color_override("font_color", Color(0.9, 0.85, 0.72))
	gift.add_theme_color_override("font_outline_color", Color(0.08, 0.02, 0.0))
	gift.add_theme_constant_override("outline_size", 6)
	gift.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gift.position = Vector2(0, 36)
	gift.size = Vector2(600, 24)
	label.add_child(gift)
	label.modulate.a = 0.0
	add_child(label)
	_skill_notes += 1
	var tween := label.create_tween()
	tween.tween_property(label, "modulate:a", 1.0, 0.2)
	tween.parallel().tween_property(label, "position:y", label.position.y - 24.0, 1.8)
	tween.tween_interval(0.6)
	tween.tween_property(label, "modulate:a", 0.0, 0.6)
	tween.tween_callback(func() -> void:
		_skill_notes -= 1
		label.queue_free())


func _show_level(new_level: int) -> void:
	var label := Label.new()
	label.text = "Level %d" % new_level
	label.add_theme_font_override("font", UiFonts.header())
	label.add_theme_font_size_override("font_size", 52)
	label.add_theme_color_override("font_color", Color(1.0, 0.82, 0.5))
	label.add_theme_color_override("font_outline_color", Color(0.12, 0.02, 0.0))
	label.add_theme_constant_override("outline_size", 14)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	label.offset_left = -300
	label.offset_right = 300
	label.offset_top = 360
	label.offset_bottom = 430
	label.pivot_offset = Vector2(300, 35)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# What the level gave (Jacob: active skill point on even levels, support on odd).
	var gift := Label.new()
	gift.text = "+1 passive point   +1 %s" % ("skill point" if new_level % 2 == 0 else "support point")
	gift.add_theme_font_override("font", UiFonts.header())
	gift.add_theme_font_size_override("font_size", 24)
	gift.add_theme_color_override("font_color", Color(0.9, 0.85, 0.72))
	gift.add_theme_color_override("font_outline_color", Color(0.08, 0.02, 0.0))
	gift.add_theme_constant_override("outline_size", 8)
	gift.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gift.position = Vector2(0, 66)
	gift.size = Vector2(600, 34)
	label.add_child(gift)
	label.scale = Vector2(0.6, 0.6)
	label.modulate.a = 0.0
	add_child(label)
	var tween := label.create_tween()
	tween.set_parallel()
	tween.tween_property(label, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "modulate:a", 1.0, 0.15)
	tween.tween_property(label, "position:y", label.position.y - 40.0, 2.0)
	tween.chain().tween_interval(0.9)
	tween.chain().tween_property(label, "modulate:a", 0.0, 0.7)
	tween.chain().tween_callback(label.queue_free)


## "You died" over a dark red screen (shown while the character is down).
func _add_death_screen() -> void:
	_death = ColorRect.new()
	(_death as ColorRect).color = Color(0.12, 0.0, 0.0, 0.78)
	_death.set_anchors_preset(Control.PRESET_FULL_RECT)
	_death.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_death.visible = false
	add_child(_death)
	var label := Label.new()
	label.text = "You died"
	label.add_theme_font_override("font", UiFonts.header())
	label.add_theme_font_size_override("font_size", 64)
	label.add_theme_color_override("font_color", Color(0.85, 0.15, 0.12))
	label.add_theme_color_override("font_outline_color", Color(0.05, 0.0, 0.0))
	label.add_theme_constant_override("outline_size", 16)
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_death.add_child(label)


## Settings (Jacob: a small cog in the top right corner): sound, graphics and
## the battery saver in a panel that drops down under it (SettingsPanel).
## Debug: `-- --settings` opens it at start.
func _add_settings() -> void:
	var panel := SettingsPanel.new()
	var cog := TextureButton.new()
	cog.texture_normal = InventoryView.icon(&"clockwork")
	cog.ignore_texture_size = true
	cog.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	cog.anchor_left = 1.0
	cog.anchor_right = 1.0
	cog.offset_left = -62.0
	cog.offset_right = -12.0
	cog.offset_top = 12.0
	cog.offset_bottom = 62.0
	cog.modulate = Color(SkillPicker.BONE, 0.8)
	cog.pivot_offset = Vector2(25, 25)
	cog.pressed.connect(func() -> void:
		panel.toggle()
		var spin := cog.create_tween()  # A quarter turn on each tap.
		spin.tween_property(cog, "rotation", cog.rotation + PI * 0.5, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT))
	add_child(cog)
	add_child(panel)
	move_child(cog, -1)  # Over the panel's tap catcher, so it closes it too.
	if OS.is_debug_build() and "--settings" in OS.get_cmdline_user_args():
		panel.open.call_deferred()


## The test timer, top left under the zone bar: total time, then this run's.
func _add_timer() -> void:
	_timer = Label.new()
	_timer.add_theme_font_override("font", UiFonts.header())
	_timer.add_theme_font_size_override("font_size", 20)
	_timer.add_theme_color_override("font_color", Color(SkillPicker.BONE, 0.85))
	_timer.add_theme_color_override("font_outline_color", Color(0.03, 0.01, 0.0))
	_timer.add_theme_constant_override("outline_size", 6)
	_timer.position = Vector2(14, 78)
	_timer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_timer)
	move_child(_timer, 0)  # Under the full screens.
	_time_log = TimeLog.new()
	_time_log.position = Vector2(12, 134)
	add_child(_time_log)
	move_child(_time_log, 1)
	player.died.connect(func() -> void: _time_log.died(act, zone, _run_ms()))
	player.died.connect(func() -> void: _run_start_ms = -1)  # The run restarts when the character is back up.


func _update_timer() -> void:
	var now := Time.get_ticks_msec()
	if _run_start_ms < 0 and not player.dead:
		_run_start_ms = now
	var run := _run_ms()
	_timer.text = "%s\nrun %s" % [clock(now), clock(run)]


static func clock(ms: int) -> String:
	var s := ms / 1000
	if s >= 3600:
		return "%d:%02d:%02d" % [s / 3600, s / 60 % 60, s % 60]
	return "%d:%02d" % [s / 60, s % 60]


func _run_ms() -> int:
	return 0 if _run_start_ms < 0 else Time.get_ticks_msec() - _run_start_ms


## World finished zone `number` (of the run): log it, and the act if it was the act's last.
func zone_finished(number: int) -> void:
	var now := Time.get_ticks_msec()
	var az := Progression.act_and_zone(number)
	_time_log.zone_done(az.x, az.y, now - _zone_start_ms, _run_ms())
	if az.y == Progression.ZONES_PER_ACT:
		_time_log.act_done(az.x, now - _act_start_ms, _run_ms())


## Debug (`--timelog`): a few fake entries and the log open, to see it.
func _debug_time_log() -> void:
	zone_finished(1)
	zone_finished(2)
	_time_log.died(1, 3, _run_ms())
	zone_finished(10)
	_time_log._toggle()


## Life Flask: a kill's blood flies from `at` (screen) into the HUD flask (World).
func blood_stream(at: Vector2) -> void:
	_flask.stream_from(at)


## Debug (`-- --flaskdemo`, with Life Flask equipped): three streams of blood
## from mid-screen, then a drink, to watch the HUD flask.
func _flask_demo() -> void:
	for i in 3:
		await get_tree().create_timer(0.5).timeout
		blood_stream(Vector2(360 + i * 80, 600 - i * 40))
	await get_tree().create_timer(1.0).timeout
	player.drink_flask()
