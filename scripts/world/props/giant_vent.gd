class_name GiantVent
extends PropBase
## The giant vent (Jacob's sketch): a huge round shaft in the ground that the
## road swerves around. A thick rusted ring with big bolts in a broken concrete
## collar, meat creeping over the rim, bones and cables hanging in. Inside: a
## radial grate, a huge fan turning below it, ribbed walls going down to a dim
## orange heat glow (`shaders/vent_shaft.gdshader`; the ground shader leaves a
## hole for it). A steady column of thick smoke rises; every 4–8 s the fan spins
## up and a gust blasts out (a burst of smoke, sparks, the glow flaring, and
## `gusted` so World can swirl the ash), then winds down. No sound yet.
## Its centre is the shaft's centre. Call `setup()` before adding it.

signal gusted(at: Vector3)

const RADIUS := 4.5
const DEPTH := 12.0
## Fan turn speed (radians per second) idling and at the top of a gust.
const IDLE_SPIN := 0.5
const GUST_SPIN := 5.0

var _fan: Node3D
var _shaft_mat: ShaderMaterial
var _gust_smoke: CPUParticles3D
var _spin: float = IDLE_SPIN
var _next_gust: float = 2.0
var _gust_time: float = -1.0  # Seconds into the running gust (< 0 = none).


func setup(p_seed: int) -> void:
	_rng.seed = p_seed


func _ready() -> void:
	_next_gust = _rng.randf_range(1.5, 4.0)
	_build_shaft()
	_build_rim()
	_build_grate()
	_build_fan()
	_build_growth()
	_build_smoke()


func _process(delta: float) -> void:
	_tick_sparks(delta)
	var z := global_position.z - Mood.focus.z  # Relative to the character.
	if z < -60.0 or z > 15.0:
		return
	_next_gust -= delta
	if _next_gust <= 0.0 and _gust_time < 0.0:
		_gust_time = 0.0
		_next_gust = _rng.randf_range(4.0, 8.0)
	var target := IDLE_SPIN
	if _gust_time >= 0.0:
		_gust_time += delta
		# Spin up for 0.8 s, blast, then wind down over ~2 s.
		target = GUST_SPIN if _gust_time < 1.4 else IDLE_SPIN
		if _gust_time >= 0.8 and _gust_time - delta < 0.8:
			_blast()
		if _gust_time > 3.5:
			_gust_time = -1.0
	_spin = move_toward(_spin, target, delta * (6.0 if target > _spin else 2.0))
	_fan.rotation.y += _spin * delta
	_shaft_mat.set_shader_parameter("glow", clampf((_spin - IDLE_SPIN) / (GUST_SPIN - IDLE_SPIN), 0.0, 1.0))


func _blast() -> void:
	_gust_smoke.restart()
	for i in 3:
		var a := _rng.randf() * TAU
		var r := _rng.randf_range(0.5, RADIUS - 0.8)
		FX.spawn_spark(self, Vector3(cos(a) * r, -0.4, sin(a) * r), Vector3.UP)
	gusted.emit(global_position)


# --- Building ---

## The shaft: an open cylinder going down (its inside drawn) with the glow at the bottom.
func _build_shaft() -> void:
	var tube := CylinderMesh.new()
	tube.top_radius = RADIUS
	tube.bottom_radius = RADIUS
	tube.height = DEPTH
	tube.radial_segments = 32
	tube.rings = 1
	tube.cap_top = false
	_shaft_mat = ShaderMaterial.new()
	_shaft_mat.shader = preload("res://shaders/vent_shaft.gdshader")
	_shaft_mat.set_shader_parameter("depth", DEPTH)
	_mesh_on(self, tube, _shaft_mat, Vector3(0, -DEPTH * 0.5, 0), Vector3.ONE)


## A circle path round the shaft at `radius` and height `y`.
func _circle(radius: float, y: float, points: int = 40) -> PackedVector3Array:
	var path := PackedVector3Array()
	for i in points + 1:
		var a := TAU * i / points
		path.append(Vector3(cos(a) * radius, y, sin(a) * radius))
	return path


func _tube(path: PackedVector3Array, r: float, material: Material) -> void:
	var radii := PackedFloat32Array()
	radii.resize(path.size())
	radii.fill(r)
	_mesh_on(self, PropMesh.sweep(path, radii, 8, PackedColorArray(), false), material, Vector3.ZERO, Vector3.ONE)


## The rim: a thick rusted ring with bolts, an inner lip, a broken concrete collar.
func _build_rim() -> void:
	_tube(_circle(RADIUS + 0.1, 0.15), 0.38, _mat("metal"))
	_tube(_circle(RADIUS - 0.2, -0.35), 0.16, _mat("chitin"))
	for i in 18:
		var a := TAU * i / 18.0
		var bolt := BoxMesh.new()
		bolt.size = Vector3(0.16, 0.14, 0.16)
		var mi := _mesh_on(self, bolt, _mat("chitin"), Vector3(cos(a), 0, sin(a)) * (RADIUS + 0.1) + Vector3(0, 0.52, 0), Vector3.ONE)
		mi.rotation.y = -a
	for i in 12:
		if _rng.randf() < 0.3:
			continue  # Broken away.
		var a := TAU * (i + _rng.randf_range(-0.2, 0.2)) / 12.0
		var size := Vector3(_rng.randf_range(1.2, 2.0), _rng.randf_range(0.3, 0.6), _rng.randf_range(0.8, 1.3))
		var at := Vector3(cos(a), 0, sin(a)) * (RADIUS + 1.0)
		var chunk := _mesh_on(self, PropMesh.dented_box(size, _rng, 3, 0.08, 5), _mat("concrete"), at + Vector3(0, size.y * 0.3 - 0.1, 0), Vector3.ONE)
		chunk.rotation = Vector3(_rng.randf_range(-0.15, 0.15), -a + PI * 0.5, _rng.randf_range(-0.15, 0.15))


## A radial grate just under the rim, some bars bent or gone.
func _build_grate() -> void:
	var y := -0.7
	for i in 10:
		if _rng.randf() < 0.2:
			continue
		var a := TAU * i / 10.0
		var bar := BoxMesh.new()
		bar.size = Vector3(RADIUS - 0.3, 0.14, 0.18)
		var mi := _mesh_on(self, bar, _mat("metal"), Vector3(cos(a), 0, sin(a)) * (RADIUS - 0.3) * 0.5 + Vector3(0, y, 0), Vector3.ONE)
		mi.rotation = Vector3(0, -a, _rng.randf_range(-0.12, 0.12) if _rng.randf() < 0.3 else 0.0)
	_tube(_circle(RADIUS * 0.55, y, 28), 0.09, _mat("metal"))
	_blob(Vector3(0.7, 0.3, 0.7), _mat("chitin"), Vector3(0, y, 0))


## The fan a few metres down: a hub and six pitched blades.
func _build_fan() -> void:
	_fan = Node3D.new()
	_fan.position.y = -3.2
	add_child(_fan)
	var hub := CylinderMesh.new()
	hub.top_radius = 0.7
	hub.bottom_radius = 0.8
	hub.height = 0.6
	_mesh_on(_fan, hub, _mat("chitin"), Vector3.ZERO, Vector3.ONE)
	for i in 6:
		var a := TAU * i / 6.0
		var arm := Node3D.new()
		arm.rotation.y = a
		_fan.add_child(arm)
		var blade := BoxMesh.new()
		blade.size = Vector3(RADIUS - 1.0, 0.08, 1.3)
		var mi := _mesh_on(arm, blade, _mat("metal"), Vector3((RADIUS - 1.0) * 0.5 + 0.6, 0, 0), Vector3.ONE)
		mi.rotation.x = 0.5  # Pitch.
		if _rng.randf() < 0.25:
			mi.scale.x = _rng.randf_range(0.55, 0.8)  # A blade snapped short.


## Meat creeping over the rim and drooping in, cables and bones hanging into the shaft.
func _build_growth() -> void:
	for i in _rng.randi_range(10, 16):
		var a := _rng.randf() * TAU
		var at := Vector3(cos(a), 0, sin(a)) * (RADIUS + _rng.randf_range(-0.1, 0.9)) + Vector3(0, 0.3, 0)
		_blob(Vector3(0.9, 0.5, 0.8) * _rng.randf_range(0.6, 1.4), _mat("flesh"), at)
	for i in 3:
		var a := _rng.randf() * TAU
		_mound(Vector3(cos(a), 0, sin(a)) * (RADIUS + 1.8), _rng.randf_range(0.8, 1.3))
	for i in _rng.randi_range(3, 5):  # Meat drooping over the lip.
		var a := _rng.randf() * TAU
		var from := Vector3(cos(a), 0, sin(a)) * (RADIUS + 0.2) + Vector3(0, 0.4, 0)
		var to := Vector3(cos(a), 0, sin(a)) * (RADIUS - 0.4) + Vector3(0, -_rng.randf_range(1.0, 2.5), 0)
		_strand(from, to, 0.18, -0.3)
	for i in _rng.randi_range(3, 5):  # Cables hanging in, one sparking.
		var a := _rng.randf() * TAU
		var from := Vector3(cos(a), 0, sin(a)) * (RADIUS + 0.1) + Vector3(0, 0.5, 0)
		var tip := Vector3(cos(a), 0, sin(a)) * (RADIUS - 0.9) + Vector3(0, -_rng.randf_range(1.5, 3.0), 0)
		_loose_cable(from, (from + tip) * 0.5 + Vector3(0, 0.2, 0), tip, 0.05, i == 0)
	for i in 2:  # Ribs jutting from the collar.
		var a := _rng.randf() * TAU
		var base := Vector3(cos(a), 0, sin(a)) * (RADIUS + 1.4)
		var rib := PropMesh.horn(base, (Vector3(-cos(a), 1.2, -sin(a))).normalized(), Vector3(-cos(a), 0, -sin(a)),
				_rng.randf_range(1.5, 2.5), 0.14, 0.7)
		_mesh_on(self, rib, _mat("old_bone"), Vector3.ZERO, Vector3.ONE)


## The steady smoke column and the gust burst.
func _build_smoke() -> void:
	var column := _smoke(40, 6.0, 1.2, 2.4, 0.6, 1.0, 1.8)
	column.emitting = true
	_gust_smoke = _smoke(60, 3.2, 5.0, 9.0, 0.85, 1.2, 2.2)
	_gust_smoke.one_shot = true
	_gust_smoke.explosiveness = 0.85
	_gust_smoke.spread = 26.0


func _smoke(amount: int, lifetime: float, speed_min: float, speed_max: float, alpha: float,
		size_min: float, size_max: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.local_coords = true
	var puff := SmokeVent.puff_mesh().duplicate() as QuadMesh  # Same look, much bigger.
	puff.size = Vector2(1.6, 1.6)
	p.mesh = puff
	p.amount = amount
	p.lifetime = lifetime
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = RADIUS * 0.55
	p.direction = Vector3.UP
	p.spread = 12.0
	p.initial_velocity_min = speed_min
	p.initial_velocity_max = speed_max
	p.damping_min = 0.6
	p.damping_max = 1.2
	p.gravity = Vector3(0.3, 0.2, -0.15)
	p.angle_min = 0.0
	p.angle_max = 360.0
	p.scale_amount_min = size_min
	p.scale_amount_max = size_max
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.4))
	grow.add_point(Vector2(0.5, 0.85))
	grow.add_point(Vector2(1.0, 1.0))
	p.scale_amount_curve = grow
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.3, 0.27, 0.23, 0.0))
	ramp.set_color(1, Color(0.52, 0.48, 0.41, 0.0))
	ramp.add_point(0.08, Color(0.3, 0.27, 0.23, alpha))
	ramp.add_point(0.55, Color(0.45, 0.41, 0.35, alpha * 0.7))
	p.color_ramp = ramp
	p.position.y = -0.8
	add_child(p)
	return p
