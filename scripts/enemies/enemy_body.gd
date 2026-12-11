class_name EnemyBody
extends Node3D
## A monster's 3D body (high fidelity, Phase 3; was a flat pixel sprite), drawn
## in the world with the prop materials, so it is lit by the real lights,
## slick and throbbing like the rest of the flesh. Built from shapes in code
## and moved in code: legs and arms are two segments placed each frame by a
## simple two-bone IK toward a foot or hand target that cycles with the gait.
## The whole body leans back toward the camera (LEAN) so it reads standing up
## from the steep view.
##
## Crawler: a hunched flesh abdomen, a chitin thorax and head with bone jaws,
## bone spikes along the back, six spidery legs in a scuttling tripod gait.
## Brute: a big forward-leaning torso with exposed ribs over a wet cavity,
## huge shoulders with bone spikes, a small head sunk between them, long heavy
## arms swinging as it lumbers on short thick legs.
## The Enemy calls build() once, then animate() every frame.

const LEAN := 0.3  # Radians, back toward the camera.
const TURN_SPEED := 8.0

## Height of the top of the body (for the health bar).
var height: float = 0.8

var _kind: int
var _turn: Node3D  # Turns to face; everything hangs on it.
var _torso: Node3D
var _head: Node3D
var _parts: Array[GeometryInstance3D] = []
## Legs and arms: {"root": Node3D (space), "hip": Vector3, "rest": Vector3,
## "a": upper seg, "b": lower seg, "la", "lb": lengths, "bend": Vector3,
## "phase": float, "end": optional foot/fist MeshInstance3D}.
var _limbs: Array[Dictionary] = []
var _facing: float = 0.0
var _gait: float = 0.0  # 0 standing .. 1 running.
var _time: float = randf() * 10.0
var _flinch: float = 0.0

static var _flash_material: StandardMaterial3D
static var _ice_material: StandardMaterial3D
var _iced := false  # Frozen: the ice overlay is on.
static var _meshes: Dictionary = {}
static var _materials: Dictionary = {}


func build(kind: int) -> void:
	_kind = kind
	rotation.x = LEAN
	_turn = Node3D.new()
	add_child(_turn)
	if kind == Enemy.Kind.CRAWLER:
		_build_crawler()
	else:
		_build_brute()
	_merge_rigid()


## Phase 5 (draw calls): the parts fixed to the torso, and those fixed to the
## head, become one mesh per material each (`MeshMerge`); the limbs (moved by
## IK) stay separate.
func _merge_rigid() -> void:
	var keep: Array = [_head]
	for limb in _limbs:
		keep.append(limb.a)
		keep.append(limb.b)
		if limb.has("end"):
			keep.append(limb.end)
	for holder: Node3D in [_torso, _head]:
		if holder == null:
			continue
		var made := MeshMerge.merge(holder, keep, false)
		if made.is_empty():
			continue
		_parts.assign(_parts.filter(func(p) -> bool: return is_instance_valid(p)))
		_parts.append_array(made)


## `moving`: running in. `face`: flat direction to turn to (zero = keep).
func animate(delta: float, moving: bool, face: Vector3) -> void:
	_time += delta
	_gait = move_toward(_gait, 1.0 if moving else 0.0, delta * 4.0)
	if face.length() > 0.01:
		var want := atan2(-face.x, -face.z)
		_facing = lerp_angle(_facing, want, minf(delta * TURN_SPEED, 1.0))
		_turn.rotation.y = _facing
	_flinch = move_toward(_flinch, 0.0, delta * 4.0)
	if _kind == Enemy.Kind.CRAWLER:
		_animate_crawler()
	else:
		_animate_brute()


## A hit: the body jerks back for a moment.
func flinch() -> void:
	_flinch = 1.0


## The white hit flash: an overlay on every part.
func flash(on: bool) -> void:
	if _flash_material == null:
		_flash_material = StandardMaterial3D.new()
		_flash_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_flash_material.albedo_color = Color(1.0, 0.95, 0.9)
	for part in _parts:
		part.material_overlay = _flash_material if on else (_ice_material if _iced else null)


## Frozen (Frost Bloom): a glassy cold-blue skin of ice over every part (the
## hit flash still shows over it, then the ice comes back).
func ice(on: bool) -> void:
	_iced = on
	if _ice_material == null:
		_ice_material = StandardMaterial3D.new()
		_ice_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_ice_material.albedo_color = Color(0.62, 0.88, 1.0, 0.55)
		_ice_material.roughness = 0.1
		_ice_material.rim_enabled = true
		_ice_material.rim = 1.0
		_ice_material.emission_enabled = true
		_ice_material.emission = FrostBloom.COLOR * 0.35
	for part in _parts:
		part.material_overlay = _ice_material if on else null


## Creature materials: the prop shader, tuned for bodies (darker, wetter chitin
## than the machine parts, a pale dead "hide"); the noise follows each part's
## real size (they are scaled balls). Other names are PropBase's, copied.
static func _mat(name: String) -> ShaderMaterial:
	if _materials.has(name):
		return _materials[name]
	var m: ShaderMaterial = PropBase._mat("flesh" if name == "hide" else name).duplicate()
	m.set_shader_parameter("real_scale", 2.5)
	m.set_shader_parameter("vein_cut", 0.95)
	if name in ["hide", "flesh", "raw"]:
		m.set_shader_parameter("lumpy", 0.04)
	match name:
		"chitin":  # Near-black, a little red-brown, glossy and wet.
			m.set_shader_parameter("dark", Color(0.03, 0.02, 0.02))
			m.set_shader_parameter("mid", Color(0.08, 0.055, 0.05))
			m.set_shader_parameter("light", Color(0.2, 0.13, 0.1))
			m.set_shader_parameter("shininess", 50.0)
			m.set_shader_parameter("shine_cut", 0.25)
		"hide":  # Pale grey-pink dead skin (Scorn), stretched over the bulk.
			m.set_shader_parameter("dark", Color(0.27, 0.22, 0.2))
			m.set_shader_parameter("mid", Color(0.52, 0.45, 0.4))
			m.set_shader_parameter("light", Color(0.68, 0.6, 0.53))
			m.set_shader_parameter("swell", 0.03)
			m.set_shader_parameter("redden", 0.1)
	_materials[name] = m
	return m


# --- Crawler ---------------------------------------------------------------

func _build_crawler() -> void:
	height = 0.8
	var flesh := _mat("flesh")
	var chitin := _mat("chitin")
	var bone := _mat("bone")
	_torso = Node3D.new()
	_torso.position = Vector3(0, 0.42, 0)
	_turn.add_child(_torso)
	_ball(_torso, Vector3(0, 0.06, 0.24), Vector3(0.5, 0.38, 0.62), flesh)  # Abdomen, hunched up behind.
	_ball(_torso, Vector3(0, 0.08, -0.1), Vector3(0.42, 0.32, 0.42), chitin)  # Thorax.
	for k in 3:  # Plates over the abdomen.
		_ball(_torso, Vector3(0, 0.2 - k * 0.03, 0.08 + k * 0.15), Vector3(0.44 - k * 0.07, 0.12, 0.22), chitin)
	_head = Node3D.new()
	_head.position = Vector3(0, 0.0, -0.34)
	_torso.add_child(_head)
	_ball(_head, Vector3.ZERO, Vector3(0.26, 0.22, 0.27), chitin)
	for s in [-1.0, 1.0]:
		_ball(_head, Vector3(0.07 * s, 0.04, -0.11), Vector3(0.05, 0.05, 0.05), _mat("wound"))  # Eyes.
		_part(_head, PropMesh.horn(Vector3(0.06 * s, -0.06, -0.1), Vector3(0.25 * s, -0.4, -1.0).normalized(),
				Vector3(-s, 0, 0), 0.2, 0.035, 0.7), bone)  # Jaws, hooking in.
	var spikes := [[Vector3(0, 0.25, 0.1), Vector3(0, 1, 0.5)], [Vector3(0.1, 0.22, 0.28), Vector3(0.4, 1, 0.6)],
			[Vector3(-0.1, 0.22, 0.28), Vector3(-0.4, 1, 0.6)], [Vector3(0, 0.2, -0.08), Vector3(0, 1, 0.1)],
			[Vector3(0, 0.15, 0.48), Vector3(0, 0.6, 1)]]
	for i in spikes.size():
		var sp: Array = spikes[i]
		_part(_torso, PropMesh.horn(sp[0], (sp[1] as Vector3).normalized(), Vector3(0, -0.3, 1).normalized(),
				0.26 - i * 0.025, 0.045, 0.4), bone)
	for i in 3:
		for s in [-1.0, 1.0]:
			var hip := Vector3(0.17 * s, 0.48, -0.2 + i * 0.15)
			var rest := Vector3(0.62 * s, 0.0, -0.42 + i * 0.36)
			# Tripod gait: front and back legs on one side move with the middle one on the other.
			var phase := 0.0 if (i % 2 == 0) == (s < 0.0) else PI
			_add_limb(_turn, hip, rest, 0.42, 0.5, Vector3(0.6 * s, 1.0, 0), 0.055, 0.042, 0.018, chitin, phase)


func _animate_crawler() -> void:
	var speed := lerpf(1.2, 6.5, _gait)  # Cycles per second: idle twitching, scuttling.
	var t := _time * speed * TAU
	_torso.position.y = 0.42 + sin(t * 2.0) * 0.025 * _gait + sin(_time * 2.3) * 0.01
	_torso.rotation.x = -0.12 * _gait - 0.35 * _flinch  # Head down when charging; jerks up when hit.
	_head.rotation.y = sin(_time * 1.7) * 0.25 * (1.0 - _gait)  # Looking about while waiting.
	for limb in _limbs:
		var ph: float = t + limb.phase
		var foot: Vector3 = limb.rest
		foot.z += sin(ph) * 0.16 * _gait
		foot.y = maxf(cos(ph), 0.0) * (0.14 * _gait + 0.02)
		_place_limb(limb, limb.hip + Vector3(0, _torso.position.y - 0.42, 0), foot)


# --- Brute -----------------------------------------------------------------

func _build_brute() -> void:
	height = 1.85
	var flesh := _mat("hide")
	var bone := _mat("bone")
	_torso = Node3D.new()
	_torso.position = Vector3(0, 0.82, 0)
	_turn.add_child(_torso)
	_ball(_torso, Vector3(0, 0.05, 0.02), Vector3(0.5, 0.36, 0.42), flesh)  # Pelvis.
	_ball(_torso, Vector3(0, 0.28, 0.0), Vector3(0.66, 0.5, 0.5), flesh)  # Belly.
	_ball(_torso, Vector3(0, 0.6, -0.02), Vector3(0.92, 0.72, 0.62), flesh)  # Chest.
	_ball(_torso, Vector3(0, 0.58, -0.28), Vector3(0.5, 0.48, 0.14), _mat("wound"))  # The open cavity.
	for i in 4:  # Ribs over it, bulging out.
		var y := 0.42 + i * 0.09
		var path := PackedVector3Array()
		var radii := PackedFloat32Array()
		for k in 7:
			var x := lerpf(-0.3, 0.3, k / 6.0)
			path.append(Vector3(x, y - absf(x) * 0.25, -0.3 - 0.05 * (1.0 - pow(x / 0.3, 2.0))))
			radii.append(0.022)
		_part(_torso, PropMesh.sweep(path, radii, 5), bone)
	_part(_torso, PropMesh.sweep(PackedVector3Array([Vector3(0, 0.36, -0.37), Vector3(0, 0.74, -0.36)]),
			PackedFloat32Array([0.025, 0.03]), 5), bone)  # Breastbone.
	_head = Node3D.new()
	_head.position = Vector3(0, 0.86, -0.22)
	_torso.add_child(_head)
	_ball(_head, Vector3.ZERO, Vector3(0.27, 0.25, 0.3), _mat("raw"))
	for s in [-1.0, 1.0]:
		_ball(_head, Vector3(0.07 * s, 0.03, -0.13), Vector3(0.05, 0.04, 0.04), _mat("throat"))  # Sunk eyes.
		_ball(_torso, Vector3(0.48 * s, 0.82, 0.0), Vector3(0.44, 0.4, 0.44), flesh)  # Shoulders.
		for k in 2:
			_part(_torso, PropMesh.horn(Vector3(0.5 * s, 0.98, -0.05 + k * 0.14), Vector3(0.5 * s, 1, 0.2 + k * 0.4).normalized(),
					Vector3(s, 0, 0.3).normalized(), 0.3 - k * 0.08, 0.05, 0.5), bone)
		# Legs: short and thick, knees forward.
		_add_limb(_turn, Vector3(0.22 * s, 0.8, 0.04), Vector3(0.3 * s, 0.0, 0.0), 0.44, 0.44, Vector3(0, 0, -1),
				0.14, 0.11, 0.09, flesh, 0.0 if s < 0.0 else PI, Vector3(0.16, 0.1, 0.24))
		# Arms: long and heavy, hanging low, elbows back; a big fist.
		_add_limb(_torso, Vector3(0.56 * s, 0.76, 0.0), Vector3(0.66 * s, -0.42, -0.12), 0.5, 0.55, Vector3(0.3 * s, 0, 1),
				0.13, 0.15, 0.17, flesh, PI if s < 0.0 else 0.0, Vector3(0.24, 0.22, 0.24))


func _animate_brute() -> void:
	var speed := lerpf(0.35, 1.6, _gait)
	var t := _time * speed * TAU
	var breathe := sin(_time * 1.9) * 0.02
	_torso.position.y = 0.82 + absf(sin(t)) * 0.06 * _gait + breathe
	_torso.rotation = Vector3(-0.3 - 0.1 * _gait + 0.45 * _flinch, 0, sin(t) * 0.08 * _gait)  # Leaning in, rolling.
	_head.rotation.y = sin(_time * 0.9) * 0.3 * (1.0 - _gait)
	for limb in _limbs:
		var ph: float = t + limb.phase
		var end: Vector3 = limb.rest
		if limb.root == _turn:  # A leg.
			end.z += sin(ph) * 0.3 * _gait
			end.y = maxf(cos(ph), 0.0) * 0.18 * _gait
			_place_limb(limb, limb.hip + Vector3(0, _torso.position.y - 0.82, 0), end)
		else:  # An arm: swinging with the opposite leg.
			end.z += sin(ph) * 0.32 * _gait + sin(_time * 1.9) * 0.03
			end.y += absf(sin(ph)) * 0.08 * _gait
			_place_limb(limb, limb.hip, end)


# --- Building and placing parts ---------------------------------------------

## A limb of two segments from `hip` (in `root`'s space) reaching for `rest`.
## Radii: top, middle (the joint), end. `end_size` > 0 adds a foot or fist ball.
func _add_limb(root: Node3D, hip: Vector3, rest: Vector3, la: float, lb: float, bend: Vector3,
		r0: float, r1: float, r2: float, mat: Material, phase: float, end_size: Vector3 = Vector3.ZERO) -> void:
	var a := _part(root, _segment(la, r0, r1), mat)
	var b := _part(root, _segment(lb, r1, r2), mat)
	var limb := {"root": root, "hip": hip, "rest": rest, "a": a, "b": b, "la": la, "lb": lb,
			"bend": bend.normalized(), "phase": phase}
	if end_size != Vector3.ZERO:
		limb.end = _ball(root, rest, end_size, mat)
	_limbs.append(limb)
	_place_limb(limb, hip, rest)


## Two-bone IK: the joint bends toward the limb's `bend` direction.
func _place_limb(limb: Dictionary, hip: Vector3, target: Vector3) -> void:
	var la: float = limb.la
	var lb: float = limb.lb
	var to := target - hip
	var d := clampf(to.length(), absf(la - lb) + 0.01, (la + lb) * 0.98)
	var dir := to.normalized()
	var along := (la * la - lb * lb + d * d) / (2.0 * d)
	var up := sqrt(maxf(la * la - along * along, 0.0))
	var bend: Vector3 = limb.bend
	var perp := (bend - dir * dir.dot(bend)).normalized()
	var joint := hip + dir * along + perp * up
	var end := hip + dir * d
	var a: MeshInstance3D = limb.a
	var b: MeshInstance3D = limb.b
	a.transform = Transform3D(PropMesh.basis_along(joint - hip), hip)
	b.transform = Transform3D(PropMesh.basis_along(end - joint), joint)
	if limb.has("end"):
		(limb.end as MeshInstance3D).position = end


## A tapered segment along +Y, `length` long (shared between monsters).
static func _segment(length: float, r0: float, r1: float) -> ArrayMesh:
	var key := "seg%.3f_%.3f_%.3f" % [length, r0, r1]
	if not _meshes.has(key):
		var path := PackedVector3Array([Vector3.ZERO, Vector3(0, length * 0.3, 0), Vector3(0, length * 0.7, 0), Vector3(0, length, 0)])
		var radii := PackedFloat32Array([r0 * 0.95, r0 * 1.05, lerpf(r0, r1, 0.6), r1])
		_meshes[key] = PropMesh.sweep(path, radii, 10)
	return _meshes[key]


func _ball(parent: Node3D, at: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	if not _meshes.has("ball"):
		var sphere := SphereMesh.new()
		sphere.radius = 0.5
		sphere.height = 1.0
		sphere.radial_segments = 20
		sphere.rings = 10
		_meshes["ball"] = sphere
	var mi := _part(parent, _meshes["ball"], mat)
	mi.position = at
	mi.scale = size
	return mi


func _part(parent: Node3D, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	_parts.append(mi)
	return mi
