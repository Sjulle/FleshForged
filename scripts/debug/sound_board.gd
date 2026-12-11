class_name SoundBoard
extends CanvasLayer
## Debug sound board (docs/systems/audio.md): every Sfx slot with a button per
## variant file, to pick sounds by ear. F2 (or `-- --sounds`) opens it; the
## game pauses while it is open. A button plays that exact file at the slot's
## volume and bus (no pitch change), and its name shows the file, so a
## "keep 2, 5, 7" list can go back into tools/sound_prep.gd.

var _panel: PanelContainer
var _player: AudioStreamPlayer
var _now: Label


func _ready() -> void:
	layer = 101
	process_mode = PROCESS_MODE_ALWAYS
	_player = AudioStreamPlayer.new()
	add_child(_player)
	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel.offset_left = 20
	_panel.offset_top = 60
	_panel.offset_right = -20
	_panel.offset_bottom = -60
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.05, 0.03, 0.03, 0.92)
	bg.set_content_margin_all(12)
	_panel.add_theme_stylebox_override("panel", bg)
	add_child(_panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_panel.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	_now = Label.new()
	_now.text = "Sound board (F2 closes). Tap a number to hear that file."
	_now.autowrap_mode = TextServer.AUTOWRAP_WORD
	list.add_child(_now)
	for slot: StringName in Sfx.BANK:
		var files := _files(slot)
		var title := Label.new()
		title.text = "%s  (%d)" % [slot, files.size()]
		title.add_theme_color_override("font_color", Color(1.0, 0.6, 0.45))
		list.add_child(title)
		var row := HFlowContainer.new()
		list.add_child(row)
		for i in files.size():
			var b := Button.new()
			b.text = str(i + 1)
			b.custom_minimum_size = Vector2(64, 56)
			b.pressed.connect(_play.bind(slot, files[i]))
			row.add_child(b)
	_panel.visible = false
	for arg in OS.get_cmdline_user_args():
		if arg == "--sounds":
			_toggle.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F2:
		_toggle()


func _toggle() -> void:
	_panel.visible = not _panel.visible
	get_tree().paused = _panel.visible
	if not _panel.visible:
		_player.stop()


func _files(slot: StringName) -> PackedStringArray:
	var out: PackedStringArray = []
	var dir := "%s/%s" % [Sfx.ROOT, slot]
	if DirAccess.dir_exists_absolute(dir):
		for file in ResourceLoader.list_directory(dir):
			if file.ends_with(".wav"):
				out.append(dir + "/" + file)
	return out


func _play(slot: StringName, path: String) -> void:
	_player.stop()
	_player.stream = load(path)
	_player.bus = Sfx.bus_of(slot)
	_player.volume_db = float(Sfx.BANK[slot].get("db", -6.0))
	_player.play()
	_now.text = "Playing %s" % path.get_file()
