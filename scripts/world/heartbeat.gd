class_name Heartbeat
extends RefCounted
## The world's shared pulse: a slow double thump ("lub-dub") that flesh, veins,
## pods and blood leaks all follow, so the whole area throbs together.
## World advances it every frame and pushes it to the global shader uniform
## `beat_time`; shaders compute the same curve (keep `pulse_at` in step with
## `beat_pulse` in shaders/scrolling_ground.gdshader).

const BPM := 50.0
const PERIOD := 60.0 / BPM
## Seconds the beat wave takes per metre away from the camera (same as the shaders).
const TRAVEL := 0.035

## Seconds of beat clock (keeps running while the march is stopped).
static var time: float = 0.0


static func advance(delta: float) -> void:
	time += delta
	RenderingServer.global_shader_parameter_set("beat_time", time)


## 0..1 strength of the beat. `delay` (seconds) lets a wave arrive later further away.
static func pulse(delay: float = 0.0) -> float:
	return pulse_at(phase(delay))


## Phase 0..1 within the current beat, `delay` seconds behind.
static func phase(delay: float = 0.0) -> float:
	return fposmod((time - delay) / PERIOD, 1.0)


## The beat delay for something standing at world z (the wave travels away from the character).
static func delay_at(world_z: float) -> float:
	return maxf(Mood.focus.z - world_z, 0.0) * TRAVEL


## Phase 0..1 within one beat → strength. Strong "lub", weaker "dub".
static func pulse_at(phase: float) -> float:
	var lub := exp(-pow((phase - 0.05) / 0.05, 2.0))
	var dub := 0.6 * exp(-pow((phase - 0.24) / 0.05, 2.0))
	return lub + dub
