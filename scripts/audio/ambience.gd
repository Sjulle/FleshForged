class_name Ambience
extends Node
## The background sound (docs/systems/audio.md): a dark drone looping under
## everything (one per zone, faded across on a new zone) and the heartbeat: a
## soft "lub-dub" played on the world's pulse (Heartbeat), so it lands with the
## flesh's throb. All on the Ambience bus. Added by World. Drips and machine
## clanks come from the props themselves (SoundSpot), heard only close by.

const FADE := 3.0  # Seconds to fade a drone in or out.
## Heartbeat: when in the beat (phase 0..1) the thumps play; a little before
## the shaders' peaks (0.05 lub, 0.24 dub) so the sound's attack lands on them.
const LUB_AT := 0.02
const DUB_AT := 0.21

var _drones: Array[AudioStreamPlayer] = []
var _current := -1  # Which of the two drone players is up.
var _last_phase := 0.0


func _ready() -> void:
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = Sfx.bus_of(&"drone")
		p.volume_db = -80.0
		add_child(p)
		_drones.append(p)


## A new zone: fade over to the drone picked by its seed.
func set_zone(zone_seed: int) -> void:
	var count := Sfx.streams(&"drone").size()
	if count == 0:
		return
	var next := 1 - _current if _current >= 0 else 0
	var p := _drones[next]
	p.stream = Sfx.looped(&"drone", absi(zone_seed) % count)
	p.volume_db = -60.0
	p.play()
	var target: float = Sfx.BANK[&"drone"].db
	var tween := create_tween().set_parallel()
	tween.tween_property(p, "volume_db", target, FADE).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	if _current >= 0:
		var old := _drones[_current]
		tween.tween_property(old, "volume_db", -60.0, FADE).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_SINE)
		tween.chain().tween_callback(old.stop)
	_current = next


func _process(_delta: float) -> void:
	var phase := Heartbeat.phase()
	if _last_phase < LUB_AT and phase >= LUB_AT:
		Sfx.play(&"heart_lub")
	if _last_phase < DUB_AT and phase >= DUB_AT:
		Sfx.play(&"heart_dub")
	_last_phase = phase
