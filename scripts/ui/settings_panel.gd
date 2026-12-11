class_name SettingsPanel
extends Control
## Settings (Jacob, 2026-12-10: a small cog in the top right corner; sound,
## graphics and battery saver for now; the loot filter stays on the
## inventory). A small panel drops down under the cog over the game (it keeps
## running); a tap outside it or on the cog closes it.
## - Sound: a slider per bus (Master, Effects, Ambience, Interface), 0-100%,
##   0 mutes; letting go plays a sound on that bus and saves (SoundSettings).
## - Graphics: Low / Medium / High (Quality.set_level), the battery saver
##   (30 FPS) and "Slow in background" (Quality.throttle_background,
##   off on PC). Saved by Quality.

const BONE := SkillPicker.BONE
const DIM := SkillPicker.DIM
const EMBER := Color(1.0, 0.55, 0.2)
## A sound per bus to hear the level when letting go of its slider.
const TEST_SOUNDS := [&"ui_confirm", &"arrow_hit", &"heart_lub", &"ui_press"]
const WIDTH := 430.0

var _panel: PanelContainer
var _percent: Array[Label] = []
var _quality: Array[Button] = []


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	visible = false
	var catcher := Control.new()  # A tap outside the panel closes it.
	catcher.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	catcher.mouse_filter = MOUSE_FILTER_STOP
	catcher.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed or event is InputEventScreenTouch and event.pressed:
			close())
	add_child(catcher)
	_panel = PanelContainer.new()
	var style := UiFrames.style(&"panel").duplicate() as StyleBox
	style.content_margin_left = 26.0
	style.content_margin_right = 26.0
	style.content_margin_top = 20.0
	style.content_margin_bottom = 24.0
	_panel.add_theme_stylebox_override("panel", style)
	_panel.anchor_left = 1.0
	_panel.anchor_right = 1.0
	_panel.offset_left = -WIDTH - 10.0
	_panel.offset_right = -10.0
	_panel.offset_top = 78.0
	add_child(_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	_panel.add_child(column)
	column.add_child(_label("Settings", 30, BONE, true))
	column.add_child(_label("Sound", 22, DIM, true))
	for i in SoundSettings.BUSES.size():
		column.add_child(_volume_row(i))
	column.add_child(_label("Graphics", 22, DIM, true))
	var levels := HBoxContainer.new()
	levels.add_theme_constant_override("separation", 8)
	var group := ButtonGroup.new()
	for level in Quality.NAMES.size():
		var b := _button(Quality.NAMES[level])
		b.toggle_mode = true
		b.button_group = group
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.pressed.connect(func() -> void:
			Sfx.play(&"ui_press")
			Quality.set_level(level as Quality.Level))
		levels.add_child(b)
		_quality.append(b)
	column.add_child(levels)
	column.add_child(_switch("Battery saver (30 FPS)", Quality.battery_saver, Quality.set_battery_saver))
	column.add_child(_switch("Slow in background", Quality.throttle_background, Quality.set_throttle_background))


func open() -> void:
	for i in _percent.size():
		_percent[i].text = "%d%%" % roundi(SoundSettings.volumes[i] * 100.0)
	_quality[Quality.level].set_pressed_no_signal(true)
	visible = true
	_panel.pivot_offset = Vector2(WIDTH, 0)
	_panel.scale = Vector2(0.9, 0.9)
	_panel.modulate.a = 0.0
	var pop := create_tween().set_parallel()
	pop.tween_property(_panel, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pop.tween_property(_panel, "modulate:a", 1.0, 0.12)


func close() -> void:
	if visible:
		Sfx.play(&"ui_press")
	visible = false


func toggle() -> void:
	if visible:
		close()
	else:
		Sfx.play(&"ui_press")
		open()


func _volume_row(i: int) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var name_label := _label(SoundSettings.NAMES[i], 20, BONE, false)
	name_label.custom_minimum_size = Vector2(118, 0)
	row.add_child(name_label)
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = SoundSettings.volumes[i]
	slider.size_flags_horizontal = SIZE_EXPAND_FILL
	slider.size_flags_vertical = SIZE_SHRINK_CENTER
	slider.custom_minimum_size = Vector2(0, 40)
	_style_slider(slider)
	row.add_child(slider)
	var percent := _label("", 20, BONE, false)
	percent.custom_minimum_size = Vector2(62, 0)
	percent.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(percent)
	_percent.append(percent)
	slider.value_changed.connect(func(v: float) -> void:
		SoundSettings.set_volume(i, v, false)
		percent.text = "%d%%" % roundi(v * 100.0))
	slider.drag_ended.connect(func(_changed: bool) -> void:
		SoundSettings.set_volume(i, slider.value)
		Sfx.play(TEST_SOUNDS[i]))
	return row


## A dark groove filling with ember light, a bone knob.
func _style_slider(slider: HSlider) -> void:
	var groove := StyleBoxFlat.new()
	groove.bg_color = Color(0.04, 0.025, 0.02, 0.95)
	groove.border_color = Color(0.35, 0.3, 0.24, 0.8)
	groove.set_border_width_all(1)
	groove.set_corner_radius_all(3)
	groove.content_margin_top = 5.0
	groove.content_margin_bottom = 5.0
	var fill := StyleBoxFlat.new()
	fill.bg_color = EMBER.darkened(0.25)
	fill.set_corner_radius_all(3)
	fill.content_margin_top = 5.0
	fill.content_margin_bottom = 5.0
	slider.add_theme_stylebox_override("slider", groove)
	slider.add_theme_stylebox_override("grabber_area", fill)
	slider.add_theme_stylebox_override("grabber_area_highlight", fill)
	var knob := _knob()
	slider.add_theme_icon_override("grabber", knob)
	slider.add_theme_icon_override("grabber_highlight", knob)
	slider.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


static var _knob_tex: Texture2D


static func _knob() -> Texture2D:
	if _knob_tex == null:
		var img := Image.create(30, 30, false, Image.FORMAT_RGBA8)
		for y in 30:
			for x in 30:
				var d := Vector2(x - 14.5, y - 14.5).length()
				var shade := 1.0 - 0.35 * clampf((x + y) / 58.0, 0.0, 1.0)  # Lit from the top left.
				var c := Color(0.9, 0.82, 0.68) * shade
				if d > 12.0:
					c = Color(0.12, 0.08, 0.06)
				c.a = clampf(14.5 - d, 0.0, 1.0)
				img.set_pixel(x, y, c)
		_knob_tex = ImageTexture.create_from_image(img)
	return _knob_tex


func _label(text: String, size: int, color: Color, header: bool) -> Label:
	var label := Label.new()
	label.text = text
	if header:
		label.add_theme_font_override("font", UiFonts.header())
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label


func _button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.add_theme_font_size_override("font_size", 20)
	button.add_theme_font_override("font", UiFonts.header())
	for key in ["font_color", "font_pressed_color", "font_hover_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(key, BONE)
	button.add_theme_stylebox_override("normal", UiFrames.style(&"button"))
	button.add_theme_stylebox_override("hover", UiFrames.style(&"button_hover"))
	button.add_theme_stylebox_override("pressed", UiFrames.style(&"button_pressed"))
	button.add_theme_stylebox_override("hover_pressed", UiFrames.style(&"button_pressed"))
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	button.custom_minimum_size = Vector2(0, 50)
	return button


## An on/off switch row; `apply` gets the new state.
func _switch(text: String, on: bool, apply: Callable) -> CheckButton:
	var b := CheckButton.new()
	b.text = text
	b.add_theme_font_override("font", UiFonts.header())
	b.add_theme_font_size_override("font_size", 20)
	for key in ["font_color", "font_pressed_color", "font_hover_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(key, BONE)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_icon_override("checked", _pill(true))
	b.add_theme_icon_override("unchecked", _pill(false))
	b.add_theme_icon_override("checked_disabled", _pill(true))
	b.add_theme_icon_override("unchecked_disabled", _pill(false))
	b.button_pressed = on
	b.toggled.connect(func(state: bool) -> void:
		Sfx.play(&"ui_press")
		apply.call(state))
	return b


static var _pills := {}


## A switch: a groove (ember when on) with a bone knob at its left or right end.
static func _pill(on: bool) -> Texture2D:
	if not _pills.has(on):
		var w := 52
		var h := 28
		var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
		var r := h * 0.5 - 1.0
		var knob := Vector2(w - h * 0.5 if on else h * 0.5, h * 0.5)
		for y in h:
			for x in w:
				var p := Vector2(x + 0.5, y + 0.5)
				var cx := clampf(p.x, h * 0.5, w - h * 0.5)
				var d := p.distance_to(Vector2(cx, h * 0.5))
				var c := Color(0, 0, 0, 0)
				if d < r:
					c = EMBER.darkened(0.3) if on else Color(0.06, 0.04, 0.03)
					c.a = clampf(r - d, 0.0, 1.0)
					if d > r - 1.5:
						c = c.lerp(Color(0.4, 0.34, 0.27), 0.7)
				var k := p.distance_to(knob)
				if k < r - 3.0:
					var lit := 1.0 - 0.35 * clampf((p.y - knob.y + r) / (2.0 * r), 0.0, 1.0)
					c = c.lerp(Color(0.9, 0.82, 0.68) * lit, clampf(r - 3.0 - k, 0.0, 1.0))
					c.a = 1.0
				img.set_pixel(x, y, c)
		_pills[on] = ImageTexture.create_from_image(img)
	return _pills[on]
