class_name TorchProp
extends Node3D
## A test torch beside the path (Jacob: torches and other light sources that
## light up the fog): a crooked bone pole with a dark wrapped head and a
## flickering flame (the fireball's fire), carrying a warm LightSource.
## Placed by ZoneLayout (`torches`), built by World with its scenery cell.

const HEIGHT := 1.7

var _flame: Sprite3D
var _time: float = 0.0


func setup(p_seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = p_seed
	_time = rng.randf() * 10.0
	var pole := MeshInstance3D.new()
	var shaft := CylinderMesh.new()
	shaft.top_radius = 0.04
	shaft.bottom_radius = 0.06
	shaft.height = HEIGHT
	shaft.radial_segments = 6
	pole.mesh = shaft
	pole.material_override = PropBase._mat("old_bone")
	pole.position = Vector3(0, HEIGHT * 0.5, 0)
	pole.rotation = Vector3(rng.randf_range(-0.08, 0.08), 0, rng.randf_range(-0.08, 0.08))  # Crooked.
	add_child(pole)
	var head := MeshInstance3D.new()
	var wrap := CylinderMesh.new()
	wrap.top_radius = 0.09
	wrap.bottom_radius = 0.07
	wrap.height = 0.2
	wrap.radial_segments = 6
	head.mesh = wrap
	head.material_override = PropBase._mat("cable")
	head.position = Vector3(0, HEIGHT * 0.5 - 0.05, 0)
	pole.add_child(head)
	_flame = Sprite3D.new()
	_flame.texture = FX.fireball_texture()
	_flame.pixel_size = FX.FIRE_PIXEL * 0.04 / 0.035  # A bit bigger than the fireball.
	_flame.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_flame.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	_flame.shaded = false
	_flame.position = Vector3(0, HEIGHT * 0.5 + 0.22, 0)
	pole.add_child(_flame)
	var light := LightSource.new()
	light.radius = 7.5
	light.color = Color(1.0, 0.62, 0.3)
	light.flicker = 1.0
	light.position = Vector3(0, HEIGHT + 0.2, 0)
	add_child(light)
	var crackle := AudioStreamPlayer3D.new()  # The flame crackles (loops; heard close by).
	crackle.stream = Sfx.looped(&"torch")
	crackle.bus = Sfx.bus_of(&"torch")
	crackle.volume_db = Sfx.BANK[&"torch"].db
	crackle.unit_size = 3.0
	crackle.max_distance = Sfx.BANK[&"torch"].distance
	crackle.autoplay = crackle.stream != null
	crackle.position = Vector3(0, HEIGHT, 0)
	add_child(crackle)


func _process(delta: float) -> void:
	_time += delta
	# The flame licks: stretches up and wobbles.
	var f := 1.0 + 0.12 * sin(_time * 17.0) + 0.08 * sin(_time * 31.0)
	_flame.scale = Vector3(0.75 * (2.0 - f), 0.85 * f, 1.0)
	_flame.rotation.z = 0.15 * sin(_time * 9.0)
