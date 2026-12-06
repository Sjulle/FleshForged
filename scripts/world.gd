class_name World
extends Node3D
## The 3D march. The player and camera stay still; the ground pattern and the
## scenery (pillars, enemies, effects) slide toward the camera, which reads as the
## character walking forward. Also spawns the test enemies and runs AutoCombat.

signal distance_changed(meters: float)

## Walking speed in metres per second.
@export var march_speed: float = 2.5
## Scenery spawns this far ahead (negative z) and is removed once behind the camera.
@export var spawn_z: float = -70.0
@export var despawn_z: float = 9.0
## Metres between scenery props on each side of the road.
@export var prop_spacing: float = 4.0
## Metres marched between enemy groups (random in this range).
@export var enemy_gap_min: float = 8.0
@export var enemy_gap_max: float = 15.0
## Chance that an enemy is a Brute instead of a Crawler.
@export var brute_chance: float = 0.3

var distance: float = 0.0
## Set by AutoCombat while an enemy blocks the road.
var blocked: bool = false
## Debug key 4.
var debug_stopped: bool = false
var marching: bool:
	get:
		return not blocked and not debug_stopped

var _ground_material: ShaderMaterial
var _next_prop_at: float = 0.0
var _next_enemies_at: float = 0.0
var _rng := RandomNumberGenerator.new()
var _prop_mesh: CylinderMesh
var _prop_material: StandardMaterial3D

@onready var _ground: MeshInstance3D = $Ground
@onready var _scenery: Node3D = $Scenery
@onready var _player: Player = $Player
@onready var _camera: Camera3D = $Camera


func _ready() -> void:
	_rng.randomize()
	# Debug: only Brutes when launched with `-- --brutes` (to test blocking).
	if OS.is_debug_build() and "--brutes" in OS.get_cmdline_user_args():
		brute_chance = 1.0
	# Footstep dust goes into the scenery, so it slides away with the ground.
	_player.ground = _scenery
	_ground_material = _ground.mesh.surface_get_material(0) as ShaderMaterial

	# Placeholder scenery: fleshy pillars. Real art replaces these later.
	_prop_mesh = CylinderMesh.new()
	_prop_mesh.top_radius = 0.25
	_prop_mesh.bottom_radius = 0.45
	_prop_mesh.height = 2.5
	_prop_material = StandardMaterial3D.new()
	_prop_material.albedo_color = Color(0.45, 0.16, 0.16)

	# Fill the road ahead so the first frame isn't empty.
	var z := despawn_z
	while z > spawn_z:
		_spawn_pair(z)
		z -= prop_spacing
	z = -14.0  # First enemies a few seconds ahead.
	while z > spawn_z:
		_spawn_enemy_group(z)
		z -= _rng.randf_range(enemy_gap_min, enemy_gap_max)
	_next_enemies_at = spawn_z - z  # The next group would stand that far past the far end.

	var combat := AutoCombat.new()
	combat.world = self
	combat.player = _player
	combat.camera = _camera
	add_child(combat)


func _process(delta: float) -> void:
	_player.walking = marching
	if not marching:
		return
	var step := march_speed * delta
	distance += step
	_ground_material.set_shader_parameter("offset", distance)

	for prop in _scenery.get_children():
		var node := prop as Node3D
		node.position.z += step
		if node.position.z > despawn_z:
			node.queue_free()

	_next_prop_at -= step
	if _next_prop_at <= 0.0:
		_spawn_pair(spawn_z)
		_next_prop_at += prop_spacing

	_next_enemies_at -= step
	if _next_enemies_at <= 0.0:
		_spawn_enemy_group(spawn_z)
		_next_enemies_at += _rng.randf_range(enemy_gap_min, enemy_gap_max)

	distance_changed.emit(distance)


func _spawn_pair(z: float) -> void:
	for side in [-1.0, 1.0]:
		var prop := MeshInstance3D.new()
		prop.mesh = _prop_mesh
		prop.material_override = _prop_material
		# Ruins on the wide road, keeping the middle lane clear for enemies.
		var x: float = side * _rng.randf_range(3.0, 9.0)
		var height_scale := _rng.randf_range(0.6, 1.4)
		prop.scale = Vector3(1.0, height_scale, 1.0)
		prop.position = Vector3(x, _prop_mesh.height * 0.5 * height_scale, z + _rng.randf_range(-1.0, 1.0))
		_scenery.add_child(prop)


## 1–3 enemies near the middle of the road, spread out a little.
func _spawn_enemy_group(z: float) -> void:
	var count := _rng.randi_range(1, 3)
	for i in count:
		var enemy := Enemy.new()
		enemy.setup(Enemy.Kind.BRUTE if _rng.randf() < brute_chance else Enemy.Kind.CRAWLER)
		var x := (i - (count - 1) * 0.5) * 1.6 + _rng.randf_range(-0.4, 0.4)
		enemy.position = Vector3(x, 0, z + _rng.randf_range(-1.2, 1.2))
		_scenery.add_child(enemy)


## Debug: 4 = stop/start the march (the character eases into standing and breathes).
func _unhandled_input(event: InputEvent) -> void:
	if not OS.is_debug_build():
		return
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_4:
		debug_stopped = not debug_stopped
