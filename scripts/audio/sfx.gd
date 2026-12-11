class_name Sfx
extends Node3D
## Sound effects (docs/systems/audio.md). Each slot in BANK is a folder of
## variants, `assets/sounds/<slot>/` (made by `tools/sound_prep.gd`); a play
## picks one at random (never the same twice in a row) with a slight pitch
## change, so repeats don't sound mechanical.
## `Sfx.play(&"swing", where)` plays at a point in the world (heard from the
## character: the listener sits on it, turned like the camera); without a
## point it plays flat (UI, the heartbeat).
## Phones: a few voices per slot at most (the oldest is cut off), and a short
## cooldown on slots that would pile up (growls). Players are pooled.
## Buses: Sfx, Ambience and Ui under Master (volumes for a settings menu later).
## One instance, added by World (`setup`).

## Slot -> volume (dB), pitch spread (±), most voices at once, seconds
## between plays (cooldown), bus, max distance (m) for 3D.
const BANK := {
	&"swing": {"db": -6.0, "pitch": 0.08, "voices": 3},
	&"flesh_hit": {"db": -9.0, "pitch": 0.1, "voices": 3, "cooldown": 0.04},
	&"gore": {"db": -8.0, "pitch": 0.08, "voices": 2, "cooldown": 0.08},
	&"bow_draw": {"db": -10.0, "pitch": 0.05, "voices": 1},
	&"bow_release": {"db": -5.0, "pitch": 0.06, "voices": 2},
	&"arrow_hit": {"db": -8.0, "pitch": 0.1, "voices": 3},
	&"fire_charge": {"db": -15.0, "pitch": 0.05, "voices": 1},
	&"fire_cast": {"db": -12.0, "pitch": 0.06, "voices": 1},
	&"fire_burst": {"db": -9.0, "pitch": 0.08, "voices": 2, "cooldown": 0.15},
	&"torch": {"db": -12.0, "pitch": 0.0, "voices": 6, "distance": 12.0},
	&"step": {"db": -29.0, "pitch": 0.08, "voices": 2},
	&"step_flesh": {"db": -27.0, "pitch": 0.1, "voices": 2},
	&"growl": {"db": -8.0, "pitch": 0.1, "voices": 2, "cooldown": 1.2},
	&"chitter": {"db": -10.0, "pitch": 0.12, "voices": 2, "cooldown": 0.6},
	&"drone": {"db": -19.0, "pitch": 0.0, "voices": 2, "bus": &"Ambience"},
	&"drip": {"db": -15.0, "pitch": 0.15, "voices": 2, "bus": &"Ambience", "distance": 14.0},
	&"machine": {"db": -30.0, "pitch": 0.0, "voices": 8, "distance": 14.0},
	&"spark": {"db": -16.0, "pitch": 0.15, "voices": 3, "cooldown": 0.08, "distance": 12.0},
	&"heart_lub": {"db": -14.0, "pitch": 0.0, "voices": 1, "bus": &"Ambience"},
	&"heart_dub": {"db": -17.0, "pitch": 0.0, "voices": 1, "bus": &"Ambience"},
	&"ui_press": {"db": -10.0, "pitch": 0.08, "voices": 2, "bus": &"Ui"},
	&"ui_confirm": {"db": -9.0, "pitch": 0.05, "voices": 1, "bus": &"Ui"},
}
const ROOT := "res://assets/sounds"
## 3D: full volume within UNIT_SIZE metres, gone by the slot's distance (default MAX_DISTANCE).
const UNIT_SIZE := 6.0
const MAX_DISTANCE := 32.0
const POOL_3D := 24
const POOL_FLAT := 6

static var _instance: Sfx
static var _streams: Dictionary = {}  # Slot -> Array[AudioStream]

var _listener: AudioListener3D
var _camera: Camera3D
var _follow: Node3D
var _pool_3d: Array[AudioStreamPlayer3D] = []
var _pool_flat: Array[AudioStreamPlayer] = []
var _last_pick := {}  # Slot -> index of the last variant.
var _last_time := {}  # Slot -> when it last played (seconds).


## Adds the sound player to `world`; the listener follows `follow` (the
## character), turned like `camera`.
static func setup(world: Node3D, camera: Camera3D, follow: Node3D) -> Sfx:
	_make_buses()
	SoundSettings.apply()  # The saved volumes.
	var sfx := Sfx.new()
	sfx._camera = camera
	sfx._follow = follow
	world.add_child(sfx)
	_instance = sfx
	return sfx


## Plays a variant of `slot`; at `at` in the world if given, else flat.
static func play(slot: StringName, at: Variant = null, volume_db: float = 0.0) -> void:
	if _instance != null:
		_instance._play(slot, at, volume_db)


## All variants of a slot (loaded once).
static func streams(slot: StringName) -> Array:
	if not _streams.has(slot):
		var list: Array = []
		var dir := "%s/%s" % [ROOT, slot]
		if DirAccess.dir_exists_absolute(dir):
			for file in ResourceLoader.list_directory(dir):
				if file.ends_with(".wav"):
					list.append(load(dir + "/" + file))
		_streams[slot] = list
	return _streams[slot]


## A looping copy of a slot's variant `index` (random if < 0), for drones and torches.
static func looped(slot: StringName, index: int = -1) -> AudioStream:
	var list := streams(slot)
	if list.is_empty():
		return null
	var wav := (list[index if index >= 0 else randi() % list.size()] as AudioStreamWAV).duplicate() as AudioStreamWAV
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = int(wav.get_length() * wav.mix_rate)
	return wav


## Whether a sound of `slot` at `at` would be heard (within its distance of the listener).
static func hears(at: Vector3, slot: StringName) -> bool:
	if _instance == null:
		return false
	var reach: float = BANK.get(slot, {}).get("distance", MAX_DISTANCE)
	return _instance._listener.global_position.distance_squared_to(at) < reach * reach


static func bus_of(slot: StringName) -> StringName:
	return BANK.get(slot, {}).get("bus", &"Sfx")


static func _make_buses() -> void:
	# A limiter on Master: many sounds at once (a burst killing a pack) get
	# squeezed down instead of clipping (Jacob: loud, sounds clipping).
	if AudioServer.get_bus_effect_count(0) == 0:
		var limiter := AudioEffectHardLimiter.new()
		limiter.ceiling_db = -1.0
		limiter.release = 0.12
		AudioServer.add_bus_effect(0, limiter)
	for bus in [&"Sfx", &"Ambience", &"Ui"]:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			var i := AudioServer.bus_count - 1
			AudioServer.set_bus_name(i, bus)
			AudioServer.set_bus_send(i, &"Master")


func _ready() -> void:
	top_level = true
	_listener = AudioListener3D.new()
	add_child(_listener)
	_listener.make_current()
	for i in POOL_3D:
		var p := AudioStreamPlayer3D.new()
		p.unit_size = UNIT_SIZE
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p.panning_strength = 0.6  # Portrait: a gentle left / right.
		add_child(p)
		_pool_3d.append(p)
	for i in POOL_FLAT:
		var p := AudioStreamPlayer.new()
		p.process_mode = Node.PROCESS_MODE_ALWAYS  # UI sounds play even while paused.
		add_child(p)
		_pool_flat.append(p)


func _process(_delta: float) -> void:
	if is_instance_valid(_follow) and is_instance_valid(_camera):
		_listener.global_transform = Transform3D(_camera.global_basis, _follow.global_position + Vector3(0, 1.0, 0))


func _play(slot: StringName, at: Variant, volume_db: float) -> void:
	var list := streams(slot)
	if list.is_empty():
		return
	var cfg: Dictionary = BANK.get(slot, {})
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_last_time.get(slot, -99.0)) < float(cfg.get("cooldown", 0.0)):
		return
	_last_time[slot] = now
	var pick := randi() % list.size()
	if list.size() > 1 and pick == _last_pick.get(slot, -1):
		pick = (pick + 1 + randi() % (list.size() - 1)) % list.size()
	_last_pick[slot] = pick
	var spread: float = cfg.get("pitch", 0.08)
	var pitch := 1.0 + randf_range(-spread, spread)
	var db: float = float(cfg.get("db", -6.0)) + volume_db
	var bus := bus_of(slot)
	if at is Vector3:
		var p := _free_player(_pool_3d, slot, int(cfg.get("voices", 3))) as AudioStreamPlayer3D
		p.global_position = at
		p.max_distance = cfg.get("distance", MAX_DISTANCE)
		_start(p, list[pick], db, pitch, bus, slot)
	else:
		var p := _free_player(_pool_flat, slot, int(cfg.get("voices", 3))) as AudioStreamPlayer
		_start(p, list[pick], db, pitch, bus, slot)


func _start(p: Node, stream: AudioStream, db: float, pitch: float, bus: StringName, slot: StringName) -> void:
	p.stream = stream
	p.volume_db = db
	p.pitch_scale = pitch
	p.bus = bus
	p.set_meta(&"slot", slot)
	p.set_meta(&"started", Time.get_ticks_msec())
	p.play()


## A player for `slot`: if the slot already has `voices` playing, its oldest
## is reused (cut off); else an idle one; else the oldest of all.
func _free_player(pool: Array, slot: StringName, voices: int) -> Node:
	var mine: Array = []
	var idle: Node = null
	var oldest: Node = null
	for p in pool:
		if not p.playing:
			if idle == null:
				idle = p
			continue
		if p.get_meta(&"slot", &"") == slot:
			mine.append(p)
		if oldest == null or int(p.get_meta(&"started", 0)) < int(oldest.get_meta(&"started", 0)):
			oldest = p
	if mine.size() >= voices:
		mine.sort_custom(func(a, b) -> bool: return int(a.get_meta(&"started", 0)) < int(b.get_meta(&"started", 0)))
		return mine[0]
	return idle if idle != null else oldest
