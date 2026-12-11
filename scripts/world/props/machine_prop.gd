class_name MachineProp
extends PropBase
## Broken old machines in the Rootway: dead tech, dented, rusted, tilted and
## half sunk in the ground. They leak black oil into pools, smoke from their
## vents, and their cut cables spark. Near the tree the flesh has crept over
## them (`meat`): mounds round the base, lumps crawling up the sides, sinew
## strands pulled over the top, meat bursting out of open hatches.
## Shapes: a generator (low box, fins, exhaust stack, open hatch), a terminal
## (tall leaning cabinet with a cracked, flickering screen), a tank (dented
## drum lying down), and a barrel (small tipped drum pouring oil; loose spills).
## Call `setup()` before adding it to the tree. Faces the road on its -side x.

enum Shape { GENERATOR, TERMINAL, TANK, BARREL }

var shape: Shape = Shape.GENERATOR
## +1 = right of the road, -1 = left.
var side: float = 1.0
## 0..1: how much the flesh has swallowed it.
var meat: float = 0.0

var _holder: Node3D
var _box := Vector3.ONE  # The body's size in the holder's space (box shapes).
var _tank_axis := Vector3.FORWARD
var _tank_r := 0.5
var _tank_len := 2.0
var _leak := Vector3.ZERO  # Leak point and direction (holder space); no leak if _leak_dir is zero.
var _leak_dir := Vector3.ZERO


func setup(p_side: float, p_seed: int, corruption: float, p_shape: int = -1) -> void:
	side = p_side
	_rng.seed = p_seed
	if p_shape >= 0:
		shape = p_shape as Shape
	else:
		var roll := _rng.randf()
		shape = Shape.GENERATOR if roll < 0.45 else (Shape.TERMINAL if roll < 0.75 else Shape.TANK)
	meat = clampf(corruption * _rng.randf_range(0.15, 1.05), 0.0, 1.0)


func _ready() -> void:
	_holder = Node3D.new()
	add_child(_holder)
	match shape:
		Shape.GENERATOR:
			_build_generator()
		Shape.TERMINAL:
			_build_terminal()
		Shape.TANK:
			_build_tank()
		Shape.BARREL:
			_build_barrel()
	_build_leak()
	_grow_meat()
	_merge_static()
	if shape != Shape.BARREL:  # The machine still clanks inside (heard only close by).
		SoundSpot.add(self, &"machine", Vector3(0, 0.8, 0))


func _process(delta: float) -> void:
	_tick_sparks(delta)


## The road is on this side (holder/prop x).
func _road() -> float:
	return -side


## A point in the holder's space, in the prop's space.
func _at(local: Vector3) -> Vector3:
	return _holder.transform * local


# --- Shapes ---

## A low generator block: cooling fins (some bent, some gone), an exhaust stack
## on top that smokes, and a hatch on the road side hanging open with cables
## spilling out of the dark inside.
func _build_generator() -> void:
	_box = Vector3(_rng.randf_range(1.3, 2.0), _rng.randf_range(0.9, 1.3), _rng.randf_range(1.0, 1.5))
	_holder.position.y = _box.y * 0.5 - _rng.randf_range(0.1, 0.3)
	_holder.rotation = Vector3(_rng.randf_range(-0.1, 0.1), 0, _rng.randf_range(-0.12, 0.12))
	_mesh_on(_holder, PropMesh.dented_box(_box, _rng, _rng.randi_range(3, 6), 0.14), _body_mat(), Vector3.ZERO, Vector3.ONE)
	# A dented lid plate, slightly askew.
	var lid := _mesh_on(_holder, PropMesh.dented_box(Vector3(_box.x * 0.9, 0.06, _box.z * 0.9), _rng, 2, 0.02, 4),
			_mat("metal"), Vector3(0, _box.y * 0.5 + 0.03, 0), Vector3.ONE)
	lid.rotation = Vector3(_rng.randf_range(-0.04, 0.04), _rng.randf_range(-0.15, 0.15), _rng.randf_range(-0.04, 0.04))
	# Fins on the camera-facing side.
	var fins := _rng.randi_range(5, 8)
	for i in fins:
		if _rng.randf() < 0.15:
			continue
		var fin := BoxMesh.new()
		fin.size = Vector3(0.05, _box.y * _rng.randf_range(0.55, 0.75), 0.16)
		var x := lerpf(-_box.x * 0.5 + 0.18, _box.x * 0.5 - 0.18, float(i) / (fins - 1))
		var mi := _mesh_on(_holder, fin, _mat("metal"), Vector3(x, _rng.randf_range(-0.06, 0.04), _box.z * 0.5 + 0.07), Vector3.ONE)
		mi.rotation.z = _rng.randf_range(-0.06, 0.06)
		if _rng.randf() < 0.2:  # Bent.
			mi.rotation.x = _rng.randf_range(0.3, 0.7)
	# Exhaust stack, smoking.
	var top := Vector3(_rng.randf_range(-0.3, 0.3) * _box.x, _box.y * 0.5, _rng.randf_range(-0.25, 0.1) * _box.z)
	_stack(top, _rng.randf_range(0.5, 1.0), _rng.randf_range(0.11, 0.16), 1.0)
	if _rng.randf() < 0.4:
		_stack(top + Vector3(_rng.randf_range(0.25, 0.4) * (1.0 if top.x < 0.0 else -1.0), 0, 0.1),
				_rng.randf_range(0.25, 0.5), 0.08, 0.5)
	# The hatch on the road side.
	_hatch(Vector3(_road() * _box.x * 0.5, -_box.y * 0.08, _rng.randf_range(-0.2, 0.2) * _box.z),
			_box.y * 0.5, _box.z * 0.42)
	_leak = Vector3(_road() * _box.x * 0.5, -_box.y * 0.3, _rng.randf_range(-0.3, 0.3) * _box.z)
	_leak_dir = Vector3(_road(), 0, 0)


## A tall cabinet leaning over, its screen facing the road: cracked glass with
## a few flickering lines still running, or smashed in and sparking. Cables
## from the back into the ground; a smoking grille on top.
func _build_terminal() -> void:
	_box = Vector3(_rng.randf_range(0.5, 0.7), _rng.randf_range(1.6, 2.2), _rng.randf_range(0.75, 1.0))
	_holder.position.y = _box.y * 0.5 - _rng.randf_range(0.05, 0.35)
	_holder.rotation = Vector3(_rng.randf_range(-0.15, 0.15), 0, _rng.randf_range(-0.3, 0.3))
	_mesh_on(_holder, PropMesh.dented_box(_box, _rng, _rng.randi_range(3, 6), 0.1), _body_mat(), Vector3.ZERO, Vector3.ONE)
	var face_x := _road() * (_box.x * 0.5 + 0.012)
	var screen_y := _box.y * 0.18
	var screen := Vector2(_box.y * 0.3, _box.z * 0.7)  # height, width
	# Bezel.
	var bezel := BoxMesh.new()
	bezel.size = Vector3(0.04, screen.x + 0.1, screen.y + 0.1)
	_mesh_on(_holder, bezel, _mat("metal"), Vector3(face_x, screen_y, 0), Vector3.ONE)
	if _rng.randf() < 0.35:  # Smashed in.
		var hole := BoxMesh.new()
		hole.size = Vector3(0.05, screen.x, screen.y)
		_mesh_on(_holder, hole, _mat("hole"), Vector3(face_x, screen_y, 0), Vector3.ONE)
		for i in _rng.randi_range(2, 4):  # Shards left in the frame.
			var shard := BoxMesh.new()
			shard.size = Vector3(0.055, _rng.randf_range(0.05, 0.15), _rng.randf_range(0.04, 0.12))
			var edge := Vector3(face_x, screen_y + screen.x * 0.45 * (-1.0 if _rng.randf() < 0.5 else 1.0), _rng.randf_range(-0.4, 0.4) * screen.y)
			var mi := _mesh_on(_holder, shard, _mat("glass"), edge, Vector3.ONE)
			mi.rotation.x = _rng.randf_range(-0.8, 0.8)
		_add_spark(_at(Vector3(face_x, screen_y, 0)), Vector3(_road(), -0.3, 0).normalized())
	else:
		var glass := BoxMesh.new()
		glass.size = Vector3(0.05, screen.x, screen.y)
		_mesh_on(_holder, glass, _mat("glass"), Vector3(face_x, screen_y, 0), Vector3.ONE)
		for i in _rng.randi_range(2, 4):  # Lines of dead text still flickering.
			var line := BoxMesh.new()
			line.size = Vector3(0.056, _rng.randf_range(0.025, 0.05), screen.y * _rng.randf_range(0.2, 0.7))
			var y := screen_y + _rng.randf_range(-0.38, 0.38) * screen.x
			_mesh_on(_holder, line, _mat("glow"), Vector3(face_x, y, (line.size.z - screen.y) * 0.4 * _rng.randf_range(-1.0, 1.0)), Vector3.ONE)
		for i in _rng.randi_range(1, 2):  # Cracks.
			var crack := BoxMesh.new()
			crack.size = Vector3(0.06, 0.018, screen.y * _rng.randf_range(0.5, 0.9))
			var mi := _mesh_on(_holder, crack, _mat("hole"), Vector3(face_x, screen_y + _rng.randf_range(-0.1, 0.1), 0), Vector3.ONE)
			mi.rotation.x = _rng.randf_range(-0.9, 0.9)
	# A few dead buttons and one still lit.
	for i in _rng.randi_range(2, 4):
		var button := BoxMesh.new()
		button.size = Vector3(0.05, 0.06, 0.08)
		var lit := _rng.randf() < 0.3
		_mesh_on(_holder, button, _mat("glow") if lit else _mat("metal"),
				Vector3(face_x, screen_y - screen.x * 0.5 - 0.15, (i - 1.5) * 0.14), Vector3.ONE)
	if _rng.randf() < 0.65:
		var vent := SmokeVent.new()
		vent.strength = _rng.randf_range(0.4, 0.8)
		vent.position = Vector3(_rng.randf_range(-0.1, 0.1), _box.y * 0.5, _rng.randf_range(-0.2, 0.2))
		_holder.add_child(vent)
	# Cables out of the back.
	for i in _rng.randi_range(1, 3):
		var from := _at(Vector3(-_road() * _box.x * 0.5, _rng.randf_range(-0.3, 0.3) * _box.y, _rng.randf_range(-0.35, 0.35) * _box.z))
		var tip := from + Vector3(-_road() * _rng.randf_range(0.5, 1.4), 0, _rng.randf_range(-0.6, 0.6))
		tip.y = 0.06
		_loose_cable(from, (from + tip) * 0.5 + Vector3(-_road() * 0.2, -0.1, 0), tip, 0.04, _rng.randf() < 0.4)
	if _rng.randf() < 0.5:
		_leak = Vector3(_road() * _box.x * 0.5, -_box.y * 0.35, _rng.randf_range(-0.3, 0.3) * _box.z)
		_leak_dir = Vector3(_road(), 0, 0)


## A dented drum lying on its side, banded, with a valve stub on top; punctured
## low on one side, leaking hard.
func _build_tank() -> void:
	_tank_r = _rng.randf_range(0.45, 0.7)
	_tank_len = _rng.randf_range(1.8, 2.8)
	var yaw := _rng.randf_range(-0.5, 0.5)
	_tank_axis = Vector3(sin(yaw), _rng.randf_range(-0.08, 0.08), cos(yaw)).normalized()
	_holder.position.y = _tank_r * _rng.randf_range(0.45, 0.85)
	_drum(Vector3.ZERO, _tank_axis, _tank_r, _tank_len, _body_mat())
	var top := _tank_axis * _rng.randf_range(-0.3, 0.3) * _tank_len + Vector3.UP * _tank_r * 0.95
	_stack(top, _rng.randf_range(0.2, 0.45), 0.09, 0.45 if _rng.randf() < 0.5 else 0.0)
	var flat := Vector3(_tank_axis.x, 0, _tank_axis.z).normalized()
	var out := Vector3(flat.z, 0, -flat.x)
	if out.x * _road() < 0.0:
		out = -out
	_leak = _tank_axis * _rng.randf_range(-0.3, 0.3) * _tank_len + out * _tank_r * 0.85 + Vector3.DOWN * _tank_r * 0.25
	_leak_dir = out
	# A torn hole round the puncture.
	_blob(Vector3.ONE * _tank_r * 0.35, _mat("hole"), _leak, _holder)
	if _rng.randf() < 0.5:
		var from := _at(_tank_axis * _tank_len * 0.5 * (-1.0 if _rng.randf() < 0.5 else 1.0))
		var tip := from + Vector3(_rng.randf_range(-0.8, 0.8), 0, _rng.randf_range(-0.6, 0.6))
		tip.y = 0.06
		_loose_cable(from, (from + tip) * 0.5 + Vector3(0, 0.15, 0), tip, 0.045, true)


## A small drum tipped over, oil pouring out of its open end (loose spills).
func _build_barrel() -> void:
	_tank_r = _rng.randf_range(0.26, 0.34)
	_tank_len = _rng.randf_range(0.8, 1.0)
	var yaw := _rng.randf() * TAU
	_tank_axis = Vector3(cos(yaw), _rng.randf_range(-0.1, 0.05), sin(yaw)).normalized()
	_holder.position.y = _tank_r * 0.92
	_drum(Vector3.ZERO, _tank_axis, _tank_r, _tank_len, _body_mat())
	var mouth := _tank_axis * _tank_len * 0.5
	var lid := CylinderMesh.new()  # The dark open end.
	lid.top_radius = _tank_r * 0.85
	lid.bottom_radius = _tank_r * 0.85
	lid.height = 0.03
	lid.radial_segments = 12
	var mi := _mesh_on(_holder, lid, _mat("hole"), mouth + _tank_axis * 0.01, Vector3.ONE)
	mi.basis = PropMesh.basis_along(_tank_axis)
	_leak = mouth + Vector3.DOWN * _tank_r * 0.6
	_leak_dir = Vector3(_tank_axis.x, 0, _tank_axis.z).normalized()


# --- Parts ---

## A dented exhaust pipe standing up from `at` (holder space), `height` tall;
## `smoke` 0..1 = how hard it smokes (0 = dead). Sometimes a bent rain cap.
func _stack(at: Vector3, height: float, radius: float, smoke: float) -> void:
	var pivot := Node3D.new()
	pivot.position = at
	pivot.rotation = Vector3(_rng.randf_range(-0.2, 0.2), 0, _rng.randf_range(-0.2, 0.2))
	_holder.add_child(pivot)
	var rings := 8
	var tube := PropMesh.lathe([radius * 1.25, radius, radius, radius * 0.97, radius, radius * 1.15], 8, rings,
			PropMesh.dents(_rng, 2, 0.3, rings))
	_mesh_on(pivot, tube, _mat("metal"), Vector3(0, height * 0.5, 0), Vector3(1, height, 1))
	var end := CylinderMesh.new()
	end.top_radius = radius * 0.9
	end.bottom_radius = radius * 0.9
	end.height = 0.02
	end.radial_segments = 8
	_mesh_on(pivot, end, _mat("hole"), Vector3(0, height + 0.005, 0), Vector3.ONE)
	if _rng.randf() < 0.35:
		var cap := BoxMesh.new()
		cap.size = Vector3(radius * 3.2, 0.03, radius * 3.2)
		var mi := _mesh_on(pivot, cap, _mat("metal"), Vector3(radius * 0.4, height + radius * 1.2, 0), Vector3.ONE)
		mi.rotation = Vector3(_rng.randf_range(-0.5, 0.5), _rng.randf_range(0, 1), _rng.randf_range(-0.5, 0.5))
	if smoke > 0.0:
		var vent := SmokeVent.new()
		vent.strength = smoke
		vent.position = Vector3(0, height, 0)
		pivot.add_child(vent)


## A dark opening at `at` on the road-side face, `h` tall and `w` wide, its
## panel hanging open on a bottom hinge (or gone), cables spilling out.
func _hatch(at: Vector3, h: float, w: float) -> void:
	var hole := BoxMesh.new()
	hole.size = Vector3(0.04, h, w)
	_mesh_on(_holder, hole, _mat("hole"), at + Vector3(_road() * 0.004, 0, 0), Vector3.ONE)
	if _rng.randf() < 0.75:
		var hinge := Node3D.new()
		hinge.position = at + Vector3(_road() * 0.03, -h * 0.5, 0)
		hinge.rotation.z = side * _rng.randf_range(1.2, 1.7)  # Fallen outward, toward the road.
		hinge.rotation.y = _rng.randf_range(-0.2, 0.2)
		_holder.add_child(hinge)
		var plate := BoxMesh.new()
		plate.size = Vector3(0.035, h, w)
		_mesh_on(hinge, plate, _body_mat(), Vector3(0, h * 0.5, 0), Vector3.ONE)
	for i in _rng.randi_range(1, 3):
		var from := _at(at + Vector3(0, _rng.randf_range(-0.3, 0.3) * h, _rng.randf_range(-0.35, 0.35) * w))
		var tip := from + Vector3(_road() * _rng.randf_range(0.4, 1.1), 0, _rng.randf_range(-0.5, 0.5))
		tip.y = 0.06
		_loose_cable(from, from + Vector3(_road() * 0.35, -0.05, 0), tip, _rng.randf_range(0.035, 0.05), _rng.randf() < 0.6)
	if meat > 0.75:  # Meat bursting out of the opening.
		for i in _rng.randi_range(2, 4):
			var s := _rng.randf_range(0.2, 0.4)
			_blob(Vector3(s, s * 1.2, s), _mat("wound") if i == 0 else _mat("flesh"),
					at + Vector3(_road() * s * 0.3, _rng.randf_range(-0.3, 0.3) * h, _rng.randf_range(-0.3, 0.3) * w), _holder)


## A dented drum (holder space) centred on `at` along `axis`, with bands.
func _drum(at: Vector3, axis: Vector3, radius: float, length: float, material: Material) -> void:
	var rings := 12
	var body := PropMesh.lathe([0.86, 0.98, 1.0, 1.0, 1.0, 1.0, 0.98, 0.86], 14, rings, PropMesh.dents(_rng, _rng.randi_range(2, 4), 0.25, rings))
	var mi := _mesh_on(_holder, body, material, at, Vector3.ONE)
	mi.basis = PropMesh.basis_along(axis) * Basis.from_scale(Vector3(radius, length, radius))
	for i in _rng.randi_range(2, 3):
		var band := TorusMesh.new()
		band.inner_radius = radius * 0.97
		band.outer_radius = radius * 1.06
		band.rings = 14
		band.ring_segments = 4
		var b := _mesh_on(_holder, band, _mat("metal"), at + axis * length * _rng.randf_range(-0.4, 0.4), Vector3.ONE)
		b.basis = PropMesh.basis_along(axis) * Basis(Vector3.RIGHT, _rng.randf_range(-0.06, 0.06))


# --- Oil ---

## Black oil dripping from the leak into a pool on the ground below it.
func _build_leak() -> void:
	if _leak_dir == Vector3.ZERO:
		return
	var from := _at(_leak)
	var out := Vector3(_leak_dir.x, 0, _leak_dir.z).normalized()
	var big := shape == Shape.TANK or shape == Shape.BARREL
	var per_second := _rng.randf_range(3.0, 5.0) if big else _rng.randf_range(1.5, 3.0)
	OilPool.spawn_drip(self, from, Vector3.DOWN, per_second)
	_blob(Vector3.ONE * 0.06, _mat("hole"), from)  # The leak itself.
	var ground := Vector3(from.x, 0, from.z)
	var size := Vector2(_rng.randf_range(1.8, 3.0), _rng.randf_range(1.5, 2.4)) * (1.25 if big else 1.0)
	var pool := OilPool.new(size, _rng.randf() * 97.0)
	var centre := ground + out * size.x * 0.28
	pool.position = Vector3(centre.x, pool.position.y, centre.z)
	pool.set_drip(Vector2(ground.x - centre.x, ground.z - centre.z), 3.0 / per_second)
	add_child(pool)
	SoundSpot.add(self, &"drip", ground, Vector2(0.5, 1.6))  # Heard only close by.


# --- Flesh ---

## Flesh creeping over the machine, by `meat`.
func _grow_meat() -> void:
	if meat < 0.25:
		return
	var foot := _footprint()
	for i in _rng.randi_range(2, 4) + int(meat * 4.0):  # Mounds round the base.
		var ang := _rng.randf() * TAU
		var at := Vector3(cos(ang) * foot.x, 0, sin(ang) * foot.y) * _rng.randf_range(0.5, 0.75)
		var s := _rng.randf_range(0.4, 0.8) * (0.6 + meat)
		_blob(Vector3(s * 1.3, s * 0.5, s), _mat("flesh"), at)
	if meat >= 0.45:  # Lumps crawling up the sides.
		for i in int(3 + meat * 6.0):
			var pn := _surface_point()
			var s := _rng.randf_range(0.15, 0.4)
			_blob(Vector3(s, s * 0.7, s), _mat("wound") if _rng.randf() < 0.15 else _mat("flesh"),
					pn[0] + pn[1] * s * 0.2, _holder)
	if meat >= 0.6:  # Sinew pulled over the top down to the ground.
		for i in _rng.randi_range(2, 4):
			var top := _at(_top_point())
			var ang := _rng.randf() * TAU
			var foot_at := Vector3(cos(ang) * foot.x, -0.05, sin(ang) * foot.y) * _rng.randf_range(0.9, 1.4)
			_strand(top, foot_at, _rng.randf_range(0.04, 0.07), -0.1)
	if meat >= 0.85:  # One end swallowed by a mass of meat.
		var end := _surface_point()
		for i in _rng.randi_range(4, 6):
			var s := _rng.randf_range(0.35, 0.7)
			_blob(Vector3(s, s * 0.8, s), _mat("flesh"), end[0] + _rand_dir() * 0.25, _holder)


## Half-extents of the machine on the ground (prop x, z).
func _footprint() -> Vector2:
	if shape == Shape.TANK or shape == Shape.BARREL:
		var ext := _tank_axis.abs() * _tank_len * 0.5 + Vector3.ONE * _tank_r
		return Vector2(ext.x, ext.z)
	return Vector2(_box.x, _box.z) * 0.5


## A random point on the visible surface (holder space) and its outward normal.
func _surface_point() -> Array:
	if shape == Shape.TANK or shape == Shape.BARREL:
		var p := PropMesh.perpendiculars(_tank_axis)
		var ang := _rng.randf_range(-PI * 0.9, PI * 0.9)  # Mostly the upper half.
		var up_side: Vector3 = p[1] if p[1].y > 0.0 else -p[1]
		var n: Vector3 = (up_side * cos(ang) + p[0] * sin(ang)).normalized()
		return [_tank_axis * _rng.randf_range(-0.45, 0.45) * _tank_len + n * _tank_r, n]
	var faces := [Vector3.UP, Vector3.BACK, Vector3(_road(), 0, 0), Vector3(-_road(), 0, 0)]
	var n: Vector3 = faces[_rng.randi() % faces.size()]
	var p := Vector3(_rng.randf_range(-0.45, 0.45) * _box.x, _rng.randf_range(-0.45, 0.45) * _box.y, _rng.randf_range(-0.45, 0.45) * _box.z)
	for axis in 3:
		if n[axis] != 0.0:
			p[axis] = n[axis] * _box[axis] * 0.5
	return [p, n]


func _top_point() -> Vector3:
	if shape == Shape.TANK or shape == Shape.BARREL:
		return _tank_axis * _rng.randf_range(-0.4, 0.4) * _tank_len + Vector3.UP * _tank_r
	return Vector3(_rng.randf_range(-0.4, 0.4) * _box.x, _box.y * 0.5, _rng.randf_range(-0.4, 0.4) * _box.z)


## Bare rusted steel, or (sometimes) faded hazard paint.
func _body_mat() -> ShaderMaterial:
	return _mat("paint") if _rng.randf() < 0.3 else _mat("metal")
