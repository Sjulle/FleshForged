class_name RuinProp
extends PropBase
## A landmark far out in the blood: the top floors of a sunken building,
## tilted, so overgrown with meat you can only just tell it was a building.
## Dented concrete with rows of dark window holes (one or two still flickering),
## bent rebar off the broken top, sometimes a bent antenna; then the biomass:
## a mass of meat on the roof, skin sheets plastered over the walls, tendons
## draping down the sides into the blood, lumps, pus sacs and wounds that
## throb, and a big mound where it meets the surface. Call `setup()` first.

## +1 = right of the road, -1 = left. The windows face the road and the camera.
var side: float = 1.0

var _holder: Node3D
var _box := Vector3.ONE


func setup(p_side: float, p_seed: int) -> void:
	side = p_side
	_rng.seed = p_seed


func _ready() -> void:
	_holder = Node3D.new()
	add_child(_holder)
	_box = Vector3(_rng.randf_range(3.5, 5.5), _rng.randf_range(5.0, 10.0), _rng.randf_range(3.5, 5.5))
	var sink := _rng.randf_range(1.0, 2.5)
	_holder.position.y = _box.y * 0.5 - sink
	_holder.rotation = Vector3(_rng.randf_range(-0.15, 0.15), _rng.randf_range(-0.4, 0.4), _rng.randf_range(-0.18, 0.18))
	_mesh_on(_holder, PropMesh.dented_box(_box, _rng, _rng.randi_range(5, 9), 0.6, 8), _mat("ruin"), Vector3.ZERO, Vector3.ONE)
	var top_y := _box.y * 0.5
	if _rng.randf() < 0.5:  # A smaller broken storey on top, off to one side.
		var upper := Vector3(_box.x * _rng.randf_range(0.4, 0.7), _rng.randf_range(1.5, 3.0), _box.z * _rng.randf_range(0.4, 0.7))
		var at := Vector3(_rng.randf_range(-0.2, 0.2) * _box.x, top_y + upper.y * 0.5, _rng.randf_range(-0.2, 0.2) * _box.z)
		_mesh_on(_holder, PropMesh.dented_box(upper, _rng, 4, 0.4, 5), _mat("ruin"), at, Vector3.ONE)
	_windows()
	_rebar(top_y)
	if _rng.randf() < 0.5:
		_antenna(top_y)
	_overgrow(top_y, sink)
	_merge_static()


## Rows of dark window holes on the road side and the camera side.
func _windows() -> void:
	var faces := [Vector3(-side, 0, 0), Vector3.BACK]
	for n: Vector3 in faces:
		var across := Vector3(0, 0, 1) if n.x != 0.0 else Vector3(1, 0, 0)
		var width: float = _box.z if n.x != 0.0 else _box.x
		var depth: float = _box.x if n.x != 0.0 else _box.z
		var cols := int(width / 1.5)
		var floors := int(_box.y / 2.6)
		for f in floors:
			for c in cols:
				if _rng.randf() < 0.4:
					continue
				var y := -_box.y * 0.5 + 1.3 + f * 2.6
				var a := (c + 0.5) / cols - 0.5
				var lit := _rng.randf() < 0.07
				var win := BoxMesh.new()
				win.size = Vector3(0.12, 1.1, 0.75) if n.x != 0.0 else Vector3(0.75, 1.1, 0.12)
				var pos := n * (depth * 0.5 + 0.02) + across * a * width + Vector3(0, y, 0)
				_mesh_on(_holder, win, _mat("glow") if lit else _mat("hole"), pos, Vector3.ONE)
				if not lit and _rng.randf() < 0.35:  # Meat oozing out of the window.
					var s := _rng.randf_range(0.6, 1.0)
					_blob(Vector3(s, s * 1.3, s), _mat("flesh"), pos + n * 0.1 + Vector3(0, -0.3, 0), _holder)


## Bent rebar sticking up out of the broken top edge.
func _rebar(top_y: float) -> void:
	for i in _rng.randi_range(6, 12):
		var base := Vector3(_rng.randf_range(-0.48, 0.48) * _box.x, top_y, _rng.randf_range(-0.48, 0.48) * _box.z)
		var tip := base + Vector3(_rng.randf_range(-0.8, 0.8), _rng.randf_range(0.6, 1.8), _rng.randf_range(-0.8, 0.8))
		var mid := base.lerp(tip, 0.5) + Vector3(_rng.randf_range(-0.4, 0.4), 0, _rng.randf_range(-0.4, 0.4))
		var path := PackedVector3Array()
		var radii := PackedFloat32Array()
		for k in 6:
			path.append(PropMesh.bezier(base, mid, tip, k / 5.0))
			radii.append(0.035)
		_mesh_on(_holder, PropMesh.sweep(path, radii, 4), _mat("metal"), Vector3.ZERO, Vector3.ONE)


## A tall bent antenna mast with crossbars and a light still blinking at the top.
func _antenna(top_y: float) -> void:
	var base := Vector3(_rng.randf_range(-0.3, 0.3) * _box.x, top_y, _rng.randf_range(-0.3, 0.3) * _box.z)
	var height := _rng.randf_range(3.0, 5.5)
	var bend := Vector3(_rng.randf_range(-1.5, 1.5), 0, _rng.randf_range(-1.5, 1.5))
	var tip := base + Vector3.UP * height + bend
	var mid := base + Vector3.UP * height * 0.6
	var path := PackedVector3Array()
	var radii := PackedFloat32Array()
	for k in 9:
		var t := k / 8.0
		path.append(PropMesh.bezier(base, mid, tip, t))
		radii.append(lerpf(0.09, 0.035, t))
	_mesh_on(_holder, PropMesh.sweep(path, radii, 5), _mat("metal"), Vector3.ZERO, Vector3.ONE)
	for k in _rng.randi_range(2, 3):
		var t := _rng.randf_range(0.3, 0.85)
		var p := PropMesh.bezier(base, mid, tip, t)
		var bar := BoxMesh.new()
		bar.size = Vector3(_rng.randf_range(0.6, 1.2), 0.05, 0.05)
		var mi := _mesh_on(_holder, bar, _mat("metal"), p, Vector3.ONE)
		mi.rotation = Vector3(0, _rng.randf() * TAU, _rng.randf_range(-0.4, 0.4))
	_blob(Vector3.ONE * 0.18, _mat("glow"), tip, _holder)


## The biomass: it's mostly meat with a building inside.
func _overgrow(top_y: float, sink: float) -> void:
	# A mass of meat heaped on the roof.
	for i in _rng.randi_range(6, 10):
		var s := _rng.randf_range(0.8, 1.8)
		var at := Vector3(_rng.randf_range(-0.45, 0.45) * _box.x, top_y + s * 0.15, _rng.randf_range(-0.45, 0.45) * _box.z)
		_blob(Vector3(s * 1.3, s * 0.6, s), _mat("flesh"), at, _holder)
	# Skin sheets plastered flat over the walls.
	var faces := [Vector3(-side, 0, 0), Vector3.BACK, Vector3(side, 0, 0)]
	for i in _rng.randi_range(12, 18):
		var n: Vector3 = faces[_rng.randi() % faces.size()]
		var at := _on_face(n)
		var mi := _blob(Vector3.ONE, _mat("flesh"), at + n * 0.05, _holder)
		var w := _rng.randf_range(2.0, 4.5)
		var h := _rng.randf_range(2.0, 5.0)
		var thin := Vector3(0.3, h, w) if n.x != 0.0 else Vector3(w, h, 0.3)
		mi.basis = Basis.from_scale(thin)
	# Lumps, pus sacs and wounds all over.
	for i in _rng.randi_range(30, 45):
		var n: Vector3 = faces[_rng.randi() % faces.size()]
		var s := _rng.randf_range(0.35, 1.1)
		var roll := _rng.randf()
		var mat := _mat("pus") if roll < 0.15 else (_mat("wound") if roll < 0.3 else _mat("flesh"))
		_blob(Vector3(s, s * 0.9, s), mat, _on_face(n) + n * s * 0.25, _holder)
	# Tendons draping from the roof edge down the walls into the blood.
	for i in _rng.randi_range(10, 16):
		var n: Vector3 = faces[_rng.randi() % faces.size()]
		var start := _on_face(n)
		start.y = top_y + 0.2
		var path := PackedVector3Array()
		var radii := PackedFloat32Array()
		var thick := _rng.randf_range(0.12, 0.3)
		var wander := _rng.randf_range(-1.0, 1.0)
		var across := Vector3(0, 0, 1) if n.x != 0.0 else Vector3(1, 0, 0)
		var steps := 12
		var bottom := -_box.y * 0.5 + sink - 0.3
		for k in steps + 1:
			var t := float(k) / steps
			var p := start + n * (thick + 0.1) + across * wander * sin(t * 2.5)
			p.y = lerpf(top_y + 0.2, bottom, t)
			if k == 0:
				p -= n * (thick + 0.1)  # Starts over the edge, on the roof.
			path.append(p)
			radii.append(thick * (1.0 + 0.4 * sin(t * 17.0 + i)))
		_mesh_on(_holder, PropMesh.sweep(path, radii, 6), _mat("flesh"), Vector3.ZERO, Vector3.ONE)
	# A big mound where it meets the surface.
	for i in _rng.randi_range(8, 12):
		var ang := _rng.randf() * TAU
		var s := _rng.randf_range(1.0, 2.2)
		var at := Vector3(cos(ang) * _box.x * 0.55, 0, sin(ang) * _box.z * 0.55)
		_blob(Vector3(s * 1.4, s * 0.55, s), _mat("flesh") if _rng.randf() < 0.75 else _mat("throat"), at)


## A random point on a wall face (holder space), above the blood line.
func _on_face(n: Vector3) -> Vector3:
	var p := Vector3(_rng.randf_range(-0.45, 0.45) * _box.x, _rng.randf_range(-0.2, 0.48) * _box.y, _rng.randf_range(-0.45, 0.45) * _box.z)
	for axis in 3:
		if n[axis] != 0.0:
			p[axis] = n[axis] * _box[axis] * 0.5
	return p
