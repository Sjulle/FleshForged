class_name FX
extends RefCounted
## Shared little effects: blob shadows, gore bursts, blood splats, fire
## (fireball art, glow, explosions, scorch marks).
## Effects spawned into the World's scenery slide away with the ground.

static var _shadow_material: StandardMaterial3D
static var _gore_mesh: QuadMesh
static var _splat_material: ShaderMaterial
static var _lit_particle_material: ShaderMaterial
static var _fire_texture: ImageTexture
static var _glow_texture: GradientTexture2D
static var _fire_bit_mesh: QuadMesh
static var _smoke_mesh: QuadMesh
static var _blood_drop_mesh: QuadMesh
static var _spark_mesh: ArrayMesh
static var _ember_mesh: QuadMesh
static var _spark_flash_texture: GradientTexture2D
static var _arc_material: StandardMaterial3D
static var _soft_dot: GradientTexture2D

## Scorch marks are the splat shape, tinted near-black.
const SCORCH_TINT := Color(0.25, 0.16, 0.12, 0.9)


## A soft dark ellipse for under characters and enemies (shared material).
static func blob_shadow_material() -> StandardMaterial3D:
	if _shadow_material == null:
		var gradient := Gradient.new()
		gradient.set_color(0, Color(0, 0, 0, 0.5))
		gradient.set_color(1, Color(0, 0, 0, 0))
		var texture := GradientTexture2D.new()
		texture.gradient = gradient
		texture.fill = GradientTexture2D.FILL_RADIAL
		texture.fill_from = Vector2(0.5, 0.5)
		texture.fill_to = Vector2(1.0, 0.5)
		texture.width = 64
		texture.height = 64
		_shadow_material = StandardMaterial3D.new()
		_shadow_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_shadow_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_shadow_material.albedo_texture = texture
	return _shadow_material


## A burst of flesh and blood bits that fly up and fall through the ground.
## `size` scales the amount and speed (1 = a small enemy).
static func spawn_gore(parent: Node3D, pos: Vector3, size: float) -> void:
	var p := CPUParticles3D.new()
	p.emitting = false  # Placed first, then started (else a few bits come out at the parent's origin).
	p.mesh = _get_gore_mesh()
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = int(16 * size)
	p.lifetime = 0.9
	p.direction = Vector3(0, 1, 0.2)
	p.spread = 65.0
	p.initial_velocity_min = 2.0 * sqrt(size)
	p.initial_velocity_max = 4.5 * sqrt(size)
	p.gravity = Vector3(0, -12, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.7
	var colors := Gradient.new()  # Each bit picks a random colour from this.
	colors.set_color(0, Color(0.55, 0.06, 0.08))
	colors.set_color(1, Color(0.85, 0.5, 0.45))
	colors.add_point(0.6, Color(0.36, 0.03, 0.05))
	p.color_initial_ramp = colors
	p.position = parent.to_local(pos)
	parent.add_child(p)
	p.finished.connect(p.queue_free)
	p.emitting = true


## A dark red stain on the ground that fades out over a few seconds. `tint`
## multiplies its colour (SCORCH_TINT makes a scorch mark).
static func spawn_blood_splat(parent: Node3D, pos: Vector3, size: float, tint: Color = Color.WHITE) -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(size, size * 0.8)
	var splat := MeshInstance3D.new()
	splat.mesh = plane
	var material := _get_splat_material().duplicate() as ShaderMaterial
	material.set_shader_parameter("tint", tint)
	splat.material_override = material
	parent.add_child(splat)
	splat.global_position = Vector3(pos.x, 0.015, pos.z)
	splat.rotation.y = randf() * TAU
	var tween := splat.create_tween()
	tween.tween_interval(3.0)
	tween.tween_method(func(a: float) -> void:
		material.set_shader_parameter("tint", Color(tint, tint.a * a)), 1.0, 0.0, 2.0)
	tween.tween_callback(splat.queue_free)


static func _get_gore_mesh() -> QuadMesh:
	if _gore_mesh == null:
		_gore_mesh = QuadMesh.new()
		_gore_mesh.size = Vector2(0.1, 0.1)
		_gore_mesh.material = lit_particle_material()
	return _gore_mesh


## A billboard particle material lit like the world (`shaders/lit_fx.gdshader`):
## blood and gore sink into the dark away from any light.
static func lit_particle_material() -> ShaderMaterial:
	if _lit_particle_material == null:
		_lit_particle_material = ShaderMaterial.new()
		_lit_particle_material.shader = load("res://shaders/lit_fx.gdshader")
		_lit_particle_material.set_shader_parameter("billboard", true)
	return _lit_particle_material


## A blood splat: a big blob with smaller drops around it, soft edged, wetter
## in the middle. Lit like the world.
static func _get_splat_material() -> ShaderMaterial:
	if _splat_material == null:
		var size := 128
		var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		var blobs: Array[Vector3] = [Vector3(64, 64, 32)]  # x, y, radius
		for i in 9:
			blobs.append(Vector3(rng.randf_range(16, 112), rng.randf_range(16, 112), rng.randf_range(4.0, 14.0)))
		for y in size:
			for x in size:
				var best := 0.0  # How far inside any blob (0 edge .. 1 centre).
				for b in blobs:
					best = maxf(best, 1.0 - Vector2(x + 0.5 - b.x, y + 0.5 - b.y).length() / b.z)
				if best <= 0.0:
					continue
				var a := smoothstep(0.0, 0.12, best) * 0.88
				var c := Color(0.3, 0.02, 0.04).lerp(Color(0.46, 0.04, 0.06), smoothstep(0.1, 0.6, best))
				img.set_pixel(x, y, Color(c.r, c.g, c.b, a))
		_splat_material = ShaderMaterial.new()
		_splat_material.shader = load("res://shaders/lit_fx.gdshader")
		_splat_material.set_shader_parameter("use_texture", true)
		_splat_material.set_shader_parameter("splat_texture", ImageTexture.create_from_image(img))
	return _splat_material


## Fireball (64x64, smooth): hot white core, yellow, orange, a ragged soft red
## rim. Used in flight (FireballProjectile), the blast and the torches; show it at
## FIRE_PIXEL world metres per pixel (0.56 m across).
static func fireball_texture() -> Texture2D:
	if _fire_texture == null:
		var size := 64
		var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
		var noise := FastNoiseLite.new()
		noise.seed = 11
		noise.frequency = 0.12
		var stops := [[0.0, Color(1.0, 0.98, 0.88)], [0.35, Color(1.0, 0.85, 0.35)],
				[0.62, Color(0.98, 0.5, 0.12)], [0.85, Color(0.75, 0.16, 0.05)], [1.0, Color(0.45, 0.06, 0.03)]]
		for y in size:
			for x in size:
				var d := Vector2(x + 0.5 - 32.0, y + 0.5 - 32.0).length() / 30.0
				d += noise.get_noise_2d(x, y) * 0.14  # Ragged edge.
				var color: Color = stops[0][1]
				for i in range(1, stops.size()):
					if d >= stops[i - 1][0]:
						color = (stops[i - 1][1] as Color).lerp(stops[i][1], clampf((d - stops[i - 1][0]) / (stops[i][0] - stops[i - 1][0]), 0.0, 1.0))
				color.a = 1.0 - smoothstep(0.82, 1.0, d)
				img.set_pixel(x, y, color)
		_fire_texture = ImageTexture.create_from_image(img)
	return _fire_texture


## World metres per pixel of fireball_texture().
const FIRE_PIXEL := 0.56 / 64.0


## A soft round dot (white, fading out to the edge), for particle bits.
static func soft_dot_texture() -> Texture2D:
	if _soft_dot == null:
		var gradient := Gradient.new()
		gradient.set_color(0, Color(1, 1, 1, 1))
		gradient.set_color(1, Color(1, 1, 1, 0))
		gradient.add_point(0.45, Color(1, 1, 1, 0.85))
		_soft_dot = GradientTexture2D.new()
		_soft_dot.gradient = gradient
		_soft_dot.fill = GradientTexture2D.FILL_RADIAL
		_soft_dot.fill_from = Vector2(0.5, 0.5)
		_soft_dot.fill_to = Vector2(1.0, 0.5)
		_soft_dot.width = 64
		_soft_dot.height = 64
	return _soft_dot


## A soft round orange glow (radial gradient), for halos and ground flashes.
static func glow_texture() -> Texture2D:
	if _glow_texture == null:
		var gradient := Gradient.new()
		gradient.set_color(0, Color(1.0, 0.75, 0.35, 1.0))
		gradient.set_color(1, Color(1.0, 0.3, 0.05, 0.0))
		gradient.add_point(0.45, Color(1.0, 0.45, 0.1, 0.5))
		_glow_texture = GradientTexture2D.new()
		_glow_texture.gradient = gradient
		_glow_texture.fill = GradientTexture2D.FILL_RADIAL
		_glow_texture.fill_from = Vector2(0.5, 0.5)
		_glow_texture.fill_to = Vector2(1.0, 0.5)
		_glow_texture.width = 64
		_glow_texture.height = 64
	return _glow_texture


## An additive glow material (its own copy, so it can be faded). Drawn before
## other see-through things (render priority -1), so fire drawn on top of it
## isn't added onto: white fire plus full glow overflowed and showed as black.
static func glow_material(billboard: bool) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.render_priority = -1
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.no_depth_test = false
	material.albedo_texture = glow_texture()
	if billboard:
		material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	return material


## Small soft fire bit (billboard, takes its colour from the particle).
static func fire_bit_mesh() -> QuadMesh:
	if _fire_bit_mesh == null:
		_fire_bit_mesh = _particle_quad(0.14)
	return _fire_bit_mesh


## Small round blood drop (billboard, takes its colour from the particle, lit
## like the world).
static func blood_drop_mesh() -> QuadMesh:
	if _blood_drop_mesh == null:
		_blood_drop_mesh = QuadMesh.new()
		_blood_drop_mesh.size = Vector2(0.12, 0.12)
		_blood_drop_mesh.material = lit_particle_material()
	return _blood_drop_mesh


## Blood colours over a drop's life: bright arterial red darkening as it falls.
static func blood_ramp() -> Gradient:
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.22, 0.14, 1.0))
	ramp.set_color(1, Color(0.4, 0.02, 0.03, 0.9))
	ramp.add_point(0.45, Color(0.8, 0.06, 0.06, 1.0))
	return ramp


## Per-drop tint for blood: most plain, some wet pale highlights, some dark clots.
static func blood_variation() -> Gradient:
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.55, 0.55, 0.55))
	ramp.set_color(1, Color(1.0, 0.85, 0.85))
	ramp.add_point(0.25, Color(1.0, 1.0, 1.0))
	ramp.add_point(0.85, Color(1.0, 1.0, 1.0))
	return ramp


## An electric spark from a cut cable at `local_pos` (in `parent`'s space, so it
## moves with it), spraying along `dir`: white-hot streaks (stretched along
## their flight, glowing) that arc down, cool to orange and red and burn out, a
## few tiny embers that linger, a brief cold-white flash, and a jagged arc that
## flickers for a moment. (Asset pass: the bits were round dots.)
static func spawn_spark(parent: Node3D, local_pos: Vector3, dir: Vector3) -> void:
	if _spark_mesh == null:
		_spark_mesh = _streak_mesh(0.022, 0.2)
		_ember_mesh = _particle_quad(0.03)
	var p := CPUParticles3D.new()
	p.emitting = false
	p.local_coords = true
	p.mesh = _spark_mesh
	p.particle_flag_align_y = true  # Streaks point along their flight.
	p.one_shot = true
	p.explosiveness = 0.9
	p.amount = randi_range(14, 24)
	p.lifetime = 0.55
	p.lifetime_randomness = 0.5
	p.direction = dir
	p.spread = 50.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 6.0
	p.damping_min = 0.5
	p.damping_max = 1.5
	p.gravity = Vector3(0, -9.8, 0)
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.3
	p.scale_amount_curve = _fade_curve()
	p.color_ramp = _spark_ramp()
	p.position = local_pos
	parent.add_child(p)
	p.finished.connect(p.queue_free)
	p.emitting = true
	# A few tiny embers: slower, drifting down, glowing a little longer.
	var e := CPUParticles3D.new()
	e.emitting = false
	e.local_coords = true
	e.mesh = _ember_mesh
	e.one_shot = true
	e.explosiveness = 0.8
	e.amount = randi_range(3, 6)
	e.lifetime = 1.1
	e.lifetime_randomness = 0.4
	e.direction = dir
	e.spread = 70.0
	e.initial_velocity_min = 0.6
	e.initial_velocity_max = 1.8
	e.damping_min = 2.0
	e.damping_max = 3.0
	e.gravity = Vector3(0, -2.5, 0)
	e.color_ramp = _spark_ramp()
	e.position = local_pos
	parent.add_child(e)
	e.finished.connect(e.queue_free)
	e.emitting = true

	if _spark_flash_texture == null:
		var gradient := Gradient.new()
		gradient.set_color(0, Color(0.95, 1.0, 1.0, 1.0))
		gradient.set_color(1, Color(0.4, 0.8, 1.0, 0.0))
		gradient.add_point(0.35, Color(0.6, 0.9, 1.0, 0.5))
		_spark_flash_texture = GradientTexture2D.new()
		_spark_flash_texture.gradient = gradient
		_spark_flash_texture.fill = GradientTexture2D.FILL_RADIAL
		_spark_flash_texture.fill_from = Vector2(0.5, 0.5)
		_spark_flash_texture.fill_to = Vector2(1.0, 0.5)
		_spark_flash_texture.width = 32
		_spark_flash_texture.height = 32
	var flash := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(1.4, 1.4)
	flash.mesh = quad
	var flash_material := glow_material(true)
	flash_material.albedo_texture = _spark_flash_texture
	flash.material_override = flash_material
	flash.position = local_pos
	parent.add_child(flash)
	var tween := flash.create_tween()
	tween.tween_property(flash_material, "albedo_color:a", 0.0, 0.16)
	tween.tween_callback(flash.queue_free)

	# A jagged arc jumping out from the end.
	if _arc_material == null:
		_arc_material = StandardMaterial3D.new()
		_arc_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_arc_material.albedo_color = Color(0.85, 0.97, 1.0)
	var target := local_pos + (dir + Vector3(randf_range(-1, 1), randf_range(-1, 0.3), randf_range(-1, 1))).normalized() * randf_range(0.4, 0.8)
	var path := PackedVector3Array()
	var radii := PackedFloat32Array()
	for i in 7:
		var t := i / 6.0
		var jitter := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 0.1 * sin(PI * t)
		path.append(local_pos.lerp(target, t) + jitter)
		radii.append(0.025)
	var arc := MeshInstance3D.new()
	arc.mesh = PropMesh.sweep(path, radii, 3)
	arc.material_override = _arc_material
	parent.add_child(arc)
	var arc_tween := arc.create_tween()
	arc_tween.tween_interval(randf_range(0.08, 0.14))
	arc_tween.tween_callback(arc.queue_free)


## Fire colours over a bit's life: white-hot, yellow, orange, red, gone.
static func fire_ramp() -> Gradient:
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.95, 0.75, 1.0))
	ramp.set_color(1, Color(0.5, 0.08, 0.04, 0.0))
	ramp.add_point(0.25, Color(1.0, 0.75, 0.25, 1.0))
	ramp.add_point(0.55, Color(0.95, 0.4, 0.08, 0.9))
	return ramp


## A fireball bursting at `pos`: the fireball swells to the blast's size and
## fades (the big moment), a fire burst, rising smoke, a bright flash (in the air
## and on the ground, as wide as the blast) and a scorch mark.
## `radius` = the blast radius in metres.
static func spawn_explosion(parent: Node3D, pos: Vector3, radius: float) -> void:
	var bloom := Sprite3D.new()
	bloom.texture = fireball_texture()
	bloom.pixel_size = FIRE_PIXEL  # Same as the flying fireball.
	bloom.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	bloom.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	bloom.render_priority = 1  # Over the glow (see glow_material).
	bloom.position = parent.to_local(pos)
	parent.add_child(bloom)
	var full := radius * 2.0 / (64 * FIRE_PIXEL)  # As wide as the blast.
	var bloom_tween := bloom.create_tween()
	bloom_tween.tween_property(bloom, "scale", Vector3.ONE * full, 0.1).from(Vector3.ONE) \
			.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	bloom_tween.parallel().tween_property(bloom, "rotation:z", 0.6, 0.3)
	bloom_tween.tween_property(bloom, "modulate", Color(0.6, 0.15, 0.05, 0.0), 0.2)
	bloom_tween.tween_callback(bloom.queue_free)

	_burst(parent, pos, fire_bit_mesh(), 40, 0.6, 2.0, 6.0, Vector3(0, 2.5, 0), fire_ramp())
	if _smoke_mesh == null:
		_smoke_mesh = _particle_quad(0.3)
	var smoke := Gradient.new()
	smoke.set_color(0, Color(0.25, 0.16, 0.14, 0.0))
	smoke.set_color(1, Color(0.12, 0.08, 0.08, 0.0))
	smoke.add_point(0.2, Color(0.25, 0.16, 0.14, 0.7))
	_burst(parent, pos, _smoke_mesh, 10, 1.1, 0.4, 1.4, Vector3(0, 1.6, 0), smoke)

	var flash := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(1.8, 1.8) * radius
	flash.mesh = quad
	var flash_material := glow_material(true)
	flash.material_override = flash_material
	flash.position = parent.to_local(pos)
	parent.add_child(flash)
	var tween := flash.create_tween()
	tween.tween_property(flash_material, "albedo_color:a", 0.0, 0.18)
	tween.tween_callback(flash.queue_free)

	var ring := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(2.4, 2.4) * radius
	ring.mesh = plane
	var ring_material := glow_material(false)
	ring.material_override = ring_material
	ring.position = parent.to_local(Vector3(pos.x, 0.03, pos.z))
	ring.scale = Vector3.ONE * 0.4
	parent.add_child(ring)
	var ring_tween := ring.create_tween().set_parallel()
	ring_tween.tween_property(ring, "scale", Vector3.ONE, 0.15).set_ease(Tween.EASE_OUT)
	ring_tween.tween_property(ring_material, "albedo_color:a", 0.0, 0.35).set_ease(Tween.EASE_IN)
	ring_tween.chain().tween_callback(ring.queue_free)

	spawn_blood_splat(parent, pos, radius * 1.6, SCORCH_TINT)


## A one-shot burst of billboard bits flying out in all directions, slowing down.
static func _burst(parent: Node3D, pos: Vector3, mesh: Mesh, amount: int, lifetime: float,
		speed_min: float, speed_max: float, gravity: Vector3, ramp: Gradient) -> void:
	var p := CPUParticles3D.new()
	p.emitting = false  # Placed first, then started.
	p.mesh = mesh
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = amount
	p.lifetime = lifetime
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = speed_min
	p.initial_velocity_max = speed_max
	p.damping_min = 3.0
	p.damping_max = 6.0
	p.gravity = gravity
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.6
	p.color_ramp = ramp
	p.position = parent.to_local(pos)
	parent.add_child(p)
	p.finished.connect(p.queue_free)
	p.emitting = true


## A spark streak: two crossed quads along +Y (`width` x `length`, so it reads
## from any side once aligned to the flight), a soft stretched glow, added on
## top (additive: it lights up what is behind it).
static func _streak_mesh(width: float, length: float) -> ArrayMesh:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = soft_dot_texture()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h := length * 0.5
	var w := width * 0.5
	for side: Vector3 in [Vector3(w, 0, 0), Vector3(0, 0, w)]:
		var corners := [-side + Vector3(0, -h, 0), side + Vector3(0, -h, 0), side + Vector3(0, h, 0), -side + Vector3(0, h, 0)]
		var uvs := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		for i in [0, 1, 2, 0, 2, 3]:
			st.set_uv(uvs[i])
			st.add_vertex(corners[i])
	var mesh := st.commit()
	mesh.surface_set_material(0, material)
	return mesh


## Spark colours over its life: white-hot, yellow, orange, deep red, gone.
static func _spark_ramp() -> Gradient:
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 1.0, 0.95, 1.0))
	ramp.set_color(1, Color(0.6, 0.06, 0.02, 0.0))
	ramp.add_point(0.15, Color(1.0, 0.92, 0.55, 1.0))
	ramp.add_point(0.45, Color(1.0, 0.55, 0.12, 0.9))
	ramp.add_point(0.75, Color(0.85, 0.2, 0.04, 0.6))
	return ramp


## Size over life: full, then shrinking to a point as it burns out.
static func _fade_curve() -> Curve:
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 1.0))
	curve.add_point(Vector2(0.5, 0.85))
	curve.add_point(Vector2(1.0, 0.15))
	return curve


static func _particle_quad(size: float) -> QuadMesh:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = soft_dot_texture()  # Round and soft, not square.
	var mesh := QuadMesh.new()
	mesh.size = Vector2(size, size)
	mesh.material = material
	return mesh
