class_name Hud
extends CanvasLayer
## 2D overlay: zone/distance at the top; at the bottom (within thumb reach) the
## menu buttons: Skills opens the skill picker; Inventory and Menu come later.
## Main sets `player` before the HUD is ready.

var act: int = 1
var zone: int = 1
var player: Player

var _picker: SkillPicker

@onready var _zone_label: Label = $TopBar/ZoneLabel
@onready var _buttons: HBoxContainer = $BottomPanel/Buttons


func _ready() -> void:
	var skills := _menu_button("Skills")
	skills.pressed.connect(open_skills)
	for later in ["Inventory", "Menu"]:
		_menu_button(later).disabled = true  # Not built yet.
	_picker = SkillPicker.new()
	_picker.player = player
	_picker.visible = false
	add_child(_picker)  # After the panels, so it covers them.
	# Debug: open the picker at start with `-- --skills` (for render checks).
	if OS.is_debug_build() and "--skills" in OS.get_cmdline_user_args():
		open_skills.call_deferred()


func set_distance(meters: float) -> void:
	_zone_label.text = "Act %d · Zone %d   %d m" % [act, zone, int(meters)]


func open_skills() -> void:
	_picker.open()


func _menu_button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(200, 120)
	button.add_theme_font_size_override("font_size", 30)
	button.add_theme_color_override("font_color", SkillPicker.BONE)
	button.add_theme_color_override("font_disabled_color", SkillPicker.DIM)
	var box := StyleBoxFlat.new()
	box.bg_color = SkillPicker.PANEL
	box.border_color = SkillPicker.BLOOD
	box.set_border_width_all(3)
	box.set_corner_radius_all(6)
	button.add_theme_stylebox_override("normal", box)
	var hover := box.duplicate() as StyleBoxFlat
	hover.bg_color = SkillPicker.PANEL_LIGHT
	button.add_theme_stylebox_override("hover", hover)
	var pressed := hover.duplicate() as StyleBoxFlat
	pressed.border_color = SkillPicker.BONE
	button.add_theme_stylebox_override("pressed", pressed)
	var off := box.duplicate() as StyleBoxFlat
	off.bg_color = Color(0.1, 0.05, 0.05)
	off.border_color = Color(0.25, 0.1, 0.1)
	button.add_theme_stylebox_override("disabled", off)
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_buttons.add_child(button)
	return button
