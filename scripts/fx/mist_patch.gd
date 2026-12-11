class_name MistPatch
extends Node3D
## A patch of low mist rolling over the ground (`shaders/mist.gdshader`): a few
## stacked flat layers between ankle and knee height, so the ground, feet and
## low props sink into it. Lives in World's scenery (slides with the ground).

var length: float = 14.0
var width: float = 24.0
var density: float = 0.55


func setup(p_length: float, p_density: float) -> void:
	length = p_length
	density = p_density


func _ready() -> void:
	var layers := 3
	var base_seed := randf() * 50.0
	for i in layers:
		var plane := PlaneMesh.new()
		plane.size = Vector2(width, length)
		var material := ShaderMaterial.new()
		material.shader = preload("res://shaders/mist.gdshader")
		material.set_shader_parameter("size", plane.size)
		material.set_shader_parameter("seed", base_seed + i * 3.1)
		material.set_shader_parameter("layer", float(i))
		# The lowest layer is the thickest; higher ones are wisps.
		material.set_shader_parameter("density", density * (1.0 - i * 0.28))
		var mi := MeshInstance3D.new()
		mi.mesh = plane
		mi.material_override = material
		mi.position.y = 0.12 + i * 0.18
		add_child(mi)
