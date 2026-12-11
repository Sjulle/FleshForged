class_name BoneWall
extends PropBase
## The squeeze (Jacob's sketch): a giant wall of dark rock fused with bone
## running across the whole world, off the screen on both sides, with one
## narrow cleft the road squeezes through. Ragged top with boulders and bone
## spikes; ribs, vertebrae, long bones and skull pieces half-buried in its face;
## meat in the seams; dried blood streaked down it; a few rusted pipes and a
## cable as a hint of the old world. It stands in the blood: a clotted line along
## its foot, and waves of blood splash up against it on the heartbeat and in
## between. The cleft narrows as it goes up (the rock beside it leans in), with
## splintered bone along its edges and sinew strung across overhead.
## Centred on the road's centre; the cleft is `gap_x` from it. Its depth runs
## along z; the face (+z) looks at the camera. Call `setup()` before adding it.

const DEPTH := 2.2
const HALF_LENGTH := 30.0
## Bones, meat and splashes only where they can be seen (|x| from the centre).
const DETAIL_RANGE := 13.0

var gap_x: float = 0.0
var gap_width: float = 1.0

var _splash_spots: Array[Vector3] = []  # On the ground at the foot of the face.
var _last_phase: float = 0.0
var _next_extra: float = 0.0
var _cleft_heights := Vector2(6.0, 6.0)  # Left, right.


func setup(p_seed: int, p_gap_x: float, p_gap_width: float = 1.0) -> void:
	_rng.seed = p_seed
	gap_x = p_gap_x
	gap_width = p_gap_width


func _ready() -> void:
	for side: float in [-1.0, 1.0]:
		_build_side(side)
	_build_cleft()
	_build_tech()


func _process(delta: float) -> void:
	_tick_sparks(delta)
	var z := global_position.z - Mood.focus.z  # Relative to the character.
	if z < -40.0 or z > 8.0 or _splash_spots.is_empty():
		return
	# A wave on every heartbeat (sometimes two), and smaller ones in between.
	var ph := Heartbeat.phase(Heartbeat.delay_at(global_position.z))
	if ph < _last_phase:
		_splash(1.0)
		if _rng.randf() < 0.5:
			_splash(0.8)
	_last_phase = ph
	_next_extra -= delta
	if _next_extra <= 0.0:
		_next_extra = _rng.randf_range(0.4, 1.3)
		_splash(_rng.randf_range(0.4, 0.75))


# --- Building ---

## One side of the wall: rough rock chunks from the cleft out past the screen.
func _build_side(side: float) -> void:
	var x := gap_x + side * gap_width * 0.5  # Inner edge of the next chunk.
	var i := 0
	while absf(x) < HALF_LENGTH:
		var w := _rng.randf_range(1.4, 2.6)
		var by_cleft := i < 2
		var h := _rng.randf_range(5.0, 6.4) + sin(x * 0.45) * 0.6 + (1.0 if by_cleft else 0.0)
		var d := DEPTH * _rng.randf_range(0.85, 1.15)
		var cx := x + side * (w + 0.5) * 0.5
		var cz := _rng.randf_range(-0.25, 0.25)
		var chunk := _mesh_on(self, PropMesh.dented_box(Vector3(w + 0.5, h, d), _rng, 10, 0.45, 8),
				_mat("rock"), Vector3(cx, h * 0.5 - 0.6, cz), Vector3.ONE)
		chunk.rotation = Vector3(_rng.randf_range(-0.05, 0.05), _rng.randf_range(-0.1, 0.1), _rng.randf_range(-0.04, 0.04))
		if by_cleft:
			chunk.rotation.z = side * 0.07  # Leans into the cleft: it narrows going up.
			if i == 0:
				if side < 0.0:
					_cleft_heights.x = h - 0.6
				else:
					_cleft_heights.y = h - 0.6
		var front := cz + d * 0.5
		var top := h - 0.6
		_ragged_top(cx, top, cz, w)
		# Lumps of rock bulging out of the face (no flat slabs).
		var lumps := _rng.randi_range(3, 5) if absf(cx) < DETAIL_RANGE + 4.0 else 1
		for k in lumps:
			var s := _rng.randf_range(0.6, 1.5)
			_blob(Vector3(s * 1.2, s, s * 0.7), _mat("rock"), Vector3(cx + _rng.randf_range(-0.5, 0.5) * w, _rng.randf_range(0.3, top - 0.3), front - s * 0.15))
		if absf(cx) < DETAIL_RANGE:
			_splash_spots.append(Vector3(cx, 0.0, front + 0.2))
			_face_details(cx, w, top, front)
			# Clotted blood along the foot, where the waves hit.
			_blob(Vector3(w + 0.6, 0.18, 0.9), _mat("wound"), Vector3(cx, 0.0, front + 0.15))
			_blob(Vector3(w * 0.6, 0.14, 0.5), _mat("throat"), Vector3(cx + _rng.randf_range(-0.5, 0.5), 0.02, front + 0.35))
			# Meat squeezed out of the seam to the next chunk.
			for k in _rng.randi_range(1, 2):
				_blob(Vector3(0.35, 0.5, 0.3) * _rng.randf_range(0.7, 1.3), _mat("flesh"),
						Vector3(x + side * w, _rng.randf_range(0.3, top * 0.7), front - 0.05))
		x += side * w
		i += 1


## Boulders and bone spikes along the top edge (a ragged skyline).
func _ragged_top(cx: float, top: float, cz: float, w: float) -> void:
	for k in _rng.randi_range(2, 3):
		var s := _rng.randf_range(0.7, 1.3)
		_blob(Vector3(s * 1.3, s, s * 1.1), _mat("rock"), Vector3(cx + _rng.randf_range(-0.5, 0.5) * w, top + s * 0.2, cz + _rng.randf_range(-0.4, 0.4)))
	if _rng.randf() < 0.45:
		var base := Vector3(cx + _rng.randf_range(-0.4, 0.4) * w, top + 0.1, cz)
		var spike := PropMesh.horn(base, Vector3(_rng.randf_range(-0.4, 0.4), 1.0, _rng.randf_range(-0.2, 0.4)).normalized(),
				_rand_dir(), _rng.randf_range(0.8, 1.8), _rng.randf_range(0.12, 0.22), 0.4)
		_mesh_on(self, spike, _mat("old_bone"), Vector3.ZERO, Vector3.ONE)


## Bones half-buried in the face, dried blood streaked down it.
func _face_details(cx: float, w: float, top: float, front: float) -> void:
	for k in _rng.randi_range(1, 3):
		var at := Vector3(cx + _rng.randf_range(-0.4, 0.4) * w, _rng.randf_range(0.8, top - 0.8), front - 0.05)
		match _rng.randi() % 4:
			0:  # A rib curving across the face.
				var rib := PropMesh.horn(at, Vector3(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-0.6, 0.2), 0.25).normalized(),
						Vector3(0, -1, 0.3).normalized(), _rng.randf_range(1.0, 1.8), 0.09, 0.8)
				_mesh_on(self, rib, _mat("old_bone"), Vector3.ZERO, Vector3.ONE)
			1:  # A vertebra stuck in sideways.
				var mi := _mesh_on(self, PropMesh.vertebra(_rng), _mat("old_bone"), at, Vector3.ONE * _rng.randf_range(0.3, 0.45))
				mi.rotation = Vector3(_rng.randf_range(0.8, 1.6), _rng.randf() * TAU, _rng.randf_range(-0.4, 0.4))
			2:  # A long bone with knobbed ends.
				var dir := Vector3(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-0.7, 0.7), 0.15).normalized()
				var length := _rng.randf_range(1.2, 2.2)
				var path := PackedVector3Array([at - dir * length * 0.5, at, at + dir * length * 0.5])
				_mesh_on(self, PropMesh.sweep(path, PackedFloat32Array([0.09, 0.07, 0.09]), 6), _mat("old_bone"), Vector3.ZERO, Vector3.ONE)
				for end in [path[0], path[2]]:
					_blob(Vector3(0.22, 0.2, 0.2), _mat("old_bone"), end)
			3:  # A skull piece: a cracked dome with dark sockets.
				var s := _rng.randf_range(0.45, 0.7)
				_blob(Vector3(s, s * 0.85, s * 0.7), _mat("old_bone"), at)
				for sx: float in [-1.0, 1.0]:
					_blob(Vector3(s * 0.22, s * 0.2, 0.1), _mat("hole"), at + Vector3(sx * s * 0.2, -s * 0.05, s * 0.33))
	for k in _rng.randi_range(1, 3):  # Dried blood running down from the splash line and from cracks.
		var streak := BoxMesh.new()
		var run := _rng.randf_range(0.6, 1.8)
		streak.size = Vector3(_rng.randf_range(0.06, 0.16), run, 0.03)
		_mesh_on(self, streak, _mat("wound"), Vector3(cx + _rng.randf_range(-0.45, 0.45) * w, _rng.randf_range(0.2, 1.2) + run * 0.5, front + 0.02), Vector3.ONE)


## The cleft: splintered bone along both edges, sinew across it overhead,
## blood smeared through it on the ground.
func _build_cleft() -> void:
	for side: float in [-1.0, 1.0]:
		var edge := gap_x + side * gap_width * 0.5
		var height: float = _cleft_heights.x if side < 0.0 else _cleft_heights.y
		for i in _rng.randi_range(5, 8):
			var y := _rng.randf_range(0.3, height - 0.5)
			var at := Vector3(edge - side * y * 0.07, y, _rng.randf_range(-0.9, 0.9))  # Follows the lean.
			var shard := PropMesh.horn(at, Vector3(-side, _rng.randf_range(-0.4, 0.4), _rng.randf_range(-0.3, 0.5)).normalized(),
					_rand_dir(), _rng.randf_range(0.15, 0.4), _rng.randf_range(0.04, 0.08), 0.3)
			_mesh_on(self, shard, _mat("old_bone"), Vector3.ZERO, Vector3.ONE)
		for i in _rng.randi_range(2, 4):  # Blood smeared down the edge.
			var streak := BoxMesh.new()
			streak.size = Vector3(0.05, _rng.randf_range(0.8, 2.0), 0.4)
			_mesh_on(self, streak, _mat("wound"), Vector3(edge + side * 0.02, _rng.randf_range(0.5, 2.0), _rng.randf_range(-0.6, 0.6)), Vector3.ONE)
	for i in _rng.randi_range(3, 5):
		var y := _rng.randf_range(2.4, minf(_cleft_heights.x, _cleft_heights.y) - 0.5)
		var z := _rng.randf_range(-0.8, 0.8)
		var half := gap_width * 0.5 - y * 0.07
		_strand(Vector3(gap_x - half, y, z), Vector3(gap_x + half, y + _rng.randf_range(-0.3, 0.3), z), 0.035, 0.2)
	_blob(Vector3(gap_width * 0.9, 0.025, DEPTH + 1.6), _mat("wound"), Vector3(gap_x, 0.0, 0.3))


## A hint of the old world: a couple of rusted pipes jutting out of the rock and
## a cable hanging down by the cleft (sparking).
func _build_tech() -> void:
	for i in 2:
		var x := gap_x + (1.0 if i == 0 else -1.0) * _rng.randf_range(3.0, 9.0)
		var at := Vector3(x, _rng.randf_range(1.5, 3.5), DEPTH * 0.5 - 0.2)
		var dir := Vector3(_rng.randf_range(-0.3, 0.3), _rng.randf_range(-0.3, 0.1), 1.0).normalized()
		var path := PackedVector3Array([at, at + dir * 0.5, at + dir * 0.9])
		_mesh_on(self, PropMesh.sweep(path, PackedFloat32Array([0.13, 0.13, 0.12]), 8), _mat("metal"), Vector3.ZERO, Vector3.ONE)
		_blob(Vector3(0.2, 0.2, 0.06), _mat("hole"), path[2] + dir * 0.02)
		# Something dark dribbling out of it.
		var drip := BoxMesh.new()
		drip.size = Vector3(0.07, at.y - 0.3, 0.03)
		_mesh_on(self, drip, _mat("wound"), Vector3(path[2].x, (at.y - 0.3) * 0.5 + 0.1, DEPTH * 0.5 + 0.02), Vector3.ONE)
	var side := 1.0 if _rng.randf() < 0.5 else -1.0
	var from := Vector3(gap_x + side * _rng.randf_range(1.2, 2.5), minf(_cleft_heights.x, _cleft_heights.y) - 0.6, DEPTH * 0.5)
	var tip := from + Vector3(-side * 0.3, -_rng.randf_range(2.0, 3.0), 0.4)
	_loose_cable(from, (from + tip) * 0.5 + Vector3(0, 0, 0.3), tip, 0.045, true)


# --- Blood waves ---

## A wave of blood slapping into the foot of the wall: a crest rolls in and
## surges up the face, falling back, and a spray of drops flies up off it.
func _splash(power: float) -> void:
	var spot := _splash_spots[_rng.randi() % _splash_spots.size()] + Vector3(_rng.randf_range(-0.7, 0.7), 0, 0)
	if absf(spot.x - gap_x) < gap_width:
		return  # Not in the cleft (the road).
	# The crest.
	var crest := _blob(Vector3(2.0 * power + 0.6, 0.05, 0.7), _mat("wound"), spot + Vector3(0, 0.02, 0.7))
	crest.rotation.y = 0.0
	var tween := crest.create_tween()
	tween.set_parallel(true)
	tween.tween_property(crest, "position:z", spot.z, 0.22).set_ease(Tween.EASE_IN)
	tween.tween_property(crest, "scale:y", 0.5 + 0.6 * power, 0.22).set_ease(Tween.EASE_OUT)
	tween.chain().tween_property(crest, "scale:y", 0.04, 0.55).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(crest.queue_free)
	# The spray.
	var p := CPUParticles3D.new()
	p.emitting = false
	p.local_coords = true
	p.mesh = FX.blood_drop_mesh()
	p.one_shot = true
	p.explosiveness = 0.8
	p.amount = int(20 + 30 * power)
	p.lifetime = 1.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.6 + 0.5 * power, 0.05, 0.15)
	p.direction = Vector3(0, 1, 0.35)
	p.spread = 22.0
	p.initial_velocity_min = 2.0 + 1.5 * power
	p.initial_velocity_max = 3.0 + 3.0 * power
	p.gravity = Vector3(0, -12, 0)
	p.scale_amount_min = 1.4
	p.scale_amount_max = 3.0
	p.color_ramp = FX.blood_ramp()
	p.color_initial_ramp = FX.blood_variation()
	p.position = spot + Vector3(0, 0.1, 0.05)
	add_child(p)
	p.finished.connect(p.queue_free)
	p.emitting = true
