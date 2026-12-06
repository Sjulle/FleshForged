class_name FX
extends RefCounted
## Shared little effects: blob shadows, gore bursts, blood splats, fire
## (fireball art, glow, explosions, scorch marks).
## Effects spawned into the World's scenery slide away with the ground.

static var _shadow_material: StandardMaterial3D
static var _gore_mesh: QuadMesh
static var _splat_material: StandardMaterial3D
static var _fire_texture: ImageTexture
static var _glow_texture: GradientTexture2D
static var _fire_bit_mesh: QuadMesh
static var _smoke_mesh: QuadMesh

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
	var material := _get_splat_material().duplicate() as StandardMaterial3D
	material.albedo_color = tint
	splat.material_override = material
	parent.add_child(splat)
	splat.global_position = Vector3(pos.x, 0.015, pos.z)
	splat.rotation.y = randf() * TAU
	var tween := splat.create_tween()
	tween.tween_interval(3.0)
	tween.tween_property(material, "albedo_color:a", 0.0, 2.0)
	tween.tween_callback(splat.queue_free)


static func _get_gore_mesh() -> QuadMesh:
	if _gore_mesh == null:
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		material.vertex_color_use_as_albedo = true
		_gore_mesh = QuadMesh.new()
		_gore_mesh.size = Vector2(0.1, 0.1)
		_gore_mesh.material = material
	return _gore_mesh


## Pixel splat: a big blob with smaller drops around it.
static func _get_splat_material() -> StandardMaterial3D:
	if _splat_material == null:
		var size := 32
		var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		var blobs: Array[Vector3] = [Vector3(16, 16, 8)]  # x, y, radius
		for i in 9:
			blobs.append(Vector3(rng.randf_range(4, 28), rng.randf_range(4, 28), rng.randf_range(1.0, 3.5)))
		for b in blobs:
			for y in size:
				for x in size:
					if Vector2(x + 0.5 - b.x, y + 0.5 - b.y).length() <= b.z:
						img.set_pixel(x, y, Color(0.4, 0.03, 0.05, 0.85))
		_splat_material = StandardMaterial3D.new()
		_splat_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_splat_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_splat_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		_splat_material.albedo_texture = ImageTexture.create_from_image(img)
	return _splat_material


## Pixel fireball (16x16): hot white core, yellow, orange, a ragged red rim.
## Used in the caster's palm (PaperDoll) and in flight (FireballProjectile).
static func fireball_texture() -> Texture2D:
	if _fire_texture == null:
		var size := 16
		var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		var rng := RandomNumberGenerator.new()
		rng.seed = 11
		for y in size:
			for x in size:
				var d := Vector2(x + 0.5 - 8.0, y + 0.5 - 8.0).length() / 7.5
				d += rng.randf_range(-0.08, 0.08)  # Ragged edge.
				var color := Color(0, 0, 0, 0)
				if d < 0.4:
					color = Color(1.0, 0.97, 0.82)
				elif d < 0.65:
					color = Color(1.0, 0.82, 0.3)
				elif d < 0.85:
					color = Color(0.97, 0.48, 0.1)
				elif d < 1.0:
					color = Color(0.72, 0.14, 0.05)
				img.set_pixel(x, y, color)
		_fire_texture = ImageTexture.create_from_image(img)
	return _fire_texture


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


## Small square fire bit (billboard, takes its colour from the particle).
static func fire_bit_mesh() -> QuadMesh:
	if _fire_bit_mesh == null:
		_fire_bit_mesh = _particle_quad(0.14)
	return _fire_bit_mesh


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
	bloom.pixel_size = 0.035  # Same as the flying fireball.
	bloom.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	bloom.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	bloom.render_priority = 1  # Over the glow (see glow_material).
	bloom.position = parent.to_local(pos)
	parent.add_child(bloom)
	var full := radius * 2.0 / (16 * 0.035)  # As wide as the blast.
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


static func _particle_quad(size: float) -> QuadMesh:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.vertex_color_use_as_albedo = true
	var mesh := QuadMesh.new()
	mesh.size = Vector2(size, size)
	mesh.material = material
	return mesh
