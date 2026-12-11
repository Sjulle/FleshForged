class_name AshField
extends MultiMeshInstance3D
## Ash drifting down through the air over the whole view: tiny pale and dark
## flakes falling slowly, swaying and blown a little sideways, and now and then
## a glowing ember. One MultiMesh moved by hand (cheap). The air is still with
## the ground, so World calls `advance(step)` while marching and the flakes
## slide toward the camera with everything else; flakes leaving the box wrap
## round to the other side. Lit by the Mood light (`shaders/ash.gdshader`).

const COUNT := 420
## The box the flakes live in (centred on x, from the ground up, along z).
const HALF_WIDTH := 12.0
const HEIGHT := 4.0
const NEAR_Z := 11.0  # The camera sees about 10 m behind the character.
const FAR_Z := -30.0
## Share of flakes that are glowing embers.
const EMBER_SHARE := 0.04

var _pos := PackedVector3Array()
var _fall := PackedFloat32Array()  # Metres per second down.
var _sway := PackedFloat32Array()  # Phase of the side-to-side sway.
var _size := PackedFloat32Array()  # Flake size multiplier.
var _kick := PackedVector3Array()  # Extra velocity from gusts, dying away.
var _time: float = 0.0
var _wind := Vector3(0.25, 0, 0.05)


func _ready() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(0.09, 0.09)  # Round now (was a square pixel), so a bit bigger.
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/ash.gdshader")
	quad.material = material
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = quad
	multimesh.instance_count = COUNT
	for i in COUNT:
		_pos.append(Vector3(randf_range(-HALF_WIDTH, HALF_WIDTH), randf_range(0.0, HEIGHT), randf_range(FAR_Z, NEAR_Z)))
		_fall.append(randf_range(0.12, 0.35))
		_sway.append(randf() * TAU)
		_size.append(randf_range(0.7, 1.6))
		_kick.append(Vector3.ZERO)
		var color: Color
		if randf() < EMBER_SHARE:
			color = Color(1.0, randf_range(0.45, 0.65), 0.2, 1.0)  # Alpha 1 = ember (unlit).
		elif randf() < 0.3:
			color = Color(0.2, 0.18, 0.16, 0.5)  # Dark soot.
		else:
			var g := randf_range(0.7, 0.95)
			color = Color(g, g * 0.95, g * 0.85, 0.5)  # Pale ash.
		multimesh.set_instance_color(i, color)
	# Flakes are spread over a big box; never cull them by the mesh's tiny bounds.
	custom_aabb = AABB(Vector3(-HALF_WIDTH, -1, FAR_Z), Vector3(HALF_WIDTH * 2.0, HEIGHT + 2.0, NEAR_Z - FAR_Z))
	_update(0.0, 0.0)


func _process(delta: float) -> void:
	_update(delta, 0.0)


## The ground moved `step` metres toward the camera (World, while marching).
func advance(step: float) -> void:
	_update(0.0, step)


## A gust blasting up out of the ground at `at` (World space): flakes within
## `radius` are thrown up and outward, then settle again.
func gust(at: Vector3, radius: float, strength: float) -> void:
	var centre := to_local(at)
	for i in COUNT:
		var flat := Vector2(_pos[i].x - centre.x, _pos[i].z - centre.z)
		var d := flat.length()
		if d < radius:
			var k := strength * (1.0 - d / radius)
			var out := flat.normalized() if d > 0.01 else Vector2.RIGHT
			_kick[i] += Vector3(out.x * k * 0.6, k * randf_range(0.8, 1.3), out.y * k * 0.6)


## The ground slid `dx` metres sideways (World, following a bend in the road).
func shift(dx: float) -> void:
	if dx != 0.0:
		_update(0.0, 0.0, dx)


func _update(delta: float, step: float, dx: float = 0.0) -> void:
	_time += delta
	for i in COUNT:
		var p := _pos[i]
		p.y -= _fall[i] * delta
		p += _wind * delta
		if _kick[i] != Vector3.ZERO:
			p += _kick[i] * delta
			_kick[i] *= exp(-1.4 * delta)
			if _kick[i].length_squared() < 0.0004:
				_kick[i] = Vector3.ZERO
		p.z += step
		p.x += dx
		if p.x < -HALF_WIDTH:
			p.x += HALF_WIDTH * 2.0
		if p.y < 0.0:
			p.y += HEIGHT
		elif p.y > HEIGHT:
			p.y -= HEIGHT
		if p.z > NEAR_Z:
			p.z -= NEAR_Z - FAR_Z
		if p.x > HALF_WIDTH:
			p.x -= HALF_WIDTH * 2.0
		_pos[i] = p
		var sway := Vector3(sin(_time * 0.9 + _sway[i]) * 0.25, 0, cos(_time * 0.7 + _sway[i]) * 0.15)
		multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * _size[i]), p + sway))
