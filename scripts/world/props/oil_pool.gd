class_name OilPool
extends MeshInstance3D
## A pool of black machine oil on the ground (`shaders/oil.gdshader`): glossy,
## still, drifting rainbow film, a soaked rim and splatters. If something drips
## into it (`set_drip`), rings spread from where the drops land.
## Its own material copy, so every pool gets its own shape.

const SHADER := preload("res://shaders/oil.gdshader")


## `pool_size` in metres (the plane; the pool fills most of it).
func _init(pool_size: Vector2 = Vector2(2, 2), pool_seed: float = 0.0) -> void:
	var plane := PlaneMesh.new()
	plane.size = pool_size
	mesh = plane
	var material := ShaderMaterial.new()
	material.shader = SHADER
	material.set_shader_parameter("size", pool_size)
	material.set_shader_parameter("seed", fmod(pool_seed, 97.0))
	material_override = material
	position.y = 0.02  # Just above the ground (blood splats sit at 0.015).


## Rings spread from `at` (the pool's own space, metres) every `period` seconds.
func set_drip(at: Vector2, period: float) -> void:
	var material := material_override as ShaderMaterial
	material.set_shader_parameter("drip", at)
	material.set_shader_parameter("drip_on", 1.0)
	material.set_shader_parameter("drip_period", period)


## Black oil drops falling from `at` (in `parent`'s space), `per_second` of them.
static func spawn_drip(parent: Node3D, at: Vector3, dir: Vector3, per_second: float) -> CPUParticles3D:
	var drip := CPUParticles3D.new()
	drip.local_coords = true
	drip.mesh = FX.blood_drop_mesh()
	drip.lifetime = 0.7
	drip.amount = maxi(1, int(ceil(per_second * drip.lifetime)))
	drip.direction = dir
	drip.spread = 15.0
	drip.initial_velocity_min = 0.1
	drip.initial_velocity_max = 0.5
	drip.gravity = Vector3(0, -12, 0)
	drip.scale_amount_min = 0.7
	drip.scale_amount_max = 1.3
	var ramp := Gradient.new()  # Black, with a few drops catching a cold glint.
	ramp.set_color(0, Color(0.02, 0.02, 0.025))
	ramp.set_color(1, Color(0.35, 0.38, 0.4))
	ramp.add_point(0.8, Color(0.03, 0.03, 0.035))
	drip.color_initial_ramp = ramp
	drip.color = Color.WHITE
	drip.position = at
	parent.add_child(drip)
	return drip
