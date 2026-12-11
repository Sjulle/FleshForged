class_name TimeLog
extends Control
## Test log under the timer (Jacob, 2026-12-10: see how long it takes to get to
## a point of the game). "Log" opens a drop-down listing finished zones (how long
## each took, the run time then), finished acts and deaths, newest on top. Every
## line is also added to user://time_log.txt, so it survives a restart.

const FILE := "user://time_log.txt"
const BONE := Color(0.86, 0.8, 0.68)
const DIM := Color(0.6, 0.55, 0.47)
const ACT := Color(1.0, 0.72, 0.3)
const DEATH := Color(0.85, 0.35, 0.3)

var _button: Button
var _panel: PanelContainer
var _text: RichTextLabel
var _lines: Array[String] = []  # BBCode, newest first.


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_button = Button.new()
	_button.text = "Log +"
	_button.add_theme_font_override("font", UiFonts.header())
	_button.add_theme_font_size_override("font_size", 16)
	for key in ["font_color", "font_pressed_color", "font_hover_color"]:
		_button.add_theme_color_override(key, BONE)
	_button.add_theme_stylebox_override("normal", UiFrames.style(&"button"))
	_button.add_theme_stylebox_override("hover", UiFrames.style(&"button_hover"))
	_button.add_theme_stylebox_override("pressed", UiFrames.style(&"button_pressed"))
	_button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_button.custom_minimum_size = Vector2(84, 34)
	_button.pressed.connect(_toggle)
	add_child(_button)
	_panel = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.04, 0.025, 0.02, 0.9)
	style.border_color = Color(DIM, 0.6)
	style.set_border_width_all(2)
	style.set_corner_radius_all(4)
	style.set_content_margin_all(10)
	_panel.add_theme_stylebox_override("panel", style)
	_panel.position = Vector2(0, 40)
	_panel.custom_minimum_size = Vector2(330, 230)
	_panel.visible = false
	add_child(_panel)
	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.scroll_active = true
	_text.add_theme_font_size_override("normal_font_size", 17)
	_text.add_theme_color_override("default_color", BONE)
	_panel.add_child(_text)
	_write("\n== %s ==" % Time.get_datetime_string_from_system(false, true))
	_show()


func zone_done(act: int, zone: int, zone_ms: int, run_ms: int) -> void:
	_add("A%d Z%d   %s   [color=#%s]run %s[/color]" % [act, zone, Hud.clock(zone_ms), DIM.to_html(false), Hud.clock(run_ms)],
			"A%d Z%d  zone %s  run %s" % [act, zone, Hud.clock(zone_ms), Hud.clock(run_ms)])


func act_done(act: int, act_ms: int, run_ms: int) -> void:
	_add("[color=#%s]Act %d done   %s   run %s[/color]" % [ACT.to_html(false), act, Hud.clock(act_ms), Hud.clock(run_ms)],
			"ACT %d DONE  act %s  run %s" % [act, Hud.clock(act_ms), Hud.clock(run_ms)])


func died(act: int, zone: int, run_ms: int) -> void:
	_add("[color=#%s]Died in A%d Z%d at run %s[/color]" % [DEATH.to_html(false), act, zone, Hud.clock(run_ms)],
			"Died in A%d Z%d  run %s" % [act, zone, Hud.clock(run_ms)])


func _add(bbcode: String, plain: String) -> void:
	_lines.push_front(bbcode)
	_write("%s  %s" % [Time.get_time_string_from_system(), plain])
	_show()


func _show() -> void:
	_text.text = "\n".join(_lines) if not _lines.is_empty() else "[color=#%s]Nothing yet: finish a zone.[/color]" % DIM.to_html(false)


func _toggle() -> void:
	_panel.visible = not _panel.visible
	_button.text = "Log −" if _panel.visible else "Log +"
	Sfx.play(&"ui_press")


static func _write(line: String) -> void:
	var f := FileAccess.open(FILE, FileAccess.READ_WRITE if FileAccess.file_exists(FILE) else FileAccess.WRITE)
	if f == null:
		return
	f.seek_end()
	f.store_line(line)
