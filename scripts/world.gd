class_name World
extends Node3D
## The 3D march. The player and camera stay still; the ground pattern and the
## scenery slide toward the camera, which reads as the character walking forward.

signal distance_changed(meters: float)

## Walking speed in metres per second.
@export var march_speed: float = 2.5
## Scenery spawns this far ahead (negative z) and is removed once behind the camera.
@export var spawn_z: float = -70.0
@export var despawn_z: float = 9.0
## Metres between scenery props on each side of the road.
@export var prop_spacing: float = 4.0

var distance: float = 0.0
var marching: bool = true

var _ground_material: ShaderMaterial
var _next_prop_at: float = 0.0
var _rng := RandomNumberGenerator.new()
var _prop_mesh: CylinderMesh
var _prop_material: StandardMaterial3D

@onready var _ground: MeshInstance3D = $Ground
@onready var _scenery: Node3D = $Scenery


func _ready() -> void:
	_rng.randomize()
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


func _process(delta: float) -> void:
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

	distance_changed.emit(distance)


func _spawn_pair(z: float) -> void:
	for side in [-1.0, 1.0]:
		var prop := MeshInstance3D.new()
		prop.mesh = _prop_mesh
		prop.material_override = _prop_material
		var x: float = side * _rng.randf_range(3.2, 6.0)
		var height_scale := _rng.randf_range(0.6, 1.4)
		prop.scale = Vector3(1.0, height_scale, 1.0)
		prop.position = Vector3(x, _prop_mesh.height * 0.5 * height_scale, z + _rng.randf_range(-1.0, 1.0))
		_scenery.add_child(prop)
