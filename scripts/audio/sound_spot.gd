class_name SoundSpot
extends Node3D
## A sound that belongs to a thing in the world (docs/systems/audio.md; Jacob:
## background sounds must come from something you can see, heard only close
## by). Sits on a prop: either a loop (machine clank) or a one-shot repeated
## at random intervals (drips), played through Sfx only when the character is
## within the slot's distance. Pauses with its prop (props sleep off screen).
## `SoundSpot.add(prop, &"drip", where, Vector2(0.8, 2.0))`.

var slot: StringName
## Seconds between one-shots (random in x..y); zero = a loop.
var every := Vector2.ZERO

var _wait := 0.0
var _loop: AudioStreamPlayer3D


## Adds a sound spot to `parent` at `at` (parent's space).
static func add(parent: Node3D, p_slot: StringName, at: Vector3, p_every := Vector2.ZERO) -> SoundSpot:
	var spot := SoundSpot.new()
	spot.slot = p_slot
	spot.every = p_every
	spot.position = at
	parent.add_child(spot)
	return spot


func _ready() -> void:
	if every == Vector2.ZERO:
		var stream := Sfx.looped(slot)
		if stream == null:
			return
		var cfg: Dictionary = Sfx.BANK.get(slot, {})
		_loop = AudioStreamPlayer3D.new()
		_loop.stream = stream
		_loop.bus = Sfx.bus_of(slot)
		_loop.volume_db = cfg.get("db", -12.0)
		_loop.unit_size = 3.0
		_loop.max_distance = cfg.get("distance", Sfx.MAX_DISTANCE)
		add_child(_loop)
		_loop.play(randf() * stream.get_length())  # Somewhere in the loop: neighbours don't pulse together.
		set_process(false)
	else:
		_wait = randf_range(0.0, every.y)


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = randf_range(every.x, every.y)
	if Sfx.hears(global_position, slot):
		Sfx.play(slot, global_position)
