class_name FloorCable
extends PropBase
## Loose cables lying on the concrete: snaking in from the growth at one side,
## or (`crossing`) running right across the road (the character and enemies
## just walk over them). Some end cut, frayed and sparking. Where they run into
## the growth, flesh has crept over them. Call `setup()` before adding it.

## +1 = starts on the right of the road, -1 = left.
var side: float = 1.0
var crossing: bool = false


func setup(p_side: float, p_seed: int, p_crossing: bool) -> void:
	side = p_side
	crossing = p_crossing
	_rng.seed = p_seed


func _ready() -> void:
	var count := _rng.randi_range(1, 3)  # Cables often run in a loose bundle.
	var start_x := side * _rng.randf_range(7.0, 10.0)
	var end_x := -side * _rng.randf_range(6.0, 10.0) if crossing else side * _rng.randf_range(0.6, 3.5)
	var slant := _rng.randf_range(-2.5, 2.5)
	for i in count:
		_cable(start_x, end_x, slant, Vector2(_rng.randf_range(-0.15, 0.15), i * 0.12), not crossing and _rng.randf() < 0.6)


func _process(delta: float) -> void:
	_tick_sparks(delta)


## One cable from x = `x0` to `x1` (z drifts by `slant` metres on the way),
## wandering in lazy bends; `cut` = it ends frayed and sparking.
func _cable(x0: float, x1: float, slant: float, jitter: Vector2, cut: bool) -> void:
	var thick := _rng.randf_range(0.025, 0.05)
	var length := absf(x1 - x0)
	var steps := int(length * 4.0) + 2
	var f1 := _rng.randf_range(0.2, 0.5)
	var f2 := _rng.randf_range(0.7, 1.4)
	var ph := _rng.randf() * TAU
	var amp := _rng.randf_range(0.3, 0.9)
	var path := PackedVector3Array()
	var radii := PackedFloat32Array()
	for i in steps + 1:
		var t := float(i) / steps
		var x := lerpf(x0, x1, t)
		var z := slant * t + jitter.x + jitter.y + amp * sin(x * f1 + ph) + 0.2 * sin(x * f2 + ph * 2.0)
		# Lies flat, now and then lifting over a lump.
		var y := thick + maxf(0.0, sin(x * 1.7 + ph * 3.0) - 0.85) * 0.5
		path.append(Vector3(x, y, z))
		radii.append(thick)
	_mesh_on(self, PropMesh.sweep(path, radii, 5), _cable_mat(), Vector3.ZERO, Vector3.ONE)
	if cut:
		var tip := path[path.size() - 1]
		var dir := (tip - path[path.size() - 2]).normalized()
		for k in 3:
			var strand := PropMesh.horn(tip, (dir + _rand_dir() * 0.6).normalized(), _rand_dir(),
					thick * _rng.randf_range(2.0, 4.0), thick * 0.35, 0.3)
			_mesh_on(self, strand, _mat("copper"), Vector3.ZERO, Vector3.ONE)
		if _rng.randf() < 0.5:
			_add_spark(tip, (dir + Vector3.UP * 0.6).normalized())
	# Flesh grown over it out in the growth.
	for i in path.size():
		if absf(path[i].x) > 5.0 and _rng.randf() < 0.25:
			var s := _rng.randf_range(0.12, 0.3)
			_blob(Vector3(s * 1.4, s * 0.5, s), _mat("flesh"), path[i])
