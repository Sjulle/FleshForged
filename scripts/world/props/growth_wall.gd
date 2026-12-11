class_name GrowthWall
extends PropBase
## A bank of meat pushing in from one side of the road for a narrow section
## (World squeezes the road to ~3.5 m with one on each side): a long lumpy
## swollen ridge of flesh, half sunk, tapering in at both ends, with wreckage
## swallowed in it (machine corners, a spine's hooks), tumours, wounds and pus
## sacs, and sinew strands reaching out onto the road. Call `setup()` first.

## +1 = right of the road, -1 = left.
var side: float = 1.0
## Metres along the road (centred on the prop).
var length: float = 14.0
## Distance from the centre to the wall's inner edge, at its fullest.
var inner: float = 1.8


func setup(p_side: float, p_seed: int, p_length: float, p_inner: float = 1.8) -> void:
	side = p_side
	length = p_length
	inner = p_inner
	_rng.seed = p_seed


func _ready() -> void:
	var steps := int(length * 3.0)
	var r_max := _rng.randf_range(1.0, 1.4)
	var ph1 := _rng.randf() * TAU
	var ph2 := _rng.randf() * TAU
	var path := PackedVector3Array()
	var radii := PackedFloat32Array()
	for i in steps + 1:
		var t := float(i) / steps
		var z := lerpf(length * 0.5, -length * 0.5, t)
		var full := smoothstep(0.0, 0.2, t) * (1.0 - smoothstep(0.8, 1.0, t))
		var r := r_max * (0.35 + 0.65 * full) * (1.0 + 0.15 * sin(z * 1.3 + ph1) + 0.1 * sin(z * 3.1 + ph2))
		# Inner edge creeps in and out a little; at the ends it pulls back to the side.
		var edge := inner + 0.25 * sin(z * 0.9 + ph2) + (1.0 - full) * 1.5
		path.append(Vector3(side * (edge + r), -r * 0.35, z))
		radii.append(r)
	var lumps := func(ring: int, angle: float) -> float:
		return 1.0 + 0.16 * sin(angle * 3.0 + ring * 0.7 + ph1) + 0.09 * sin(angle * 6.0 - ring * 1.3)
	_mesh_on(self, PropMesh.sweep(path, radii, 12, PackedColorArray(), true, lumps), _mat("flesh"), Vector3.ZERO, Vector3.ONE)

	# Tumours, wounds, pus sacs on top and the road-facing side.
	for i in int(length * 1.6):
		var k := _rng.randi_range(2, steps - 2)
		var ang := _rng.randf_range(-0.2, 1.4)  # From the top round toward the road.
		var r: float = radii[k]
		var n := Vector3(-side * sin(ang), cos(ang), 0)
		var s := _rng.randf_range(0.2, 0.55)
		var roll := _rng.randf()
		var mat := _mat("pus") if roll < 0.15 else (_mat("wound") if roll < 0.35 else _mat("flesh"))
		_blob(Vector3(s, s * 0.8, s), mat, path[k] + n * r * 0.9)
	# Swallowed wreckage: machine corners and bone hooks poking out.
	for i in _rng.randi_range(2, 4):
		var k := _rng.randi_range(3, steps - 3)
		var r: float = radii[k]
		var box := PropMesh.dented_box(Vector3(_rng.randf_range(0.6, 1.1), _rng.randf_range(0.5, 0.9), _rng.randf_range(0.6, 1.1)), _rng, 3, 0.1, 4)
		var mi := _mesh_on(self, box, _mat("metal") if _rng.randf() < 0.6 else _mat("paint"), path[k] + Vector3(-side * r * 0.3, r * 0.55, 0), Vector3.ONE)
		mi.rotation = Vector3(_rng.randf_range(-0.6, 0.6), _rng.randf() * TAU, _rng.randf_range(-0.6, 0.6))
	for i in _rng.randi_range(3, 6):
		var k := _rng.randi_range(2, steps - 2)
		var r: float = radii[k]
		var out := Vector3(-side * _rng.randf_range(0.2, 0.8), 1.0, _rng.randf_range(-0.4, 0.4)).normalized()
		var hook := PropMesh.horn(path[k] + out * r * 0.8, out, Vector3(-side, -0.5, 0).normalized(),
				_rng.randf_range(0.6, 1.4), _rng.randf_range(0.07, 0.12), _rng.randf_range(0.4, 0.9), _rand_dir())
		_mesh_on(self, hook, _mat("bone"), Vector3.ZERO, Vector3.ONE)
	# Sinew strands reaching out onto the road.
	for i in int(length * 0.5):
		var k := _rng.randi_range(2, steps - 2)
		var r: float = radii[k]
		var from := path[k] + Vector3(-side * r * 0.7, r * 0.4, 0)
		var to := Vector3(from.x - side * _rng.randf_range(0.6, 1.2), -0.03, from.z + _rng.randf_range(-0.6, 0.6))
		_strand(from, to, _rng.randf_range(0.04, 0.07), 0.0)
