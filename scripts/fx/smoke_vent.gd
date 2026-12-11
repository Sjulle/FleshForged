class_name SmokeVent
extends Node3D
## Smoke from a broken machine vent or port: a thin steady wisp, plus a thick
## "cough" now and then (sometimes with a spark, as if something shorted).
## Chunky pixel puffs, dark grey to dusty ochre, rising, swelling, drifting a
## little sideways and fading into the fog. Particles use local coords, so the
## smoke slides with the prop (the ground). Add as a child of a prop.

## 0..1: how thick the smoke is (puff size and amount).
var strength: float = 1.0
## Sideways drift (metres per second², world-ish; the prop is barely rotated).
var drift := Vector3(0.35, 0.0, -0.15)

var _wisp: CPUParticles3D
var _cough: CPUParticles3D
var _next_cough: float = 0.0

static var _puff_mesh: QuadMesh


func _ready() -> void:
	_next_cough = randf_range(0.5, 4.0)
	_wisp = _emitter(int(lerpf(6.0, 14.0, strength)), 2.6, 0.4, 0.8, 0.55)
	_wisp.emitting = true
	_cough = _emitter(int(lerpf(10.0, 22.0, strength)), 2.2, 1.0, 2.2, 0.8)
	_cough.one_shot = true
	_cough.explosiveness = 0.75
	_cough.emitting = false


func _process(delta: float) -> void:
	_next_cough -= delta
	if _next_cough <= 0.0:
		_cough.restart()
		if randf() < 0.25:
			FX.spawn_spark(self, Vector3.ZERO, Vector3.UP)
		_next_cough = randf_range(2.0, 6.5)


func _emitter(amount: int, lifetime: float, speed_min: float, speed_max: float, alpha: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.local_coords = true
	p.mesh = puff_mesh()
	p.amount = amount
	p.lifetime = lifetime
	p.direction = Vector3.UP
	p.spread = 18.0
	p.initial_velocity_min = speed_min
	p.initial_velocity_max = speed_max
	p.damping_min = 0.4
	p.damping_max = 0.9
	p.gravity = Vector3(0, 0.25, 0) + drift
	p.angle_min = 0.0
	p.angle_max = 360.0
	var size := lerpf(0.7, 1.2, strength)
	p.scale_amount_min = size * 0.8
	p.scale_amount_max = size * 1.3
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.35))
	grow.add_point(Vector2(0.4, 0.8))
	grow.add_point(Vector2(1.0, 1.0))
	p.scale_amount_curve = grow
	var ramp := Gradient.new()  # Dark soot at the vent, lifting toward the dusty fog colour.
	ramp.set_color(0, Color(0.1, 0.09, 0.08, 0.0))
	ramp.set_color(1, Color(0.3, 0.26, 0.2, 0.0))
	ramp.add_point(0.08, Color(0.1, 0.09, 0.08, alpha))
	ramp.add_point(0.5, Color(0.2, 0.18, 0.15, alpha * 0.7))
	p.color_ramp = ramp
	add_child(p)
	return p


## A soft billowing puff (64x64: a cloud of lumps, lit from the upper left, soft
## edged), billboarded, tinted by the particle.
static func puff_mesh() -> QuadMesh:
	if _puff_mesh == null:
		var size := 64
		var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
		var noise := FastNoiseLite.new()
		noise.seed = 23
		noise.frequency = 0.09
		noise.fractal_octaves = 3
		for y in size:
			for x in size:
				var d := (Vector2(x + 0.5, y + 0.5) - Vector2(32, 32)) / 30.0
				var n := noise.get_noise_2d(x, y)  # -1..1: lumps.
				var a := (1.0 - smoothstep(0.45, 1.0, d.length() - n * 0.25)) * clampf(0.75 + n * 0.5, 0.0, 1.0)
				var lit := clampf(0.86 - (d.x + d.y) * 0.18 + n * 0.12, 0.6, 1.05)
				img.set_pixel(x, y, Color(lit, lit, lit, a))
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		material.vertex_color_use_as_albedo = true
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
		material.albedo_texture = ImageTexture.create_from_image(img)
		_puff_mesh = QuadMesh.new()
		_puff_mesh.size = Vector2(0.5, 0.5)
		_puff_mesh.material = material
	return _puff_mesh
