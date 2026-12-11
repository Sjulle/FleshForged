class_name GiantSkeleton
extends PropBase
## A landmark far out in the blood: the skeleton of something huge, lying half
## sunk. A humped spine breaking the surface, ribs arching up out of the blood
## and curving back down into it (some snapped, some gone), a dented skull with
## dark sockets, and sometimes an arm reaching up with curled fingers. Flesh
## still clings at the blood line and sinew strings hang between the ribs.
## Old bone, stained with dried blood. Call `setup()` before adding it.

## +1 = right of the road, -1 = left (the skull faces roughly along the road).
var side: float = 1.0

var _s: float = 1.0  # Overall scale.
var _spine := PackedVector3Array()


func setup(p_side: float, p_seed: int) -> void:
	side = p_side
	_rng.seed = p_seed


func _ready() -> void:
	_s = _rng.randf_range(1.2, 1.8)
	_build_spine()
	_build_ribs()
	_build_skull()
	if _rng.randf() < 0.6:
		_build_arm()
	_merge_static()


## The spine's centre line runs along z, arching up through the surface in the middle.
func _build_spine() -> void:
	var length := _rng.randf_range(9.0, 13.0) * _s
	var rise := _rng.randf_range(0.9, 1.6) * _s
	var drift := _rng.randf_range(-1.5, 1.5)
	var count := int(length / (0.85 * _s))
	for i in count:
		var t := float(i) / (count - 1)
		_spine.append(Vector3(drift * sin(t * PI * 0.8) * _s, -0.8 * _s + rise * sin(t * PI), lerpf(length * 0.5, -length * 0.5, t)))
	for i in _spine.size():
		var tangent := (_spine[mini(i + 1, _spine.size() - 1)] - _spine[maxi(i - 1, 0)]).normalized()
		var girth := 0.62 * _s * _rng.randf_range(0.85, 1.1)
		var mi := _mesh_on(self, PropMesh.vertebra(_rng), _mat("old_bone"), _spine[i], Vector3.ONE)
		mi.basis = PropMesh.basis_along(tangent) * Basis(Vector3.UP, _rng.randf() * TAU) * Basis.from_scale(Vector3(girth, 0.85 * _s * 0.8, girth))
		# A spike off the top of each vertebra.
		if _rng.randf() < 0.8:
			var spike := PropMesh.horn(_spine[i] + Vector3.UP * girth * 0.8, (Vector3.UP + tangent * 0.5).normalized(), tangent,
					_rng.randf_range(0.6, 1.3) * _s, 0.16 * _s, _rng.randf_range(0.2, 0.6), _rand_dir())
			_mesh_on(self, spike, _mat("old_bone"), Vector3.ZERO, Vector3.ONE)
		if _spine[i].y > -girth and _spine[i].y < girth * 0.6:  # Meat at the blood line.
			_clot(Vector3(_spine[i].x, 0, _spine[i].z), girth * 1.4)


## Pairs of ribs from the middle of the spine, arching up out of the blood and
## back down into it. Some snapped short, some missing.
func _build_ribs() -> void:
	var first := int(_spine.size() * 0.3)
	var last := int(_spine.size() * 0.8)
	var tips := {-1.0: [], 1.0: []}
	for i in range(first, last):
		var base := _spine[i]
		for s in [-1.0, 1.0]:
			if _rng.randf() < 0.15:
				continue  # Gone.
			var out := Vector3(s * 0.55, 1.0, _rng.randf_range(-0.15, 0.15)).normalized()
			var curl := Vector3(s * 1.0, -1.1, _rng.randf_range(-0.2, 0.2)).normalized()
			var length := _rng.randf_range(3.6, 5.0) * _s
			var snapped := _rng.randf() < 0.2
			if snapped:
				length *= _rng.randf_range(0.35, 0.6)
			var rib := PropMesh.horn(base + Vector3(s * 0.4 * _s, 0, 0), out, curl, length, 0.24 * _s,
					_rng.randf_range(0.75, 1.0), _rand_dir() * 0.5)
			_mesh_on(self, rib, _mat("old_bone"), Vector3.ZERO, Vector3.ONE)
			# The rib's high point (roughly), for sinew strings.
			var top := base + out * length * 0.55 + curl * length * 0.25
			if not snapped:
				tips[s].append(top)
				# Where it goes back into the blood.
				var foot := base + out * length * 0.7 + curl * length * 0.85
				if foot.y < 0.4:
					_clot(Vector3(foot.x, 0, foot.z), 0.5 * _s)
	# Sinew strings hanging between neighbouring ribs, and across the cage.
	for s in tips:
		var list: Array = tips[s]
		for k in list.size() - 1:
			if _rng.randf() < 0.55:
				_strand(list[k], list[k + 1], _rng.randf_range(0.05, 0.1) * _s, _rng.randf_range(0.4, 1.2) * _s)
	for k in mini(tips[-1.0].size(), tips[1.0].size()):
		if _rng.randf() < 0.2:
			_strand(tips[-1.0][k], tips[1.0][k], 0.06 * _s, _rng.randf_range(1.0, 2.0) * _s)


## The skull at the near end, tipped and half sunk: dented, two dark sockets,
## a hanging jaw with teeth.
func _build_skull() -> void:
	var neck := _spine[0]
	var at := neck + Vector3(_rng.randf_range(-0.5, 0.5), 0.1 * _s, 1.6 * _s)
	var holder := Node3D.new()
	holder.position = at
	holder.rotation = Vector3(_rng.randf_range(-0.35, 0.1), _rng.randf_range(-0.6, 0.6), _rng.randf_range(-0.4, 0.4))
	add_child(holder)
	var rings := 9
	var skull := PropMesh.lathe([0.35, 0.8, 0.98, 1.0, 0.92, 0.78, 0.6, 0.42, 0.2], 14, rings, PropMesh.dents(_rng, 4, 0.25, rings))
	var mi := _mesh_on(holder, skull, _mat("old_bone"), Vector3.ZERO, Vector3.ONE)
	# Long axis along z (toward the camera), a little flattened.
	mi.basis = Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(1.3, 2.4, 1.1) * _s)
	# Eye sockets and a nasal hole on the face end.
	for sx in [-1.0, 1.0]:
		_blob(Vector3(0.55, 0.45, 0.4) * _s, _mat("throat"), Vector3(sx * 0.5 * _s, 0.45 * _s, 0.55 * _s), holder)
	_blob(Vector3(0.25, 0.3, 0.3) * _s, _mat("throat"), Vector3(0, 0.15 * _s, 1.05 * _s), holder)
	# A brow horn or two.
	for sx in [-1.0, 1.0]:
		if _rng.randf() < 0.6:
			var horn := PropMesh.horn(Vector3(sx * 0.6 * _s, 0.7 * _s, 0.2 * _s), Vector3(sx * 0.5, 1, -0.4).normalized(),
					Vector3(0, 0, -1), _rng.randf_range(1.0, 2.2) * _s, 0.2 * _s, 0.7, _rand_dir() * 0.3)
			_mesh_on(holder, horn, _mat("old_bone"), Vector3.ZERO, Vector3.ONE)
	# Upper teeth and a jaw hanging open.
	for i in _rng.randi_range(5, 8):
		var x := _rng.randf_range(-0.5, 0.5) * _s
		var tooth := PropMesh.horn(Vector3(x, -0.2 * _s, 0.95 * _s - absf(x) * 0.4), Vector3(0, -1, 0.15).normalized(), Vector3(0, 0, -1),
				_rng.randf_range(0.25, 0.55) * _s, 0.07 * _s, 0.3)
		_mesh_on(holder, tooth, _mat("bone"), Vector3.ZERO, Vector3.ONE)
	var jaw := PropMesh.horn(Vector3(0, -0.4 * _s, -0.5 * _s), Vector3(0, -0.5, 1).normalized(), Vector3.DOWN,
			2.0 * _s, 0.3 * _s, 0.3)
	_mesh_on(holder, jaw, _mat("old_bone"), Vector3.ZERO, Vector3(1.6, 1, 1))
	_clot(Vector3(at.x, 0, at.z), 1.3 * _s)


## An arm reaching up out of the blood beside the ribs: upper bone, a bent
## elbow, forearm, and curled bone fingers.
func _build_arm() -> void:
	var root := _spine[int(_spine.size() * 0.25)] + Vector3(-side * 2.5 * _s, -0.5, 0)
	var up := Vector3(-side * _rng.randf_range(0.1, 0.5), 1.0, _rng.randf_range(0.1, 0.4)).normalized()
	var elbow := root + up * _rng.randf_range(2.8, 3.6) * _s
	var fore := (Vector3(-side * _rng.randf_range(0.2, 0.8), _rng.randf_range(0.0, 0.9), _rng.randf_range(0.2, 0.8))).normalized()
	var wrist := elbow + fore * _rng.randf_range(2.4, 3.2) * _s
	_long_bone(root, elbow, 0.28 * _s)
	_long_bone(elbow, wrist, 0.22 * _s)
	_blob(Vector3.ONE * 0.6 * _s, _mat("old_bone"), elbow)
	for i in 4:
		var spread := (i - 1.5) * 0.35
		var across: Vector3 = PropMesh.perpendiculars(fore)[0]
		var dir := (fore + across * spread).normalized()
		var finger := PropMesh.horn(wrist, dir, Vector3.DOWN, _rng.randf_range(1.0, 1.6) * _s, 0.11 * _s,
				_rng.randf_range(0.6, 1.0), _rand_dir() * 0.4)
		_mesh_on(self, finger, _mat("old_bone"), Vector3.ZERO, Vector3.ONE)
	# Rotting meat still hanging off it.
	for i in _rng.randi_range(2, 4):
		var p := root.lerp(wrist, _rng.randf())
		_blob(Vector3(0.5, 0.7, 0.5) * _s * _rng.randf_range(0.6, 1.0), _mat("flesh"), p)
	_strand(elbow, Vector3(elbow.x, 0, elbow.z) + Vector3(side * 0.5, 0, 0.6) * _s, 0.07 * _s, 0.1)
	_clot(Vector3(root.x, 0, root.z), 0.9 * _s)


## A long bone between two points: a shaft with knobbly ends.
func _long_bone(a: Vector3, b: Vector3, radius: float) -> void:
	var rings := 9
	var bone := PropMesh.lathe([1.6, 1.2, 0.8, 0.72, 0.7, 0.74, 0.85, 1.2, 1.5], 10, rings, PropMesh.dents(_rng, 2, 0.2, rings))
	var mi := _mesh_on(self, bone, _mat("old_bone"), (a + b) * 0.5, Vector3.ONE)
	mi.basis = PropMesh.basis_along(b - a) * Basis.from_scale(Vector3(radius, a.distance_to(b), radius))


## Clotted meat and dark blood where bone meets the surface.
func _clot(at: Vector3, size: float) -> void:
	for i in _rng.randi_range(2, 4):
		var s := size * _rng.randf_range(0.5, 1.0)
		var off := Vector3(_rng.randf_range(-0.6, 0.6), 0, _rng.randf_range(-0.6, 0.6)) * size
		var mat := _mat("flesh") if _rng.randf() < 0.6 else _mat("throat")
		_blob(Vector3(s * 1.4, s * 0.45, s), mat, at + off)
