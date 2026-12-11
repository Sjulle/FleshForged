class_name GlassTail
extends MeshInstance3D
## The tech fireball's tail (Jacob's sketch): a long comet shape behind the
## ball, as wide as the ball where it starts and narrowing to a thin point,
## drawn as a glowing outline and filled with pieces of glass (mostly
## rectangles in two staggered rows, some slanted, a few triangles; one row
## near the tip). Each piece sits in a fiery glow and sheds a few small flames
## (Jacob: glow and a bit of fire round every shard, to keep the fire theme).
## A child of the fireball (which flies straight): the tail lies along
## `-direction`, turned to face the camera, `LENGTH` m long (shorter just
## after the throw). `stop()`: it pulls in toward the head and is gone.

const LENGTH := 1.5
const HALF_WIDTH := 0.17  # At the ball.
const PULL_IN := 0.12  # Seconds to pull in after stop().

## Flight direction (parent space), set by the fireball.
var direction := Vector3.FORWARD

var _length := 0.0  # Current length: grows with the flight, shrinks after stop().
var _stopped := false
var _panes: Array = []  # [s0, s1, v0, v1, slant, tri, value] in tail space (s 0 = head .. 1 = tip, v -1..1 across).
var _immediate := ImmediateMesh.new()
var _fire: CPUParticles3D
var _glass: ShaderMaterial
var _glow: StandardMaterial3D
var _line: StandardMaterial3D


func _ready() -> void:
	mesh = _immediate
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_glass = TechFX.rect_glass_material()
	_glow = FX.glow_material(false)
	_glow.albedo_texture = FX.fireball_texture()  # A ragged fire blob, not a clean disc.
	_glow.vertex_color_use_as_albedo = true
	_line = StandardMaterial3D.new()
	_line.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_line.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_line.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_line.cull_mode = BaseMaterial3D.CULL_DISABLED
	_line.vertex_color_use_as_albedo = true
	_layout()
	# Small flames rising off the panes, left behind in the world.
	_fire = CPUParticles3D.new()
	_fire.mesh = FX.fire_bit_mesh()
	_fire.local_coords = false
	_fire.amount = 26
	_fire.lifetime = 0.35
	_fire.preprocess = _fire.lifetime  # All born at once: unborn particles draw as black discs at the emitter.
	_fire.lifetime_randomness = 0.4
	_fire.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINTS
	_fire.emission_points = PackedVector3Array([Vector3.ZERO])
	_fire.direction = Vector3.UP
	_fire.spread = 25.0
	_fire.initial_velocity_min = 0.2
	_fire.initial_velocity_max = 0.6
	_fire.gravity = Vector3(0, 2.0, 0)
	_fire.scale_amount_min = 0.4
	_fire.scale_amount_max = 0.9
	_fire.scale_amount_curve = FX._fade_curve()
	_fire.color_ramp = FX.fire_ramp()
	add_child(_fire)


func stop() -> void:
	_stopped = true
	# Fade the flames out (not `emitting = false`: particles that die after
	# that stay drawn where they were).
	create_tween().tween_property(_fire, "color", Color(1, 1, 1, 0), 0.2)


## Grows the tail with the distance flown (`flown` m); called by the fireball.
func grow(flown: float) -> void:
	if not _stopped:
		_length = minf(LENGTH, flown)


func _process(delta: float) -> void:
	if _stopped:
		_length = maxf(0.0, _length - LENGTH * delta / PULL_IN)
	_draw()


## The pieces: two staggered rows of rectangles from the head back, one row
## near the tip where the tail gets thin. Random per fireball.
func _layout() -> void:
	for row in [0, 1]:
		var s: float = 0.05 + row * 0.05  # Staggered, like bricks.
		while s < 0.62:
			var span := randf_range(0.08, 0.13)
			var v := [0.1, 0.85] if row == 0 else [-0.85, -0.1]
			_add_pane(s, minf(s + span, 0.66), v[0] + randf_range(-0.05, 0.05), v[1] + randf_range(-0.05, 0.05))
			s += span + 0.02
	var s := 0.68
	while s < 0.93:
		var span := randf_range(0.07, 0.1)
		_add_pane(s, minf(s + span, 0.95), -0.7, 0.7)
		s += span + 0.025


func _add_pane(s0: float, s1: float, v0: float, v1: float) -> void:
	var tri := randf() < 0.15
	var slant := randf_range(-0.025, 0.025) if randf() < 0.4 else 0.0
	_panes.append([s0, s1, v0, v1, slant, tri, randf()])


## Half the tail's width at `s` (0 head .. 1 tip), metres.
func _half_width(s: float) -> float:
	return HALF_WIDTH * pow(1.0 - s, 0.75) + 0.008


func _draw() -> void:
	_immediate.clear_surfaces()
	var camera := get_viewport().get_camera_3d()
	var owner3d := get_parent() as Node3D
	if _length < 0.05 or camera == null or owner3d == null or owner3d.get_parent() == null:
		return
	var space := (owner3d.get_parent() as Node3D).global_basis.inverse()
	var to_camera := (space * camera.global_basis.z).normalized()
	var back := -direction.normalized()
	var side := back.cross(to_camera).normalized()
	if side.length() < 0.5:
		return
	var at := func(s: float, v: float) -> Vector3:
		return back * s * _length + side * v * _half_width(s)
	var time := Time.get_ticks_msec() / 1000.0
	var centres := PackedVector3Array()

	# Fire glow round every piece (drawn first, under the glass).
	_immediate.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _glow)
	for pane in _panes:
		var s := (float(pane[0]) + float(pane[1])) * 0.5
		var centre: Vector3 = at.call(s, (float(pane[2]) + float(pane[3])) * 0.5)
		centres.append(centre)
		var size := maxf((float(pane[1]) - float(pane[0])) * _length, (float(pane[3]) - float(pane[2])) * _half_width(s)) * 1.6 + 0.05
		var lick := 1.0 + 0.15 * sin(time * 19.0 + float(pane[6]) * 30.0)
		var u := back * size * 0.5 * lick
		var w := side * size * 0.5 * lick
		var c := Color(1.0, 0.6, 0.3, 0.55 * (1.0 - s * 0.6))
		_quad([centre - u - w, centre - u + w, centre + u + w, centre + u - w], [Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0)], c, -1.0)
	_immediate.surface_end()

	# The glass pieces.
	_immediate.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _glass)
	for pane in _panes:
		var s0: float = pane[0]
		var s1: float = pane[1]
		var v0: float = pane[2]
		var v1: float = pane[3]
		var slant: float = pane[4]
		var p := [at.call(s0 + slant, v0), at.call(s0 - slant, v1), at.call(s1 - slant, v1), at.call(s1 + slant, v0)]
		if pane[5]:  # A triangle: one end pinched to a point.
			p[2] = (p[2] as Vector3).lerp(p[3], 0.5)
			p[3] = p[2]
		var value: float = pane[6]
		var c := Color(1, 1, 1, 1.0 - (s0 + s1) * 0.3)
		_quad(p, [Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0)], c, value)
	_immediate.surface_end()

	# The outline (and a faint heat inside it), tip pointed.
	_immediate.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _line)
	var steps := 12
	for i in steps:
		var s0 := float(i) / steps
		var s1 := float(i + 1) / steps
		var heat0 := Color(TechFX.HEAT, 0.12 * (1.0 - s0))
		var heat1 := Color(TechFX.HEAT, 0.12 * (1.0 - s1))
		_quad([at.call(s0, -1.0), at.call(s0, 1.0), at.call(s1, 1.0), at.call(s1, -1.0)], [], heat0, -1.0, heat1)
		for edge in [-1.0, 1.0]:
			var line0 := Color(TechFX.HOT.lerp(TechFX.HEAT, s0), 0.9 * (1.0 - s0 * 0.7))
			var line1 := Color(TechFX.HOT.lerp(TechFX.HEAT, s1), 0.9 * (1.0 - s1 * 0.7))
			var a: Vector3 = at.call(s0, edge)
			var b: Vector3 = at.call(s1, edge)
			var t := side * 0.009
			_quad([a - t, a + t, b + t, b - t], [], line0, -1.0, line1)
	_immediate.surface_end()

	_fire.emission_points = centres


## One quad (two triangles) `p`, with pane spots `uv` (UV2) and value (UV.x);
## colour `c` at the first two corners, `c_end` (default `c`) at the last two.
func _quad(p: Array, uv: Array, c: Color, value: float = 0.0, c_end: Color = Color(0, 0, 0, -1)) -> void:
	var end := c if c_end.a < 0.0 else c_end
	for k in [0, 1, 2, 0, 2, 3]:
		_immediate.surface_set_color(c if k < 2 else end)
		if not uv.is_empty():
			_immediate.surface_set_uv(Vector2(value, 0.0) if value >= 0.0 else uv[k])
			_immediate.surface_set_uv2(uv[k])
		_immediate.surface_add_vertex(p[k])
