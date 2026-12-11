class_name ClutterPatch
extends Node3D
## Lots of small ground clutter for one strip of road (`depth` metres along it,
## both sides), drawn in batches (one MultiMesh per kind, so hundreds cost
## little): chunks of broken concrete and bone shards near the road edges,
## flesh lumps, nubs of meat and throbbing pus blisters further out in the
## growth. Placed at the strip's centre; slides with the scenery.
## Gives the ground texture and breaks up the repeating look.

const KINDS := ["rubble", "shard", "lump", "blister"]

static var _meshes := {}

var depth: float = 4.0
var density: float = 1.0
var _rng := RandomNumberGenerator.new()


func setup(p_seed: int, p_depth: float, p_density: float) -> void:
	_rng.seed = p_seed
	depth = p_depth
	density = p_density


func _ready() -> void:
	# [kind, count, |x| from, |x| to, size min, size max]
	var plan := [
		["rubble", 18, 1.3, 9.0, 0.1, 0.4],
		["shard", 10, 2.0, 10.0, 0.7, 1.6],
		["lump", 28, 2.5, 13.0, 0.25, 0.85],
		["blister", 14, 3.0, 13.0, 0.1, 0.26],
	]
	for row in plan:
		var count := int(round(row[1] * density * _rng.randf_range(0.6, 1.4)))
		var variants: Array = _variants(row[0])
		# Spread the count over the kind's mesh variants.
		var per := []
		per.resize(variants.size())
		per.fill(0)
		for i in count:
			per[_rng.randi() % variants.size()] += 1
		for v in variants.size():
			if per[v] > 0:
				_batch(row[0], variants[v], per[v], row[2], row[3], row[4], row[5])


func _batch(kind: String, mesh: Mesh, count: int, x_from: float, x_to: float, s_min: float, s_max: float) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = count
	for i in count:
		var side := -1.0 if _rng.randf() < 0.5 else 1.0
		# Biased toward the inner edge of the band (where the eye is), thinning out.
		var x := side * lerpf(x_from, x_to, pow(_rng.randf(), 1.4))
		var z := _rng.randf_range(-0.5, 0.5) * depth
		var s := _rng.randf_range(s_min, s_max)
		var b := Basis(Vector3.UP, _rng.randf() * TAU)
		var pos := Vector3(x, 0, z)
		match kind:
			"rubble":  # Tipped, partly sunk.
				b = b * Basis(Vector3.RIGHT, _rng.randf_range(-0.4, 0.4)) * Basis.from_scale(Vector3(s, s * _rng.randf_range(0.4, 0.9), s * _rng.randf_range(0.7, 1.3)))
				pos.y = s * 0.15
			"shard":  # Bone sticking up at an angle out of the ground.
				b = b * Basis(Vector3.RIGHT, _rng.randf_range(-0.6, 0.6)) * Basis.from_scale(Vector3.ONE * s)
				pos.y = -0.05
			"lump":  # Flattened flesh mound.
				b = b * Basis.from_scale(Vector3(s * _rng.randf_range(1.0, 1.6), s * _rng.randf_range(0.35, 0.6), s))
			"blister":
				b = b * Basis.from_scale(Vector3(s, s * 0.8, s))
				pos.y = s * 0.15
		mm.set_instance_transform(i, Transform3D(b, pos))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = PropBase._mat({"rubble": "concrete", "shard": "bone", "lump": "flesh", "blister": "pus"}[kind])
	add_child(mmi)


## The shared meshes of a kind (a few variants each, made once).
static func _variants(kind: String) -> Array:
	if _meshes.has(kind):
		return _meshes[kind]
	var rng := RandomNumberGenerator.new()
	rng.seed = kind.hash()
	var list := []
	match kind:
		"rubble":
			for i in 3:
				list.append(PropMesh.dented_box(Vector3(1, 1, 1), rng, 3, 0.25, 3))
		"shard":  # A curved bone splinter or small rib, base at the origin.
			for i in 3:
				var out := Vector3(rng.randf_range(-0.3, 0.3), 1, rng.randf_range(-0.3, 0.3)).normalized()
				var curl := Vector3(rng.randf_range(-1, 1), -0.3, rng.randf_range(-1, 1)).normalized()
				list.append(PropMesh.horn(Vector3.ZERO, out, curl, rng.randf_range(0.3, 0.5), rng.randf_range(0.04, 0.07), rng.randf_range(0.2, 0.7)))
		"lump":
			for i in 2:
				var rings := 6
				list.append(PropMesh.lathe([0.05, 0.42, 0.5, 0.47, 0.36, 0.05], 10, rings, PropMesh.dents(rng, 3, 0.3, rings)))
		"blister":
			var sphere := SphereMesh.new()
			sphere.radius = 0.5
			sphere.height = 1.0
			sphere.radial_segments = 8
			sphere.rings = 4
			list.append(sphere)
	_meshes[kind] = list
	return list
