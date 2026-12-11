class_name SpineProp
extends PropBase
## A biomechanical "pipe" built like a spine (Jacob's sketch: Alien-style):
## dark chitin vertebrae with wet sinew joints, curved bone hooks, tendons
## spiralling round it, and an open mouth of raw flesh at the end that gushes
## blood. Nothing about it is neat: the legs bend and sag, every section is
## tilted, sized and dented differently, and the hooks follow no pattern.
## The tech is dead and still; only the flesh lives: on each heartbeat a squeeze
## wave runs through the sinew joints toward the mouth (the blood being pumped
## through), the mouth swells, then it gushes.
##
## One base, five kinds (`Kind`) that turn the dials: how much flesh, how many
## wires (some cut and sparking), how much glowing tech, how much of it is
## swallowed by meat. `pick_kind` leans on the zone's corruption: near the tree
## it's mostly overgrown and bleeding; further away more tech and wiring.
## Shapes: lying half-sunk along the road, a riser sticking up, or an elbow (up,
## then out away from the road). Call `setup()` before adding it to the tree.
## Lives in World's scenery, so it slides with the ground.

enum Shape { LYING, RISER, ELBOW }
enum Kind { TECH, WIRED, BLEEDING, OVERGROWN, COCOON }

## The dials per kind.
## flesh 0..1: tendons, sinew strands, mounds, and flesh (not metal) clamps on the wires.
## tech 0..1: chance of a glowing seam on a section. ports 0..1: chance of a glowing port box.
## wires: cables per leg. cut 0..1: share of them cut, hanging loose and sparking.
## sheath 0..1: how much of the spine is swallowed by a lumpy meat sheath (1 = cocoon).
## wounds: extra bleeding wounds in the meat.
const KINDS := {
	Kind.TECH: {"flesh": 0.15, "tech": 0.6, "ports": 0.45, "wires": 3, "cut": 0.0, "sheath": 0.0, "wounds": 0},
	Kind.WIRED: {"flesh": 0.35, "tech": 0.2, "ports": 0.15, "wires": 5, "cut": 0.6, "sheath": 0.0, "wounds": 0},
	Kind.BLEEDING: {"flesh": 0.55, "tech": 0.12, "ports": 0.0, "wires": 1, "cut": 0.5, "sheath": 0.0, "wounds": 0},
	Kind.OVERGROWN: {"flesh": 0.9, "tech": 0.1, "ports": 0.0, "wires": 2, "cut": 0.8, "sheath": 0.55, "wounds": 1},
	Kind.COCOON: {"flesh": 1.0, "tech": 0.0, "ports": 0.0, "wires": 0, "cut": 0.0, "sheath": 1.0, "wounds": 3},
}
## How often each kind shows up next to the tree (corruption 1) and far from it (0).
const WEIGHTS_NEAR := {Kind.TECH: 0.05, Kind.WIRED: 0.1, Kind.BLEEDING: 0.3, Kind.OVERGROWN: 0.3, Kind.COCOON: 0.25}
const WEIGHTS_FAR := {Kind.TECH: 0.35, Kind.WIRED: 0.35, Kind.BLEEDING: 0.2, Kind.OVERGROWN: 0.1, Kind.COCOON: 0.0}

const GRAVITY := 14.0
## Chance that a beat makes it gush, and that a gush is a big one.
const GUSH_CHANCE := 0.75
const BIG_CHANCE := 0.3
## The squeeze wave: seconds per joint on its way to the mouth, how long each
## joint bulges, and how much (sideways; a little lengthways).
const WAVE_STEP := 0.05
const WAVE_WIDTH := 0.07
const BULGE := 0.4
## How much the mouth swells as the wave arrives.
const MOUTH_SWELL := 0.25
## Samples per leg centre line.
const CURVE_SAMPLES := 24

var shape: Shape = Shape.LYING
var kind: Kind = Kind.BLEEDING
## +1 = right of the road, -1 = left. The blood gushes outward, away from the road.
var side: float = 1.0

var _dials: Dictionary
var _r: float = 0.4
var _joints: Array = []  # [MeshInstance3D, base scale], base to mouth.
var _mouth_parts: Array = []  # [Node3D, base scale]
var _mouth := Vector3.ZERO
var _gush_dir := Vector3.UP
var _gush: CPUParticles3D
var _last_phase: float = 0.0
var _wave_time: float = -1.0  # Seconds since this beat's squeeze wave started (< 0 = none).
var _pending_spurt: int = 0  # 0 none, 1 spurt, 2 big gush (fires when the wave reaches the mouth).
var _legs: Array = []  # [curve: PackedVector3Array, upright: bool]
var _wounds: Array = []  # CPUParticles3D, one per extra wound (spurt on the beat).


## Picks a kind for a spine, leaning on how close to the tree the zone is.
static func pick_kind(rng: RandomNumberGenerator, corruption: float) -> Kind:
	var total := 0.0
	var weights := {}
	for k in WEIGHTS_NEAR:
		weights[k] = lerpf(WEIGHTS_FAR[k], WEIGHTS_NEAR[k], corruption)
		total += weights[k]
	var roll := rng.randf() * total
	for k in weights:
		roll -= weights[k]
		if roll <= 0.0:
			return k
	return Kind.BLEEDING


func setup(p_side: float, p_seed: int, p_kind: Kind = Kind.BLEEDING) -> void:
	side = p_side
	kind = p_kind
	_rng.seed = p_seed
	var roll := _rng.randf()
	shape = Shape.LYING if roll < 0.4 else (Shape.RISER if roll < 0.7 else Shape.ELBOW)


func _ready() -> void:
	_dials = KINDS.get(kind, KINDS[Kind.BLEEDING])
	_r = _rng.randf_range(0.34, 0.52)
	match shape:
		Shape.LYING:
			_build_lying()
		Shape.RISER:
			_build_riser()
		Shape.ELBOW:
			_build_elbow()
	_dress()
	_build_emitters()
	var moving: Array = []  # The squeeze wave scales these.
	for j in _joints:
		moving.append(j[0])
	for part in _mouth_parts:
		moving.append(part[0])
	_merge_static(moving)
	_last_phase = Heartbeat.phase(Heartbeat.delay_at(global_position.z))


func _process(delta: float) -> void:
	_tick_sparks(delta)
	var phase := Heartbeat.phase(Heartbeat.delay_at(global_position.z))
	if phase < _last_phase:
		_wave_time = 0.0
		if _rng.randf() < GUSH_CHANCE:
			_pending_spurt = 2 if _rng.randf() < BIG_CHANCE else 1
		for wound: CPUParticles3D in _wounds:
			if _rng.randf() < 0.6:
				wound.restart()
	_last_phase = phase
	if _wave_time < 0.0:
		return
	_wave_time += delta
	var n := _joints.size()
	for k in n:
		var x := (_wave_time - k * WAVE_STEP) / WAVE_WIDTH
		var b := exp(-x * x)
		var joint: MeshInstance3D = _joints[k][0]
		joint.scale = _joints[k][1] * Vector3(1.0 + BULGE * b, 1.0 + BULGE * 0.3 * b, 1.0 + BULGE * b)
	var arrive := n * WAVE_STEP
	var m := (_wave_time - arrive) / 0.1
	for part in _mouth_parts:
		(part[0] as Node3D).scale = part[1] * (1.0 + MOUTH_SWELL * exp(-m * m))
	if _pending_spurt > 0 and _wave_time >= arrive:
		_spurt(_pending_spurt == 2)
		_pending_spurt = 0
	if _wave_time > arrive + 0.4:
		_wave_time = -1.0


# --- Shapes ---

## Half sunk, running along the road; the base dives into flesh, the mouth at the far end.
func _build_lying() -> void:
	var length := _rng.randf_range(4.0, 6.5)
	var y := _r * 0.45
	var a := Vector3(0, y, length * 0.5)
	var b := Vector3(_rng.randf_range(-0.4, 0.4), y + _r * 0.3, -length * 0.5)
	var curve := _leg_curve(a, b, false)
	var end_axis := _build_leg(curve, false)
	_mound(a - Vector3(0, y, 0), _r * 2.4)
	if _dials.flesh > 0.4:
		_tendon(curve, _rng.randf_range(1.0, 2.0), _rng.randf() * TAU)
	_build_mouth(b, end_axis)
	_gush_dir = (end_axis * 0.6 + Vector3.UP * 1.2 + Vector3(side * 0.6, 0, 0)).normalized()


## Sticking up out of a flesh mound, leaning and bowed, the mouth at the top.
func _build_riser() -> void:
	var height := _rng.randf_range(1.8, 3.2)
	var a := Vector3.ZERO
	var b := Vector3(_rng.randf_range(-0.35, 0.35), height, _rng.randf_range(-0.35, 0.35))
	var curve := _leg_curve(a, b, true)
	var end_axis := _build_leg(curve, true)
	_mound(Vector3.ZERO, _r * 2.8)
	_tendons_and_strands(curve)
	_build_mouth(b, end_axis)
	_gush_dir = (end_axis * 1.0 + Vector3(side * 0.45, 0.3, _rng.randf_range(-0.25, 0.25))).normalized()


## Up out of the ground, a knotted joint, then out sideways away from the road, sagging.
func _build_elbow() -> void:
	var height := _rng.randf_range(1.2, 2.0)
	var reach := _rng.randf_range(1.6, 2.6)
	var a := Vector3.ZERO
	var corner := Vector3(_rng.randf_range(-0.2, 0.2), height, _rng.randf_range(-0.2, 0.2))
	var b := corner + Vector3(side * reach, _rng.randf_range(-0.3, 0.2), _rng.randf_range(-0.4, 0.4))
	var column := _leg_curve(a, corner, true)
	_build_leg(column, true)
	# The knot: a fat, dented section turned crosswise in the bend.
	var knot := _mesh_on(self, PropMesh.vertebra(_rng), _mat("chitin"), corner, Vector3(_r * 1.3, _r * 2.2, _r * 1.3))
	knot.basis = PropMesh.basis_along((Vector3.UP + (b - corner).normalized()).normalized()).scaled(knot.scale)
	for i in 3:
		_blob(Vector3.ONE * _r * _rng.randf_range(0.9, 1.5), _mat("flesh"), corner + _rand_dir() * _r)
	var start := corner + (b - corner).normalized() * _r * 0.9
	var arm := _leg_curve(start, b, false)
	var end_axis := _build_leg(arm, false)
	_mound(Vector3.ZERO, _r * 2.6)
	_tendons_and_strands(column)
	_build_mouth(b, end_axis)
	_gush_dir = (end_axis + Vector3.UP * 0.7).normalized()


# --- Spine ---

## The centre line of a leg from `a` to `b`, bent and sagging a little so it
## isn't ruler-straight. A standing leg bows to one side; a lying one undulates
## up and down (dipping into the ground in places) and sideways.
func _leg_curve(a: Vector3, b: Vector3, upright: bool) -> PackedVector3Array:
	var axis := (b - a).normalized()
	var length := a.distance_to(b)
	var p := PropMesh.perpendiculars(axis)
	var bow_dir: Vector3
	if upright:
		var ang := _rng.randf() * TAU
		bow_dir = p[0] * cos(ang) + p[1] * sin(ang)
	else:
		bow_dir = Vector3.UP * (-1.0 if _rng.randf() < 0.5 else 1.0)
	var wiggle_dir: Vector3 = p[0] if abs(p[0].y) < 0.5 else p[1]
	var bow := length * _rng.randf_range(0.03, 0.08)
	var wiggle := length * _rng.randf_range(0.02, 0.05)
	var freq := _rng.randf_range(1.0, 2.2)
	var phase := _rng.randf() * TAU
	var curve := PackedVector3Array()
	for i in CURVE_SAMPLES:
		var t := float(i) / (CURVE_SAMPLES - 1)
		var env := sin(PI * t)
		curve.append(a.lerp(b, t) + bow_dir * env * bow + wiggle_dir * env * sin(t * TAU * freq + phase) * wiggle)
	return curve


## A point on a sampled curve, t = 0..1.
func _curve_at(curve: PackedVector3Array, t: float) -> Vector3:
	var f := clampf(t, 0.0, 1.0) * (curve.size() - 1)
	var k := mini(int(f), curve.size() - 2)
	return curve[k].lerp(curve[k + 1], f - k)


func _curve_tangent(curve: PackedVector3Array, t: float) -> Vector3:
	return (_curve_at(curve, t + 0.02) - _curve_at(curve, t - 0.02)).normalized()


func _curve_length(curve: PackedVector3Array) -> float:
	var total := 0.0
	for i in curve.size() - 1:
		total += curve[i].distance_to(curve[i + 1])
	return total


## Vertebrae along a leg's curve, with sinew joints, hooks and seams. Every
## section is its own dented mesh, sized and tilted a little differently.
## `upright` = the leg stands up (hooks all round, curling down); otherwise it
## lies sideways (hooks mostly on top sweeping back, ribs off the sides curling
## down). Returns the direction the leg points at its end (for the mouth).
func _build_leg(curve: PackedVector3Array, upright: bool) -> Vector3:
	_legs.append([curve, upright])
	var length := _curve_length(curve)
	var count := maxi(2, int(round(length / (_r * 1.5))))
	var seg_len := length / count
	for k in count:
		var t := (k + 0.5) / count
		var tangent := _curve_tangent(curve, t)
		var tilt_axis := Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1)).normalized()
		var pivot := Node3D.new()
		pivot.position = _curve_at(curve, t)
		pivot.basis = PropMesh.basis_along(tangent) * Basis(tilt_axis, _rng.randf_range(-0.14, 0.14))
		add_child(pivot)
		# In the pivot's space: Y runs along the spine toward the mouth.
		var girth := _r * _rng.randf_range(0.86, 1.1)
		var body := _mesh_on(pivot, PropMesh.vertebra(_rng), _mat("chitin"), Vector3.ZERO,
				Vector3(girth, seg_len * _rng.randf_range(0.78, 0.92), girth))
		body.rotation.y = _rng.randf() * TAU
		if k < count - 1:
			var joint_scale := Vector3(_r * _rng.randf_range(0.85, 1.05), seg_len * 0.42, _r * _rng.randf_range(0.85, 1.05))
			var joint := _mesh_on(pivot, PropMesh.joint(), _mat("flesh"), Vector3(0, seg_len * 0.5, 0), joint_scale)
			_joints.append([joint, joint_scale])
		if _rng.randf() < _dials.tech:
			var seam := TorusMesh.new()
			seam.inner_radius = girth * 0.98
			seam.outer_radius = girth * 1.06
			seam.rings = 12
			seam.ring_segments = 4
			_mesh_on(pivot, seam, _mat("glow"), Vector3(0, seg_len * _rng.randf_range(-0.25, 0.25), 0), Vector3.ONE)
		if _rng.randf() < _dials.ports:
			_port(pivot, girth, seg_len)
		_hooks_on(pivot, upright)
	return _curve_tangent(curve, 0.98)


## A random spread of hooks on one section: no pattern down the spine.
func _hooks_on(pivot: Node3D, upright: bool) -> void:
	# The world's "up" as seen from the section, flattened across it.
	var up_local := pivot.basis.inverse() * Vector3.UP
	up_local.y = 0.0
	up_local = up_local.normalized() if up_local.length() > 0.05 else Vector3.FORWARD
	var lateral := Vector3.UP.cross(up_local).normalized()
	if upright:
		for i in _rng.randi_range(0, 3):
			var ang := _rng.randf() * TAU
			_hook(pivot, Vector3(cos(ang), _rng.randf_range(-0.1, 0.4), sin(ang)).normalized(),
					Vector3.DOWN, _rng.randf_range(0.7, 2.0))
		return
	if _rng.randf() < 0.7:  # On top, sweeping back (toward the base) at its own angle.
		var out := (up_local + lateral * _rng.randf_range(-0.5, 0.5) + Vector3(0, _rng.randf_range(-0.3, 0.3), 0)).normalized()
		_hook(pivot, out, Vector3.DOWN, _rng.randf_range(0.9, 2.4))
	for s in [-1.0, 1.0]:  # Ribs off the sides, curling down into the ground.
		if _rng.randf() < 0.6:
			var out: Vector3 = (lateral * s * _rng.randf_range(0.6, 1.0) + up_local * _rng.randf_range(0.2, 0.7)).normalized()
			_hook(pivot, out, -up_local, _rng.randf_range(0.7, 1.8))
	if _rng.randf() < 0.25:  # A small one at an odd angle.
		var ang := _rng.randf() * TAU
		_hook(pivot, Vector3(cos(ang), _rng.randf_range(-0.5, 0.5), sin(ang)).normalized(), _rand_dir(), _rng.randf_range(0.4, 0.9))


## A curved bone hook off a section (in the section's space), `size` in radii.
## Each has its own thickness, bend and wobble; now and then one is snapped short.
func _hook(pivot: Node3D, out: Vector3, curl: Vector3, size: float) -> void:
	var length := _r * size
	if _rng.randf() < 0.15:
		length *= _rng.randf_range(0.3, 0.5)
	var width := _r * _rng.randf_range(0.13, 0.28)
	var mesh := PropMesh.horn(out * _r * 0.92, out, curl, length, width,
			_rng.randf_range(0.3, 0.9), _rand_dir())
	_mesh_on(pivot, mesh, _mat("bone"), Vector3.ZERO, Vector3.ONE)


## The open mouth at the spine's end: ribbed rings of raw flesh round a dark
## throat, with bone teeth curling inward. The blood comes out here. The flesh
## rings swell as the squeeze wave arrives.
func _build_mouth(at: Vector3, axis: Vector3) -> void:
	var holder := Node3D.new()
	holder.position = at
	holder.basis = PropMesh.basis_along(axis) * Basis(Vector3.RIGHT, _rng.randf_range(-0.15, 0.15))
	add_child(holder)
	var throat := CylinderMesh.new()
	throat.top_radius = _r * 0.75
	throat.bottom_radius = _r * 0.75
	throat.height = 0.08
	throat.radial_segments = 12
	_mesh_on(holder, throat, _mat("throat"), Vector3(0, -0.02, 0), Vector3.ONE)
	var lips := [[_r * 0.6, _r * 1.1, _mat("wound"), 0.0], [_r * 0.85, _r * 1.3, _mat("flesh"), -_r * 0.3]]
	for lip in lips:
		var ring := TorusMesh.new()
		ring.inner_radius = lip[0]
		ring.outer_radius = lip[1]
		ring.rings = 14
		ring.ring_segments = 8
		var squash := Vector3(_rng.randf_range(0.85, 1.1), 1.0, _rng.randf_range(0.85, 1.1))
		var mi := _mesh_on(holder, ring, lip[2], Vector3(0, lip[3], 0), squash)
		_mouth_parts.append([mi, squash])
	for i in _rng.randi_range(4, 7):
		var ang := _rng.randf() * TAU
		var rim := Vector3(cos(ang), 0, sin(ang))
		var tooth := PropMesh.horn(rim * _r * 0.8, (Vector3.UP * 0.8 + rim * 0.4).normalized(), -rim,
				_r * _rng.randf_range(0.35, 0.9), _r * _rng.randf_range(0.06, 0.12), _rng.randf_range(0.3, 0.8), _rand_dir())
		_mesh_on(holder, tooth, _mat("bone"), Vector3.ZERO, Vector3.ONE)
	_mouth = at + axis * 0.08


# --- Dressing (per kind) ---

## Wires, meat and wounds, by the kind's dials, on every leg.
func _dress() -> void:
	var cocoon: bool = _dials.sheath >= 0.95
	for leg in _legs:
		var curve: PackedVector3Array = leg[0]
		for i in int(_dials.wires):
			_wire(curve, _rng.randf() < _dials.cut)
		if cocoon:
			_sheath(curve, 0.0, 0.93, 1.4, true)
		elif _dials.sheath > 0.0:
			for i in _rng.randi_range(1, 2):
				var span: float = _dials.sheath * _rng.randf_range(0.5, 0.9)
				var t0 := _rng.randf_range(0.0, 1.0 - span)
				_sheath(curve, t0, t0 + span, 1.3, false)
	if cocoon:
		var base: Vector3 = (_legs[0][0] as PackedVector3Array)[0]
		_mound(base * Vector3(1, 0, 1), _r * 3.2)
	for i in int(_dials.wounds):
		_wound_spot(_legs[_rng.randi() % _legs.size()][0], 1.4 if cocoon else 1.3)


## One cable along a leg at its own angle round the spine, winding a little,
## held on by clamps (flesh grown over it, or metal on cleaner spines). A cut one
## stops partway, droops off toward the ground, and sparks at its frayed end.
func _wire(curve: PackedVector3Array, cut: bool) -> void:
	var axis := (curve[curve.size() - 1] - curve[0]).normalized()
	var p := PropMesh.perpendiculars(axis)
	var ang := _rng.randf() * TAU
	var drift := _rng.randf_range(-1.5, 1.5)
	var gap := _r * _rng.randf_range(1.12, 1.25)
	var thick := _r * _rng.randf_range(0.08, 0.14)
	var t_end := _rng.randf_range(0.3, 0.85) if cut else 0.97
	var steps := maxi(4, int(_curve_length(curve) * t_end * 6.0))
	var path := PackedVector3Array()
	var radii := PackedFloat32Array()
	for i in steps + 1:
		var t := t_end * i / steps
		var tangent := _curve_tangent(curve, t)
		var u: Vector3 = (p[0] - tangent * p[0].dot(tangent)).normalized()
		var v := tangent.cross(u)
		var a := ang + drift * t + 0.15 * sin(t * 17.0)
		path.append(_curve_at(curve, t) + (u * cos(a) + v * sin(a)) * gap)
		radii.append(thick)
	var held := path.size()
	if cut:
		var end := path[path.size() - 1]
		var out := (end - _curve_at(curve, t_end)).normalized()
		var tip := end + out * 0.35 + Vector3(0, -_rng.randf_range(0.3, 1.0), 0)
		tip.y = maxf(tip.y, 0.08)
		var mid := end + out * 0.45
		for i in range(1, 6):
			path.append(PropMesh.bezier(end, mid, tip, i / 5.0))
			radii.append(thick)
		var dir := (tip - mid).normalized()
		for k in 3:  # Frayed copper strands.
			var strand := PropMesh.horn(tip, (dir + _rand_dir() * 0.6).normalized(), _rand_dir(),
					thick * _rng.randf_range(2.0, 4.0), thick * 0.35, 0.3)
			_mesh_on(self, strand, _mat("copper"), Vector3.ZERO, Vector3.ONE)
		_add_spark(tip, dir)
	_mesh_on(self, PropMesh.sweep(path, radii, 5), _cable_mat(), Vector3.ZERO, Vector3.ONE)
	# Clamps along the held part.
	var every := maxi(2, int(steps / maxf(1.0, _curve_length(curve) * t_end / 0.9)))
	for i in range(every, held - 1, every):
		if _dials.flesh >= 0.3:
			_blob(Vector3(thick * 4.0, thick * 3.0, thick * 4.0), _mat("flesh"), path[i])
		else:
			_blob(Vector3.ONE * thick * 2.6, _mat("chitin"), path[i])


## A lumpy sleeve of meat swallowing part of a leg (t0..t1), pinched in at its
## ends, with tumours on it. `gaps` lets the chitin glint through in a few places
## (cocoon). Hooks long enough poke out through it.
func _sheath(curve: PackedVector3Array, t0: float, t1: float, thick: float, gaps: bool) -> void:
	var steps := maxi(6, int(_curve_length(curve) * (t1 - t0) * 8.0))
	var ph1 := _rng.randf() * TAU
	var ph2 := _rng.randf() * TAU
	var ph3 := _rng.randf() * TAU
	var ph4 := _rng.randf() * TAU
	var path := PackedVector3Array()
	var radii := PackedFloat32Array()
	for i in steps + 1:
		var f := float(i) / steps
		var t := lerpf(t0, t1, f)
		path.append(_curve_at(curve, t))
		var taper := smoothstep(0.0, 0.12, f) * (1.0 - smoothstep(0.88, 1.0, f))
		var r := _r * lerpf(0.9, thick, taper) * (1.0 + 0.16 * sin(t * 31.0 + ph1) + 0.1 * sin(t * 67.0 + ph2))
		if gaps:
			r *= 1.0 - 0.3 * pow(maxf(sin(t * 13.0 + ph3), 0.0), 8.0)
		radii.append(r)
	var lumps := func(ring: int, angle: float) -> float:
		return 1.0 + 0.14 * sin(angle * 3.0 + ring * 0.6 + ph4) + 0.08 * sin(angle * 5.0 - ring * 0.9)
	_mesh_on(self, PropMesh.sweep(path, radii, 10, PackedColorArray(), true, lumps), _mat("flesh"), Vector3.ZERO, Vector3.ONE)
	var axis := (curve[curve.size() - 1] - curve[0]).normalized()
	var p := PropMesh.perpendiculars(axis)
	for i in int(_curve_length(curve) * (t1 - t0) * 2.0 * _dials.sheath) + 1:
		var t := _rng.randf_range(t0 + 0.05, t1 - 0.05)
		var ang := _rng.randf() * TAU
		var out: Vector3 = p[0] * cos(ang) + p[1] * sin(ang)
		var size := _r * _rng.randf_range(0.5, 1.1)
		_blob(Vector3(size, size * 0.8, size), _mat("wound") if _rng.randf() < 0.2 else _mat("flesh"),
				_curve_at(curve, t) + out * _r * thick * 0.75)
	if _dials.tech > 0.0:  # Faint cold glow from tech buried under the meat.
		for i in _rng.randi_range(1, 2):
			var ang := _rng.randf() * TAU
			var out: Vector3 = p[0] * cos(ang) + p[1] * sin(ang)
			_blob(Vector3.ONE * _r * 0.16, _mat("glow"), _curve_at(curve, _rng.randf_range(t0, t1)) + out * _r * thick * 0.95)


## An extra wound in the meat that spurts a little on the beat and drips.
func _wound_spot(curve: PackedVector3Array, thick: float) -> void:
	var t := _rng.randf_range(0.25, 0.85)
	var p := PropMesh.perpendiculars(_curve_tangent(curve, t))
	var ang := _rng.randf() * TAU
	var out: Vector3 = (p[0] * cos(ang) + p[1] * sin(ang) + Vector3.UP * 0.6).normalized()
	var pos := _curve_at(curve, t) + out * _r * thick * 0.9
	_blob(Vector3(_r * 0.6, _r * 0.45, _r * 0.6), _mat("wound"), pos)
	var spurt := CPUParticles3D.new()
	spurt.emitting = false
	spurt.one_shot = true
	spurt.local_coords = true
	spurt.mesh = FX.blood_drop_mesh()
	spurt.amount = 28
	spurt.lifetime = 0.7
	spurt.explosiveness = 0.5
	spurt.direction = (out + Vector3.UP * 0.5).normalized()
	spurt.spread = 20.0
	spurt.initial_velocity_min = 2.0
	spurt.initial_velocity_max = 3.5
	spurt.gravity = Vector3(0, -GRAVITY, 0)
	spurt.scale_amount_min = 0.8
	spurt.scale_amount_max = 2.0
	spurt.color_ramp = FX.blood_ramp()
	spurt.color_initial_ramp = FX.blood_variation()
	spurt.position = pos
	add_child(spurt)
	_wounds.append(spurt)
	# A drop now and then (a drop every 0.1 s sat at the wound as a constant red square).
	var drip := CPUParticles3D.new()
	drip.local_coords = true
	drip.mesh = FX.blood_drop_mesh()
	drip.amount = 1
	drip.lifetime = 0.9
	drip.lifetime_randomness = 0.4
	drip.direction = out
	drip.spread = 40.0
	drip.initial_velocity_min = 0.2
	drip.initial_velocity_max = 0.6
	drip.gravity = Vector3(0, -GRAVITY, 0)
	drip.color_ramp = FX.blood_ramp()
	drip.position = pos
	add_child(drip)


## A small glowing port box set into a section's side (tech).
func _port(pivot: Node3D, girth: float, seg_len: float) -> void:
	var holder := Node3D.new()
	holder.rotation.y = _rng.randf() * TAU
	pivot.add_child(holder)
	var box := BoxMesh.new()
	box.size = Vector3(_r * 0.35, seg_len * 0.45, _r * 0.55)
	_mesh_on(holder, box, _mat("chitin"), Vector3(girth * 0.98, 0, 0), Vector3.ONE)
	var face := BoxMesh.new()
	face.size = Vector3(0.02, seg_len * 0.2, _r * 0.3)
	_mesh_on(holder, face, _mat("glow"), Vector3(girth * 0.98 + _r * 0.18, 0, 0), Vector3.ONE)
	if _rng.randf() < 0.35:  # Some broken ports smoke.
		var vent := SmokeVent.new()
		vent.strength = _rng.randf_range(0.4, 0.7)
		vent.position = Vector3(girth * 0.98 + _r * 0.2, 0, 0)
		holder.add_child(vent)


# --- Flesh ---

## Tendons spiralling up a standing leg, and sinew strands pulled taut to the ground.
func _tendons_and_strands(curve: PackedVector3Array) -> void:
	for i in int(round(_dials.flesh * 2.0)):
		_tendon(curve, _rng.randf_range(1.0, 2.2), PI * i + _rng.randf_range(-0.5, 0.5))
	for i in int(round(_dials.flesh * 3.0)):
		var at := _curve_at(curve, _rng.randf_range(0.3, 0.8))
		var ang := _rng.randf() * TAU
		var out := Vector3(cos(ang), 0, sin(ang))
		var foot := at * Vector3(1, 0, 1) + out * _rng.randf_range(1.0, 1.8) + Vector3(0, -0.05, 0)
		_strand(at + out * _r * 0.9, foot, _r * _rng.randf_range(0.06, 0.1))


## A lumpy tendon wound round the spine along its curve, `turns` times.
func _tendon(curve: PackedVector3Array, turns: float, start_angle: float) -> void:
	var axis := (curve[curve.size() - 1] - curve[0]).normalized()
	var p := PropMesh.perpendiculars(axis)
	var length := _curve_length(curve)
	var steps := int(length * 10.0)
	var bump1 := _rng.randf() * TAU
	var bump2 := _rng.randf() * TAU
	var path := PackedVector3Array()
	var radii := PackedFloat32Array()
	for i in steps + 1:
		var t := float(i) / steps
		var tangent := _curve_tangent(curve, t)
		# Keep the winding frame square to the bent spine at this point.
		var u: Vector3 = (p[0] - tangent * p[0].dot(tangent)).normalized()
		var v := tangent.cross(u)
		var ang := start_angle + t * turns * TAU
		path.append(_curve_at(curve, t) + (u * cos(ang) + v * sin(ang)) * _r * 1.12)
		radii.append(_r * (0.11 + 0.05 * sin(t * 23.0 + bump1) + 0.03 * sin(t * 51.0 + bump2)))
	_mesh_on(self, PropMesh.sweep(path, radii, 6), _mat("flesh"), Vector3.ZERO, Vector3.ONE)


# --- Blood ---

func _build_emitters() -> void:
	_gush = CPUParticles3D.new()
	_gush.emitting = false
	_gush.one_shot = true
	_gush.local_coords = true  # The blood moves with the spine (which slides with the ground).
	_gush.mesh = FX.blood_drop_mesh()
	_gush.lifetime = 1.0
	_gush.explosiveness = 0.45  # Pours out over ~0.55 s.
	_gush.direction = _gush_dir
	_gush.spread = 12.0
	_gush.gravity = Vector3(0, -GRAVITY, 0)
	_gush.scale_amount_min = 1.0
	_gush.scale_amount_max = 3.0
	_gush.color_ramp = FX.blood_ramp()
	_gush.color_initial_ramp = FX.blood_variation()
	_gush.position = _mouth
	add_child(_gush)

	# A drop now and then (a drop every 0.1 s sat at the mouth as a constant red square).
	var drip := CPUParticles3D.new()
	drip.local_coords = true
	drip.mesh = FX.blood_drop_mesh()
	drip.amount = 2
	drip.lifetime = 0.8
	drip.lifetime_randomness = 0.4
	drip.direction = _gush_dir
	drip.spread = 35.0
	drip.initial_velocity_min = 0.3
	drip.initial_velocity_max = 0.9
	drip.gravity = Vector3(0, -GRAVITY, 0)
	drip.scale_amount_min = 0.6
	drip.scale_amount_max = 1.2
	drip.color_ramp = FX.blood_ramp()
	drip.position = _mouth
	add_child(drip)


## One beat's spurt of blood; `big` = a heavy gush that reaches further.
func _spurt(big: bool) -> void:
	var speed := _rng.randf_range(6.0, 7.5) if big else _rng.randf_range(4.0, 5.2)
	_gush.amount = 160 if big else 70
	_gush.initial_velocity_min = speed * 0.8
	_gush.initial_velocity_max = speed
	_gush.restart()

	# Splat on the ground where the stream lands (worked out in the spine's own
	# space, so it still lands right while the spine slides along).
	var vy := _gush_dir.y * speed
	var h := _mouth.y
	var t := (vy + sqrt(vy * vy + 2.0 * GRAVITY * h)) / GRAVITY
	var flat := Vector3(_gush_dir.x, 0, _gush_dir.z) * speed * t * 0.9
	var land := Vector3(_mouth.x, 0, _mouth.z) + flat
	var size := 2.4 if big else 1.4
	get_tree().create_timer(t).timeout.connect(func() -> void:
		if is_inside_tree():
			FX.spawn_blood_splat(get_parent(), to_global(land), size))
