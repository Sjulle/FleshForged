class_name SoundSettings
extends RefCounted
## Volumes (Jacob, 2026-12-10: a setting to turn the sound down): one per
## audio bus, 0..1 (linear; 0 mutes the bus). Saved in `user://settings.cfg`
## ([sound] master / sfx / ambience / ui), applied when Sfx makes the buses.

const BUSES := [&"Master", &"Sfx", &"Ambience", &"Ui"]
const NAMES := ["Master", "Effects", "Ambience", "Interface"]
const KEYS := ["master", "sfx", "ambience", "ui"]
const SETTINGS_PATH := "user://settings.cfg"

static var volumes := [1.0, 1.0, 1.0, 1.0]
static var _loaded := false


## Loads the saved volumes (once) and sets every bus.
static func apply() -> void:
	if not _loaded:
		_loaded = true
		var cfg := ConfigFile.new()
		if cfg.load(SETTINGS_PATH) == OK:
			for i in BUSES.size():
				volumes[i] = clampf(float(cfg.get_value("sound", KEYS[i], 1.0)), 0.0, 1.0)
	for i in BUSES.size():
		_set_bus(i)


## Sets bus `i` to `volume` (0..1), and saves it when `save`.
static func set_volume(i: int, volume: float, save: bool = true) -> void:
	volumes[i] = clampf(volume, 0.0, 1.0)
	_set_bus(i)
	if save:
		var cfg := ConfigFile.new()
		cfg.load(SETTINGS_PATH)
		cfg.set_value("sound", KEYS[i], volumes[i])
		cfg.save(SETTINGS_PATH)


static func _set_bus(i: int) -> void:
	var bus := AudioServer.get_bus_index(BUSES[i])
	if bus < 0:
		return
	var v: float = volumes[i]
	AudioServer.set_bus_mute(bus, v <= 0.001)
	# Squared: the slider feels even to the ear.
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(v * v, 0.0001)))
