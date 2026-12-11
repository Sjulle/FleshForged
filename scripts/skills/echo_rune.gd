class_name EchoRune
extends Node3D
## Echo Rune (Archivist support skill; Jacob, 2026-12-10): the character carves
## a rune into the ground where the fight is. While it lasts, every cast of the
## main skill is echoed by the rune from where it lies, at part of the damage
## (AutoCombat fires the copies). It stays put when the character walks on; a
## big node on its tree (later) will make it follow instead.
## Look (Jacob): carved into the floor as stone, a faint blue glow from the cuts
## and cracks, lighting up when it casts; when it's spent it crumbles and leaves
## a faint impression that scrolls away as the march goes on. Art: RuneStoneArt,
## shaders/rune_stone.gdshader. Lives in the scenery (the ground's space).

## The echo's share of the main skill's damage.
const DAMAGE_SHARE := 0.5
## Seconds it lasts, and how many echoes it holds; whichever runs out first.
const DURATION := 8.0
const ECHOES := 5
## Metres from the rune to the enemy an echo goes for (to its edge).
const RANGE := 10.0
## Seconds after the main skill's hit that the echo follows (so it reads as an echo).
const ECHO_DELAY := 0.18
## The carving: the character's cast (seconds), then recovery.
const CARVE := 0.35
const RECOVER := 0.2
## Look: metres across; the glow at rest (with a heartbeat throb) and at an
## echo's flare; how long the cuts take to light in; the glow dying and the
## stone crumbling at the end; how long the impression lies there (it is gone
## sooner when the zone ends).
const SIZE := 2.6
const COLOR := RuneStoneArt.GLOW
const GLOW_REST := 0.4
const GLOW_FLARE := 1.6
const REVEAL_TIME := 0.45
const DIM_TIME := 0.35
const CRUMBLE_TIME := 0.7
const IMPRESSION_TIME := 40.0

var echoes_left: int = ECHOES
## Seconds it lasts (its tree adds more), and whether it follows the character
## (Bound Rune; AutoCombat moves it).
var duration: float = DURATION
var bound := false
var _age := 0.0
var _ending := -1.0  # Seconds since it was spent; < 0 while alive.
var _flare := 0.0  # 1 on an echo, settling back.
var _crumbled := false
var _mat: ShaderMaterial
var _light: LightSource


func _ready() -> void:
	var textures := RuneStoneArt.floor_textures()
	var mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(SIZE, SIZE)
	mesh.mesh = plane
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/rune_stone.gdshader")
	_mat.set_shader_parameter("stone_tex", textures[0])
	_mat.set_shader_parameter("mask_tex", textures[1])
	_mat.set_shader_parameter("glow_color", COLOR)
	_mat.set_shader_parameter("hot_color", RuneStoneArt.GLOW_HOT)
	_mat.render_priority = -1  # Under the characters and effects, over the ground.
	mesh.material_override = _mat
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.position.y = 0.03
	add_child(mesh)
	_light = LightSource.new()
	_light.radius = 3.2
	_light.color = COLOR
	_light.energy = 0.0
	_light.flicker = 0.08
	_light.position.y = 0.5
	add_child(_light)
	_dust(18, Color(0.55, 0.55, 0.58), 1.4)  # Stone chips and dust as it's cut.
	_apply()


## Still taking echoes?
func is_alive() -> bool:
	return _ending < 0.0 and echoes_left > 0


## Uses one echo: the cuts flare, a light flashes, blue sparks rise; the last
## one spends it.
func spend() -> void:
	echoes_left -= 1
	_flare = 1.0
	LightSource.flash(get_parent() as Node3D, position + Vector3(0, 0.8, 0), 5.5, COLOR, 0.4)
	_sparks()
	if echoes_left <= 0:
		_ending = 0.0


## Where echoes leave from (world space): a little over the rune's middle.
func launch_point() -> Vector3:
	return global_position + Vector3(0, 1.1, 0)


func _process(delta: float) -> void:
	_age += delta
	_flare = move_toward(_flare, 0.0, delta * 2.2)
	if _ending < 0.0 and _age >= duration:
		_ending = 0.0
	if _ending >= 0.0:
		_ending += delta
		if not _crumbled and _ending >= DIM_TIME:
			_crumbled = true
			_dust(26, Color(0.4, 0.4, 0.43), 1.8)  # It breaks up.
		if _ending >= DIM_TIME + CRUMBLE_TIME + IMPRESSION_TIME:
			queue_free()
			return
	_apply()


func _apply() -> void:
	var beat := Heartbeat.pulse() if is_inside_tree() else 0.0
	var alive := 1.0
	var crumble := 0.0
	var fade := 1.0
	if _ending >= 0.0:
		alive = 1.0 - clampf(_ending / DIM_TIME, 0.0, 1.0)
		crumble = clampf((_ending - DIM_TIME) / CRUMBLE_TIME, 0.0, 1.0)
		var left := DIM_TIME + CRUMBLE_TIME + IMPRESSION_TIME - _ending
		fade = clampf(left / 3.0, 0.0, 1.0)  # The impression fades at the very end.
	var glow := (GLOW_REST * (0.85 + 0.3 * beat) + GLOW_FLARE * _flare) * alive
	_mat.set_shader_parameter("reveal", clampf(_age / REVEAL_TIME, 0.0, 1.0))
	_mat.set_shader_parameter("glow", glow)
	_mat.set_shader_parameter("crumble", crumble)
	_mat.set_shader_parameter("fade", fade * smoothstep(0.0, 0.12, _age))
	_light.energy = minf(_age / REVEAL_TIME, 1.0) * alive * (0.45 + 0.9 * _flare)


## Grit off the stone: chips and dust thrown up, lit like the world.
func _dust(amount: int, color: Color, speed: float) -> void:
	var p := CPUParticles3D.new()
	p.emitting = false
	var quad := QuadMesh.new()
	quad.size = Vector2(0.07, 0.07)
	quad.material = FX.lit_particle_material()
	p.mesh = quad
	p.one_shot = true
	p.explosiveness = 0.85
	p.amount = amount
	p.lifetime = 0.8
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = SIZE * 0.35
	p.direction = Vector3.UP
	p.spread = 50.0
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, -6.0, 0)
	p.damping_min = 1.0
	p.damping_max = 2.0
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.5
	var ramp := Gradient.new()
	ramp.set_color(0, color)
	ramp.set_color(1, Color(color, 0.0))
	p.color_ramp = ramp
	p.position = Vector3(0, 0.1, 0)
	add_child(p)
	p.finished.connect(p.queue_free)
	p.emitting = true


## Blue sparks rising off the cuts on an echo (self-lit).
func _sparks() -> void:
	var p := CPUParticles3D.new()
	p.emitting = false
	var quad := QuadMesh.new()
	quad.size = Vector2(0.09, 0.09)
	var spark_mat := FX.glow_material(true)
	spark_mat.vertex_color_use_as_albedo = true  # The colour ramp.
	quad.material = spark_mat
	p.mesh = quad
	p.one_shot = true
	p.explosiveness = 0.7
	p.amount = 14
	p.lifetime = 0.7
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = SIZE * 0.25
	p.direction = Vector3.UP
	p.spread = 25.0
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 2.6
	p.gravity = Vector3(0, 0.5, 0)
	p.damping_min = 1.5
	p.damping_max = 3.0
	var ramp := Gradient.new()
	ramp.set_color(0, Color(RuneStoneArt.GLOW_HOT, 1.0))
	ramp.set_color(1, Color(COLOR, 0.0))
	p.color_ramp = ramp
	p.position = Vector3(0, 0.1, 0)
	add_child(p)
	p.finished.connect(p.queue_free)
	p.emitting = true


## A shockwave ring sweeping out over the ground from `at` (parent space) to
## `radius` metres (melee echoes, Shatter Ring, Aftershock), cyan, self-lit.
static func shockwave(parent: Node3D, at: Vector3, radius: float) -> void:
	var mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(2.0, 2.0)
	mesh.mesh = plane
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_texture = RuneStoneArt.ring_texture()
	mat.albedo_color = Color(COLOR, 1.0)
	mesh.material_override = mat
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.position = at + Vector3(0, 0.06, 0)
	mesh.scale = Vector3.ONE * 0.2
	parent.add_child(mesh)
	var tween := mesh.create_tween().set_parallel()
	tween.tween_property(mesh, "scale", Vector3.ONE * radius, 0.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(mat, "albedo_color", Color(COLOR, 0.0), 0.35).set_delay(0.08)
	tween.chain().tween_callback(mesh.queue_free)
	LightSource.flash(parent, at + Vector3(0, 0.6, 0), radius + 2.0, COLOR, 0.3)
