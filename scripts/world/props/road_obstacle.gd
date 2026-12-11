class_name RoadObstacle
extends PropBase
## Something lying right across the road at about knee height, that the
## character vaults over (World triggers `Player.vault` as it reaches the feet;
## enemies never stand on it). Wider than the road, so it runs out into the
## growth on both sides. Kinds:
## - SPINE: a fallen spine pipe, chitin sections with sinew joints and hooks, half sunk.
## - ROOT: a fat lumpy root of meat arching across, smaller roots gripping the ground.
## - PIPE: a rusted pipe on broken supports, flanged, cracked and leaking oil,
##   cables wrapped round it, meat grown over its ends.
## Call `setup()` before adding it.

enum Kind { SPINE, ROOT, PIPE }

## How far it reaches either side of the road's centre.
const HALF_WIDTH := 8.0

var kind: Kind = Kind.SPINE
## Has World already made the character vault over it?
var vaulted: bool = false

var _curve := PackedVector3Array()


func setup(p_seed: int, p_kind: int = -1) -> void:
	_rng.seed = p_seed
	kind = (p_kind if p_kind >= 0 else _rng.randi() % 3) as Kind


func _ready() -> void:
	_curve = _centre_line()
	match kind:
		Kind.SPINE:
			_build_spine()
		Kind.ROOT:
			_build_root()
		Kind.PIPE:
			_build_pipe()


func _process(delta: float) -> void:
	_tick_sparks(delta)


## The centre line from one side to the other: slanted a little, bowed, and
## dipping into the ground out at the ends.
func _centre_line() -> PackedVector3Array:
	var slant := _rng.randf_range(-0.25, 0.25)
	var bow := _rng.randf_range(-0.6, 0.6)
	var ph := _rng.randf() * TAU
	var line := PackedVector3Array()
	for i in 33:
		var t := float(i) / 32.0
		var x := lerpf(-HALF_WIDTH, HALF_WIDTH, t)
		var z := x * slant + bow * (1.0 - pow(x / HALF_WIDTH, 2.0)) + 0.15 * sin(x * 0.8 + ph)
		var y := 0.0  # Height of the centre line; each kind adds its own.
		line.append(Vector3(x, y, z))
	return line


## Height above the ground: full across the road, sinking into the growth far out.
func _height(x: float, top: float) -> float:
	return top * (1.0 - smoothstep(4.0, HALF_WIDTH, absf(x))) + 0.05


func _build_spine() -> void:
	var r := _rng.randf_range(0.26, 0.32)
	var path := PackedVector3Array()
	for p in _curve:
		path.append(Vector3(p.x, _height(p.x, 0.5 - r * 0.2) - r * 0.35, p.z))
	var step := r * 1.6
	var count := int(HALF_WIDTH * 2.0 / step)
	for k in count:
		var t := (k + 0.5) / count
		var at := _at_t(path, t)
		var tangent := (_at_t(path, t + 0.01) - _at_t(path, t - 0.01)).normalized()
		var pivot := Node3D.new()
		pivot.position = at
		pivot.basis = PropMesh.basis_along(tangent) * Basis(Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1)).normalized(), _rng.randf_range(-0.12, 0.12))
		add_child(pivot)
		var girth := r * _rng.randf_range(0.86, 1.1)
		var body := _mesh_on(pivot, PropMesh.vertebra(_rng), _mat("chitin"), Vector3.ZERO, Vector3(girth, step * 0.85, girth))
		body.rotation.y = _rng.randf() * TAU
		_mesh_on(pivot, PropMesh.joint(), _mat("flesh"), Vector3(0, step * 0.5, 0), Vector3(r * 0.9, step * 0.4, r * 0.9))
		if _rng.randf() < 0.45:  # A hook off the top or a rib curling down to the ground.
			var up := (Vector3.UP + Vector3(0, 0, _rng.randf_range(-0.8, 0.8))).normalized()
			var local_up := pivot.basis.inverse() * up
			var hook := PropMesh.horn(local_up * r * 0.9, local_up, pivot.basis.inverse() * Vector3(0, -0.3, _rng.randf_range(-1, 1)).normalized(),
					r * _rng.randf_range(0.8, 1.8), r * 0.2, _rng.randf_range(0.3, 0.8), _rand_dir())
			_mesh_on(pivot, hook, _mat("bone"), Vector3.ZERO, Vector3.ONE)
	_ends()


func _build_root() -> void:
	var r := _rng.randf_range(0.24, 0.3)
	var path := PackedVector3Array()
	var radii := PackedFloat32Array()
	var ph := _rng.randf() * TAU
	for p in _curve:
		var y := _height(p.x, 0.48 - r) - r * 0.3 + 0.08 * sin(p.x * 1.3 + ph)
		path.append(Vector3(p.x, y, p.z))
		radii.append(r * (1.0 + 0.25 * sin(p.x * 2.1 + ph) + 0.12 * sin(p.x * 5.3)))
	var lumps := func(ring: int, angle: float) -> float:
		return 1.0 + 0.12 * sin(angle * 3.0 + ring * 0.9) + 0.07 * sin(angle * 5.0 - ring * 1.7)
	_mesh_on(self, PropMesh.sweep(path, radii, 10, PackedColorArray(), true, lumps), _mat("flesh"), Vector3.ZERO, Vector3.ONE)
	# Small roots gripping the ground, a few wounds and blisters along it.
	for i in _rng.randi_range(5, 9):
		var t := _rng.randf()
		var from := _at_t(path, t)
		var side := -1.0 if _rng.randf() < 0.5 else 1.0
		var to := from + Vector3(_rng.randf_range(-0.4, 0.4), 0, side * _rng.randf_range(0.5, 1.2))
		to.y = -0.05
		_strand(from + Vector3(0, 0, side * r * 0.6), to, r * _rng.randf_range(0.25, 0.4), -0.1)
	for i in _rng.randi_range(3, 6):
		var at := _at_t(path, _rng.randf()) + Vector3(0, r * 0.8, 0)
		var s := r * _rng.randf_range(0.5, 0.9)
		_blob(Vector3(s, s * 0.8, s), _mat("wound") if _rng.randf() < 0.5 else _mat("pus"), at)
	_ends()


func _build_pipe() -> void:
	var r := _rng.randf_range(0.18, 0.24)
	var path := PackedVector3Array()
	var radii := PackedFloat32Array()
	var top := 0.5 - r
	for p in _curve:
		path.append(Vector3(p.x, _height(p.x, top), p.z))
		radii.append(r)
	_mesh_on(self, PropMesh.sweep(path, radii, 10), _mat("metal"), Vector3.ZERO, Vector3.ONE)
	# Flanges every ~2 m, broken supports under it.
	var length := HALF_WIDTH * 2.0
	var flanges := int(length / 2.0)
	for k in flanges:
		var t := (k + 0.5) / flanges
		var at := _at_t(path, t)
		var tangent := (_at_t(path, t + 0.01) - _at_t(path, t - 0.01)).normalized()
		var ring := TorusMesh.new()
		ring.inner_radius = r * 0.95
		ring.outer_radius = r * 1.3
		ring.rings = 12
		ring.ring_segments = 4
		var mi := _mesh_on(self, ring, _mat("metal"), at, Vector3.ONE)
		mi.basis = PropMesh.basis_along(tangent)
		if _rng.randf() < 0.5 and at.y > 0.2:  # A bent support leg.
			var leg := BoxMesh.new()
			leg.size = Vector3(0.08, at.y, 0.08)
			var lm := _mesh_on(self, leg, _mat("metal"), Vector3(at.x, at.y * 0.5, at.z), Vector3.ONE)
			lm.rotation = Vector3(_rng.randf_range(-0.25, 0.25), 0, _rng.randf_range(-0.25, 0.25))
	# A crack leaking oil onto the road, near the middle.
	var crack_t := _rng.randf_range(0.38, 0.62)
	var crack := _at_t(path, crack_t)
	_blob(Vector3(r * 0.5, r * 0.3, r * 0.5), _mat("hole"), crack + Vector3(0, -r * 0.6, r * 0.5))
	var drip_from := crack + Vector3(0, -r * 0.9, r * 0.3)
	OilPool.spawn_drip(self, drip_from, Vector3.DOWN, 2.5)
	var pool := OilPool.new(Vector2(_rng.randf_range(1.6, 2.4), _rng.randf_range(1.2, 1.8)), _rng.randf() * 97.0)
	pool.position = Vector3(drip_from.x + 0.3, pool.position.y, drip_from.z + 0.5)
	pool.set_drip(Vector2(-0.3, -0.5), 1.1)
	add_child(pool)
	SoundSpot.add(self, &"drip", Vector3(drip_from.x, 0, drip_from.z), Vector2(0.6, 1.8))
	# Cables wrapped round it, one cut and sparking.
	for i in _rng.randi_range(1, 2):
		var t0 := _rng.randf_range(0.1, 0.6)
		var cable := PackedVector3Array()
		var cr := PackedFloat32Array()
		var turns := _rng.randf_range(2.0, 4.0)
		for k in 25:
			var t := t0 + k / 24.0 * 0.3
			var at := _at_t(path, t)
			var a := k / 24.0 * turns * TAU
			cable.append(at + Vector3(0, cos(a), sin(a)) * r * 1.15)
			cr.append(0.03)
		_mesh_on(self, PropMesh.sweep(cable, cr, 5), _cable_mat(), Vector3.ZERO, Vector3.ONE)
	var spark_at := _at_t(path, _rng.randf_range(0.3, 0.7)) + Vector3(0, r * 1.1, 0)
	_add_spark(spark_at, Vector3.UP)
	_ends()


## Meat swallowing both ends out in the growth.
func _ends() -> void:
	for s in [-1.0, 1.0]:
		for i in _rng.randi_range(3, 5):
			var x: float = s * _rng.randf_range(4.5, HALF_WIDTH)
			var at := Vector3(x, 0, _at_x_z(x))
			var size := _rng.randf_range(0.5, 1.0)
			_blob(Vector3(size * 1.3, size * 0.6, size), _mat("flesh"), at)


func _at_t(path: PackedVector3Array, t: float) -> Vector3:
	var f := clampf(t, 0.0, 1.0) * (path.size() - 1)
	var k := mini(int(f), path.size() - 2)
	return path[k].lerp(path[k + 1], f - k)


func _at_x_z(x: float) -> float:
	return _at_t(_curve, (x + HALF_WIDTH) / (HALF_WIDTH * 2.0)).z


## Where it crosses the road's centre line (local z), for timing the vault.
func centre_z() -> float:
	return _at_x_z(0.0) if not _curve.is_empty() else 0.0
