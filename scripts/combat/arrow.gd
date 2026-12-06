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

static var _meshes: Array = []  # [shaft, head, fletching, trail] with materials.

var velocity: Vector3 = Vector3.FORWARD
var damage: float = 8.0
var pierce: int = 0

var _flown: float = 0.0
var _stuck: float = -1.0  # Seconds left stuck in the ground; < 0 = flying.
var _already_hit: Array[Enemy] = []
var _trail: MeshInstance3D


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
	var from := position
	position += velocity * delta
	_flown += velocity.length() * delta
	_update_trail()
	for node in get_tree().get_nodes_in_group("enemies"):
		var enemy := node as Enemy
		if enemy.hp <= 0.0 or enemy in _already_hit or enemy.get_parent() != get_parent():
			continue
		if flat_distance(enemy.position, from, position) > enemy.radius:
			continue
		_already_hit.append(enemy)
		enemy.take_hit(damage, Vector3(velocity.x, 0, velocity.z).normalized())
		FX.spawn_gore(get_parent() as Node3D, Vector3(position.x, maxf(position.y, 0.3), position.z), 0.35)
		hit.emit(enemy)
		if pierce <= 0:
			queue_free()
			return
		pierce -= 1
	if position.y <= 0.02:
		position.y = 0.02 + LENGTH * 0.3  # Head buried, tail up.
		_stuck = STUCK_TIME
	elif _flown > MAX_FLIGHT:
		queue_free()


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
