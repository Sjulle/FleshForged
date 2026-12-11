class_name Arrow
extends Node3D
## One arrow in flight. Lives in World's scenery (so it lines up with the
## enemies while the ground slides), flies straight at `velocity`, hits the first
## enemy its path crosses (flat, edge to edge), then stops, unless it still has
## `pierce` left. One that hits nothing sticks in the ground for a moment.
## Set everything before adding it to the tree.

## Emitted on every enemy it hits.
signal hit(enemy: Enemy)

const LENGTH := 0.7
const THICKNESS := 0.06
## The pale streak behind it grows to this length as it flies.
const TRAIL_LENGTH := 1.0
## Metres flown before a miss is removed (if it hasn't hit the ground yet).
const MAX_FLIGHT := 14.0
## Seconds a missed arrow stays stuck in the ground.
const STUCK_TIME := 1.2
## Multishot tree: Point Blank (most extra damage, right at the bow), Bone
## Splinters (metres), Ricochet (metres), Homing (metres it looks, degrees
## either side, turn in radians a second, extra flight).
const POINT_BLANK := 0.4
const SPLINTER_RADIUS := 2.0
const RICOCHET_RANGE := 6.0
const HOMING_RANGE := 8.0
const HOMING_CONE := 60.0
const HOMING_TURN := 5.0
const HOMING_EXTRA := 4.0

static var _meshes: Array = []  # [shaft, head, fletching, trail] with materials.

var velocity: Vector3 = Vector3.FORWARD
var damage: float = 8.0
var pierce: int = 0
## Multishot's numbers and big nodes (MultishotTree.numbers); empty = none.
var mods: Dictionary = {}
## Where it was loosed from (world): Point Blank hits harder close to it.
var origin: Vector3
## Rain of Arrows: dropping from the sky; it only hits once low enough.
var falling: bool = false

var _flown: float = 0.0
var _stuck: float = -1.0  # Seconds left stuck in the ground; < 0 = flying.
var _already_hit: Array[Enemy] = []
var _trail: MeshInstance3D
var _bounces: int = 1  # Ricochet.


func _ready() -> void:
	var meshes := _get_meshes()
	for i in 3:  # Shaft, head, fletching; the arrow points along -z.
		var part := MeshInstance3D.new()
		part.mesh = meshes[i]
		add_child(part)
	(get_child(1) as Node3D).position.z = -LENGTH * 0.5
	(get_child(2) as Node3D).position.z = LENGTH * 0.4
	_trail = MeshInstance3D.new()
	_trail.mesh = meshes[3]
	add_child(_trail)
	_update_trail()
	_face(velocity)


func _process(delta: float) -> void:
	if _stuck >= 0.0:
		_stuck -= delta
		_trail.visible = false
		if _stuck < 0.0:
			queue_free()
		return
	if mods.get("homing", false) and not falling:
		_home(delta)
	var from := position
	position += velocity * delta
	_flown += velocity.length() * delta
	_update_trail()
	for node in get_tree().get_nodes_in_group("enemies"):
		var enemy := node as Enemy
		if enemy.hp <= 0.0 or enemy in _already_hit or enemy.get_parent() != get_parent():
			continue
		if falling and position.y > enemy.radius * 2.0 + 0.4:
			continue
		if flat_distance(enemy.position, from, position) > enemy.radius:
			continue
		_already_hit.append(enemy)
		_strike(enemy)
		if pierce > 0:
			pierce -= 1
		elif mods.get("ricochet", false) and _bounces > 0 and _bounce():
			_bounces -= 1
			return
		else:
			queue_free()
			return
	if position.y <= 0.02:
		position.y = 0.02 + LENGTH * 0.3  # Head buried, tail up.
		_stuck = STUCK_TIME
	elif _flown > MAX_FLIGHT + (HOMING_EXTRA if mods.get("homing", false) else 0.0):
		queue_free()


## One hit, with the tree's big nodes.
func _strike(enemy: Enemy) -> void:
	var amount := damage
	if mods.get("point_blank", false):
		var gap := Vector2(enemy.global_position.x - origin.x, enemy.global_position.z - origin.z).length()
		amount *= 1.0 + POINT_BLANK * (1.0 - clampf(gap / float(mods.get("range", 9.0)), 0.0, 1.0))
	var push := Vector3(velocity.x, 0, velocity.z)
	enemy.take_hit(amount, push.normalized() if push.length() > 0.01 else Vector3.ZERO)
	FX.spawn_gore(get_parent() as Node3D, Vector3(position.x, maxf(position.y, 0.3), position.z), 0.35)
	Sfx.play(&"arrow_hit", global_position)
	if enemy.hp > 0.0:
		if mods.get("fire_arrows", false):
			enemy.ignite(amount * 0.5 / 3.0, 3.0)
		if mods.get("barbed", false):
			enemy.bleed(amount * 0.4 / 3.0, 3.0)
		if mods.get("pinning", false):
			enemy.slow(0.5, 1.0)
	elif mods.get("bone_splinters", false):
		_splinters(enemy, amount * 0.5)
	hit.emit(enemy)


## Bone Splinters: the kill bursts and hurts what stands close.
func _splinters(dead: Enemy, amount: float) -> void:
	var at := dead.position + Vector3(0, dead.radius, 0)
	FX.spawn_gore(get_parent() as Node3D, at, 0.8)
	for node in get_tree().get_nodes_in_group("enemies"):
		var other := node as Enemy
		if other == dead or other.hp <= 0.0 or other.get_parent() != get_parent():
			continue
		var away := other.position - dead.position
		away.y = 0.0
		if away.length() - other.radius <= SPLINTER_RADIUS:
			other.take_hit(amount, away.normalized() if away.length() > 0.01 else Vector3.ZERO)


## Ricochet: turns toward the nearest enemy not hit yet within reach. Returns
## whether there was one.
func _bounce() -> bool:
	var best: Enemy = null
	var best_d := RICOCHET_RANGE
	for node in get_tree().get_nodes_in_group("enemies"):
		var enemy := node as Enemy
		if enemy.hp <= 0.0 or enemy in _already_hit or enemy.get_parent() != get_parent():
			continue
		var d := Vector2(enemy.position.x - position.x, enemy.position.z - position.z).length()
		if d < best_d:
			best_d = d
			best = enemy
	if best == null:
		return false
	var aim := best.position + Vector3(0, best.radius, 0) - position
	velocity = aim.normalized() * velocity.length()
	_flown = 0.0
	_face(velocity)
	return true


## Homing: the flat heading turns toward the nearest enemy ahead.
func _home(delta: float) -> void:
	var flat := Vector3(velocity.x, 0, velocity.z)
	if flat.length() < 0.01:
		return
	var best: Enemy = null
	var best_d := HOMING_RANGE
	for node in get_tree().get_nodes_in_group("enemies"):
		var enemy := node as Enemy
		if enemy.hp <= 0.0 or enemy in _already_hit or enemy.get_parent() != get_parent():
			continue
		var to := enemy.position - position
		to.y = 0.0
		if to.length() < best_d and flat.angle_to(to) < deg_to_rad(HOMING_CONE):
			best_d = to.length()
			best = enemy
	if best == null:
		return
	var to := best.position - position
	to.y = 0.0
	var turn := clampf(flat.signed_angle_to(to, Vector3.UP), -HOMING_TURN * delta, HOMING_TURN * delta)
	velocity = velocity.rotated(Vector3.UP, turn)
	_face(velocity)


## The streak only reaches back as far as the arrow has flown.
func _update_trail() -> void:
	var length := clampf(_flown, 0.05, TRAIL_LENGTH)
	_trail.scale.z = length / TRAIL_LENGTH
	_trail.position.z = LENGTH * 0.5 + length * 0.5


## Points the arrow's -z along `dir`.
func _face(dir: Vector3) -> void:
	if dir.length() < 0.001:
		return
	var up := Vector3.UP if absf(dir.normalized().y) < 0.99 else Vector3.RIGHT
	basis = Basis.looking_at(dir, up)


## Distance on the ground plane from `point` to the segment a→b.
static func flat_distance(point: Vector3, a: Vector3, b: Vector3) -> float:
	var p := Vector2(point.x, point.z)
	var a2 := Vector2(a.x, a.z)
	var b2 := Vector2(b.x, b.z)
	var ab := b2 - a2
	var t := 0.0 if ab.length_squared() < 0.000001 else clampf((p - a2).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return p.distance_to(a2 + ab * t)


static func _get_meshes() -> Array:
	if _meshes.is_empty():
		var shaft := BoxMesh.new()
		shaft.size = Vector3(THICKNESS, THICKNESS, LENGTH)
		shaft.material = _flat(Color(0.82, 0.68, 0.48))
		var head := BoxMesh.new()
		head.size = Vector3(THICKNESS * 2.0, THICKNESS * 2.0, 0.12)
		head.material = _flat(Color(0.78, 0.8, 0.84))
		var fletching := BoxMesh.new()
		fletching.size = Vector3(THICKNESS * 2.5, THICKNESS * 0.6, 0.16)
		fletching.material = _flat(Color(0.7, 0.14, 0.14))
		# A pale streak behind it, fading toward its tail.
		var fade := Gradient.new()
		fade.set_color(0, Color(1.0, 0.95, 0.85, 0.0))
		fade.set_color(1, Color(1.0, 0.95, 0.85, 0.55))
		var texture := GradientTexture2D.new()
		texture.gradient = fade
		texture.fill_from = Vector2(0, 1)
		texture.fill_to = Vector2(0, 0)
		var trail_material := StandardMaterial3D.new()
		trail_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		trail_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		trail_material.cull_mode = BaseMaterial3D.CULL_DISABLED
		trail_material.albedo_texture = texture
		var trail := PlaneMesh.new()
		trail.size = Vector2(THICKNESS * 1.5, TRAIL_LENGTH)
		trail.material = trail_material
		_meshes = [shaft, head, fletching, trail]
	return _meshes


static func _flat(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	return material
