class_name LightSource
extends Node3D
## Something that gives off light (Jacob: light like other ARPGs: from the
## character, torches and other sources, lighting up the dark and the fog). Put
## one anywhere in the world; LightMap draws every LightSource into the light map
## the world shaders read (`shaders/light.gdshaderinc`), and `Mood.light_at`
## sums them for things the shaders don't draw (enemy sprites).
## The brightness falls off smoothly from the middle to `radius`.

## Every light in the scene (LightMap reads this).
static var all: Array[LightSource] = []

## Metres the light reaches.
@export var radius: float = 6.0
@export var color: Color = Color(1.0, 0.8, 0.55)
## Brightness (1 = full light at the middle).
@export var energy: float = 1.0
## 0 = steady, 1 = a strong flame flicker.
@export var flicker: float = 0.0
## > 0: the light fades out over this many seconds, then the node frees itself
## (flashes: a fireball's burst).
@export var fade_time: float = 0.0

var _flick: float = 1.0
var _time: float = randf() * 100.0
var _age: float = 0.0


## A light that flashes and fades away at `pos` (parent space), e.g. a burst.
static func flash(parent: Node3D, pos: Vector3, p_radius: float, p_color: Color, time: float) -> void:
	var light := LightSource.new()
	light.radius = p_radius
	light.color = p_color
	light.fade_time = time
	parent.add_child(light)
	light.position = pos


func _enter_tree() -> void:
	all.append(self)


func _exit_tree() -> void:
	all.erase(self)


func _process(delta: float) -> void:
	_time += delta
	if flicker > 0.0:
		# Two wobbles and a jitter: a flame breathing and spitting.
		var n := 0.5 * sin(_time * 7.3) + 0.3 * sin(_time * 13.1 + 1.7) + 0.2 * randf_range(-1.0, 1.0)
		_flick = 1.0 + 0.12 * flicker * n
	if fade_time > 0.0:
		_age += delta
		if _age >= fade_time:
			queue_free()


## The radius right now (flicker and fade included).
func current_radius() -> float:
	var r := radius * _flick
	if fade_time > 0.0:
		r *= 1.0 - pow(clampf(_age / fade_time, 0.0, 1.0), 2.0)
	return maxf(r, 0.0)


## The colour times brightness right now.
func current_color() -> Color:
	var e := energy * (0.92 + 0.08 * _flick) if flicker > 0.0 else energy
	if fade_time > 0.0:
		e *= 1.0 - clampf(_age / fade_time, 0.0, 1.0)
	return Color(color.r * e, color.g * e, color.b * e, 1.0)


## How strongly this light falls on `world_pos` (the same falloff the map draws).
func falloff(world_pos: Vector3) -> float:
	var r := current_radius()
	if r <= 0.0:
		return 0.0
	var d := Vector2(world_pos.x - global_position.x, world_pos.z - global_position.z).length() / r
	return LightMap.falloff(d)
