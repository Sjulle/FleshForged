class_name ForceFieldBubble
extends Node3D
## The force field round the character (Jacob: show the FF on the character
## too, a blue force field round it). A see-through blue bubble
## (shaders/force_field.gdshader) as strong as the force field is full; hidden
## with no force field. Hits ripple out from where they came from and flash
## it; at 0 it breaks (cells flare and drop out, blue shards, a flash) and
## stays gone; when it regenerates from 0 it sweeps back in from the ground.
## Reads Player.ff and the stats; listens to Player.hurt.

const RADIUS := Vector3(0.95, 1.2, 0.95)  ## Half sizes (metres), round the doll.
const CENTRE := Vector3(0, 1.05, 0)

var player: Player

var _mat: ShaderMaterial
var _mesh: MeshInstance3D
var _shown := 0.0
var _flash := 0.0
var _hit_age := 10.0
var _breaking := 0.0
var _form := 1.0
var _was_empty := false
var _shards: CPUParticles3D


func _ready() -> void:
	position = CENTRE
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	sphere.radial_segments = 32
	sphere.rings = 16
	_mesh = MeshInstance3D.new()
	_mesh.mesh = sphere
	_mesh.scale = RADIUS
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://shaders/force_field.gdshader")
	_mesh.material_override = _mat
	add_child(_mesh)
	_shards = CPUParticles3D.new()
	_shards.one_shot = true
	_shards.emitting = false
	_shards.amount = 40
	_shards.lifetime = 0.8
	_shards.explosiveness = 1.0
	_shards.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE_SURFACE
	_shards.emission_sphere_radius = 1.0
	_shards.scale = RADIUS
	_shards.direction = Vector3(0, 1, 0)
	_shards.spread = 180.0
	_shards.initial_velocity_min = 1.5
	_shards.initial_velocity_max = 3.5
	_shards.gravity = Vector3(0, -6, 0)
	_shards.scale_amount_min = 0.5
	_shards.scale_amount_max = 1.2
	var quad := QuadMesh.new()
	quad.size = Vector2(0.09, 0.05)
	var shard_mat := StandardMaterial3D.new()
	shard_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shard_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shard_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	shard_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	shard_mat.vertex_color_use_as_albedo = true
	quad.material = shard_mat
	_shards.mesh = quad
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.6, 0.95, 1.0))
	ramp.set_color(1, Color(0.1, 0.3, 1.0, 0.0))
	_shards.color_ramp = ramp
	add_child(_shards)
	if player != null:
		player.hurt.connect(_on_hurt)


func _process(delta: float) -> void:
	if player == null:
		return
	var max_ff := player.stats.total(&"max_ff")
	var fraction := clampf(player.ff / maxf(max_ff, 1.0), 0.0, 1.0) if max_ff > 0.0 else 0.0
	if fraction <= 0.0:
		_was_empty = true
	elif _was_empty:
		_was_empty = false
		_form = 0.0  # Coming back: sweep in from the ground.
	_form = minf(1.0, _form + delta * 1.6)
	_shown = lerpf(_shown, fraction, 1.0 - exp(-6.0 * delta))
	_flash = maxf(0.0, _flash - delta * 3.5)
	_breaking = maxf(0.0, _breaking - delta * 1.5)
	_hit_age += delta
	_mesh.visible = _shown > 0.01 or _breaking > 0.0 or _flash > 0.0
	_mat.set_shader_parameter(&"strength", _shown)
	_mat.set_shader_parameter(&"flash", _flash)
	_mat.set_shader_parameter(&"hit_age", _hit_age)
	_mat.set_shader_parameter(&"breaking", _breaking)
	_mat.set_shader_parameter(&"form", _form)


func _on_hurt(_life_lost: float, ff_lost: float, ff_broke: bool) -> void:
	if ff_lost <= 0.0:
		return
	_flash = 1.0
	_hit_age = 0.0
	# The hit comes from the nearest enemy if there is one, else from in front.
	var dir := Vector3(randf_range(-1.0, 1.0), randf_range(-0.2, 0.4), randf_range(-1.0, 1.0))
	var nearest := INF
	for node in get_tree().get_nodes_in_group("enemies"):
		var enemy := node as Node3D
		var v := enemy.global_position - global_position
		if v.length() < nearest:
			nearest = v.length()
			dir = v
	_mat.set_shader_parameter(&"hit_dir", global_basis.inverse() * dir.normalized())
	if ff_broke:
		_breaking = 1.0
		_shards.restart()
		_shards.emitting = true
