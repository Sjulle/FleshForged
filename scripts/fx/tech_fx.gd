class_name TechFX
extends RefCounted
## Tech magic effects (Jacob: magic comes from tech, not mysticism; the
## fireball geometric, with panes like coloured glass and a trail, a bit
## Cyberpunk-like; colours: fire with cyan edges). See docs/systems/combat.md.
## Pane meshes (`facet_mesh`, `shard_mesh`) carry, for `plasma_glass.gdshader`,
## each triangle's barycentric corner in UV2 (to draw its glowing edge) and a
## random value per pane in UV.x (its shade and flicker).

const HEAT := Color(1.0, 0.55, 0.15)
const HOT := Color(1.0, 0.92, 0.75)
const CYAN := Color(0.3, 0.95, 1.0)

static var _materials: Dictionary = {}  # fill -> ShaderMaterial
static var _facets: Dictionary = {}  # "radius gap seed" -> ArrayMesh
static var _shards: Dictionary = {}  # rect -> ArrayMesh
static var _rect_glass: ShaderMaterial
static var _shock_shader: Shader


## The glass material: `fill` how much the panes glow (0 = only the cyan edges,
## a wireframe).
static func glass_material(fill: float) -> ShaderMaterial:
	if not _materials.has(fill):
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/plasma_glass.gdshader")
		m.set_shader_parameter("fill", fill)
		_materials[fill] = m
	return _materials[fill]


## A faceted shell: the 20 faces of an icosahedron `radius` m out, each a
## separate pane, shrunk toward its own centre by `gap` (0..1, the cracks
## between panes) and pushed in or out a little at random (it looks broken,
## pieced together).
static func facet_mesh(radius: float, gap: float = 0.12, p_seed: int = 1) -> ArrayMesh:
	var key := "%s %s %s" % [radius, gap, p_seed]
	if _facets.has(key):
		return _facets[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = p_seed
	var phi := (1.0 + sqrt(5.0)) * 0.5
	var v: Array[Vector3] = []
	for a in [-1.0, 1.0]:
		for b in [-1.0, 1.0]:
			v.append(Vector3(0, a, b * phi))
			v.append(Vector3(a, b * phi, 0))
			v.append(Vector3(b * phi, 0, a))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in v.size():
		for j in range(i + 1, v.size()):
			if absf(v[i].distance_to(v[j]) - 2.0) > 0.01:
				continue
			for k in range(j + 1, v.size()):
				if absf(v[i].distance_to(v[k]) - 2.0) > 0.01 or absf(v[j].distance_to(v[k]) - 2.0) > 0.01:
					continue
				var tri := [v[i].normalized(), v[j].normalized(), v[k].normalized()]
				var centre: Vector3 = (tri[0] + tri[1] + tri[2]) / 3.0
				var normal: Vector3 = (tri[1] - tri[0]).cross(tri[2] - tri[0]).normalized()
				if normal.dot(centre) < 0.0:
					tri = [tri[0], tri[2], tri[1]]
					normal = -normal
				var push := rng.randf_range(0.9, 1.08)
				_pane(st, tri, centre, normal, radius * push, gap, rng.randf())
	_facets[key] = st.commit()
	return _facets[key]


## A wireframe icosahedron `radius` m out, as lines (the cast lattice; drawn
## solid, so it survives the doll's alpha cut). Coloured by its material.
static func lattice_mesh(radius: float) -> ArrayMesh:
	var key := "lattice %s" % radius
	if _facets.has(key):
		return _facets[key]
	var phi := (1.0 + sqrt(5.0)) * 0.5
	var v: Array[Vector3] = []
	for a in [-1.0, 1.0]:
		for b in [-1.0, 1.0]:
			v.append(Vector3(0, a, b * phi))
			v.append(Vector3(a, b * phi, 0))
			v.append(Vector3(b * phi, 0, a))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_LINES)
	for i in v.size():
		for j in range(i + 1, v.size()):
			if absf(v[i].distance_to(v[j]) - 2.0) < 0.01:
				st.add_vertex(v[i].normalized() * radius)
				st.add_vertex(v[j].normalized() * radius)
	_facets[key] = st.commit()
	return _facets[key]


## A flying glass piece, about 1 m across before particle scaling: a triangle
## (or a rectangle, `rect`) of glass on a fiery glow (Jacob: glow and a bit of
## fire round every shard). Two surfaces with their own materials; both take
## the particle colour (fade).
static func shard_mesh(rect: bool = false) -> ArrayMesh:
	if not _shards.has(rect):
		var mesh := ArrayMesh.new()
		# The glow: a ragged fire blob behind the glass.
		var glow := SurfaceTool.new()
		glow.begin(Mesh.PRIMITIVE_TRIANGLES)
		var g := 1.0
		var corners := [Vector3(-g, -g, -0.01), Vector3(-g, g, -0.01), Vector3(g, g, -0.01), Vector3(g, -g, -0.01)]
		var uvs := [Vector2(0, 1), Vector2(0, 0), Vector2(1, 0), Vector2(1, 1)]
		for k in [0, 1, 2, 0, 2, 3]:
			glow.set_uv(uvs[k])
			glow.set_color(Color(1.0, 0.6, 0.3, 0.6))
			glow.add_vertex(corners[k])
		glow.commit(mesh)
		var glow_material := FX.glow_material(false)
		glow_material.albedo_texture = FX.fireball_texture()
		glow_material.vertex_color_use_as_albedo = true
		mesh.surface_set_material(0, glow_material)
		# The glass.
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		if rect:
			var p := [Vector3(-0.45, -0.28, 0), Vector3(-0.45, 0.28, 0), Vector3(0.45, 0.28, 0), Vector3(0.45, -0.28, 0)]
			var spots := [Vector2(0, 0), Vector2(0, 1), Vector2(1, 1), Vector2(1, 0)]
			for k in [0, 1, 2, 0, 2, 3]:
				st.set_normal(Vector3.BACK)
				st.set_uv(Vector2(0.5, 0.0))
				st.set_uv2(spots[k])
				st.set_color(Color.WHITE)
				st.add_vertex(p[k])
		else:
			var tri := [Vector3(0, 0.6, 0), Vector3(-0.5, -0.35, 0), Vector3(0.55, -0.25, 0)]
			_pane(st, tri, Vector3.ZERO, Vector3.BACK, 1.0, 0.0, 0.5)
		st.commit(mesh)
		mesh.surface_set_material(1, rect_glass_material() if rect else glass_material(0.6))
		_shards[rect] = mesh
	return _shards[rect]


## The glass material for rectangle panes (UV2 = the spot in the pane).
static func rect_glass_material() -> ShaderMaterial:
	if _rect_glass == null:
		_rect_glass = glass_material(0.7).duplicate() as ShaderMaterial
		_rect_glass.set_shader_parameter("rect", true)
	return _rect_glass


## Colours over a shard's life: white-hot, amber, gone.
static func shard_ramp() -> Gradient:
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
	ramp.set_color(1, Color(0.9, 0.35, 0.1, 0.0))
	ramp.add_point(0.3, Color(1.0, 0.8, 0.5, 0.9))
	return ramp


## The burst (Jacob: same style as the ball, smaller; the hexagon is the AoE):
## the ball shatters into a small burst of glass pieces (triangles and
## rectangles), each in a fiery glow, spinning away and fading; a small fire
## bloom and a few flames; a hex shockwave racing out exactly to the splash
## radius with flames riding its edge; a scorch mark with small fires left on it.
## `pos` in world space, `radius` the splash radius.
static func spawn_plasma_burst(parent: Node3D, pos: Vector3, radius: float) -> void:
	var local := parent.to_local(pos)
	# Shatter: glass pieces, kept small (they stay well inside the ring).
	for rect in [false, true]:
		var shards := _particles(parent, local, shard_mesh(rect), randi_range(5, 7), 0.55)
		shards.spread = 180.0
		shards.initial_velocity_min = 1.5
		shards.initial_velocity_max = 3.5
		shards.damping_min = 2.0
		shards.damping_max = 4.0
		shards.gravity = Vector3(0, -4.0, 0)
		shards.particle_flag_rotate_y = true
		shards.angular_velocity_min = -540.0
		shards.angular_velocity_max = 540.0
		shards.angle_min = 0.0
		shards.angle_max = 360.0
		shards.scale_amount_min = 0.12
		shards.scale_amount_max = 0.2
		shards.color_ramp = shard_ramp()
		shards.emitting = true
	# Fire (Jacob: keep the flames): a small bloom and a few flames flung out.
	_fire_bloom(parent, local, radius * 0.45)
	FX._burst(parent, pos, FX.fire_bit_mesh(), 14, 0.45, 1.0, 3.0, Vector3(0, 2.5, 0), FX.fire_ramp())

	# Hex shockwave on the ground: its edge ends on the splash radius (the
	# hexagon's flat sides; plane half-size = radius), so it shows the AoE.
	if _shock_shader == null:
		_shock_shader = preload("res://shaders/hex_shock.gdshader")
	var ring := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * radius * 2.0
	ring.mesh = plane
	var ring_material := ShaderMaterial.new()
	ring_material.shader = _shock_shader
	ring.material_override = ring_material
	ring.position = parent.to_local(Vector3(pos.x, 0.04, pos.z))
	parent.add_child(ring)
	var ring_tween := ring.create_tween().set_parallel()
	ring_tween.tween_method(func(v: float) -> void: ring_material.set_shader_parameter("progress", v), 0.05, 1.0, 0.32) \
			.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	ring_tween.tween_method(func(v: float) -> void: ring_material.set_shader_parameter("fade", v), 1.0, 0.0, 0.45) \
			.set_ease(Tween.EASE_IN)
	ring_tween.chain().tween_callback(ring.queue_free)
	_ring_flames(parent, Vector3(pos.x, 0.12, pos.z), radius * 1.05)  # Between the hexagon's sides and corners.

	FX.spawn_blood_splat(parent, pos, radius * 1.2, FX.SCORCH_TINT)
	_ground_flames(parent, Vector3(pos.x, 0.12, pos.z), radius)  # Above the scorch: bits half under it showed black.


## The fire bloom: two fireball sprites swelling to the blast's size, turning
## opposite ways (it churns, like flames), going red and fading. Soft edged, so
## it reads as fire, not glass.
static func _fire_bloom(parent: Node3D, local: Vector3, radius: float) -> void:
	for layer in 2:
		var bloom := Sprite3D.new()
		bloom.texture = FX.fireball_texture()
		bloom.pixel_size = FX.FIRE_PIXEL
		bloom.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		bloom.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
		bloom.render_priority = 1 + layer
		bloom.position = local + Vector3(0, 0.05 * layer, 0)
		bloom.rotation.z = randf() * TAU
		parent.add_child(bloom)
		var full := radius * (1.5 if layer == 0 else 0.9) / (64 * FX.FIRE_PIXEL)  # Inside the hex ring, so its flames show.
		var time := 0.12 if layer == 0 else 0.08
		var tween := bloom.create_tween()
		tween.tween_property(bloom, "scale", Vector3.ONE * full, time).from(Vector3.ONE * 0.6) \
				.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tween.parallel().tween_property(bloom, "rotation:z", bloom.rotation.z + (0.7 if layer == 0 else -0.9), 0.4)
		tween.tween_property(bloom, "modulate", Color(0.6, 0.12, 0.04, 0.0), 0.22 if layer == 0 else 0.15)
		tween.tween_callback(bloom.queue_free)


## Flames riding the hex shockwave (Jacob: flames on the blue hexagon, so it
## reads as fire): fire bits born on a circle that grows with the ring
## (`reach` m at the end), rising and burning out where they were born.
## `ground` in world space.
static func _ring_flames(parent: Node3D, ground: Vector3, reach: float) -> void:
	var p := CPUParticles3D.new()
	p.mesh = FX.fire_bit_mesh()
	p.local_coords = true  # Stays with the scenery.
	p.amount = 80
	p.lifetime = 0.45
	p.preprocess = p.lifetime  # All born at once: unborn particles draw as black discs at the emitter.
	p.lifetime_randomness = 0.4
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	p.emission_ring_axis = Vector3.UP
	p.emission_ring_height = 0.0
	p.emission_ring_radius = reach * 0.05
	p.emission_ring_inner_radius = 0.0
	p.direction = Vector3.UP
	p.spread = 15.0
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 1.6
	p.gravity = Vector3(0, 2.5, 0)
	p.scale_amount_min = 1.2
	p.scale_amount_max = 2.2
	p.scale_amount_curve = FX._fade_curve()
	p.color_ramp = FX.fire_ramp()
	p.position = parent.to_local(ground)
	parent.add_child(p)
	p.emitting = true
	var tween := p.create_tween()
	# Same timing as the hex ring's `progress` (0.05 -> 1 in 0.32 s).
	tween.tween_method(func(r: float) -> void:
		p.emission_ring_radius = r
		p.emission_ring_inner_radius = r * 0.85, reach * 0.05, reach, 0.32) \
			.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	# Burns on round the ring while it fades, then fades out (not `emitting =
	# false`: particles that die after that stay drawn where they were).
	tween.tween_property(p, "color", Color(1, 1, 1, 0), 0.2)
	tween.tween_callback(p.queue_free)


## A few small flames left burning on the scorch mark for 1-2 s. `pos` on the
## ground, world space.
static func _ground_flames(parent: Node3D, pos: Vector3, radius: float) -> void:
	for i in randi_range(3, 5):
		var at := pos + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).limit_length(1.0) * radius * 0.6
		var p := CPUParticles3D.new()
		p.emitting = false  # Until it catches.
		p.mesh = FX.fire_bit_mesh()
		p.local_coords = true
		p.amount = 10
		p.lifetime = 0.5
		p.preprocess = p.lifetime  # Already burning (unborn particles draw as black discs).
		p.lifetime_randomness = 0.3
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		p.emission_sphere_radius = 0.08
		p.direction = Vector3.UP
		p.spread = 10.0
		p.initial_velocity_min = 0.3
		p.initial_velocity_max = 0.8
		p.gravity = Vector3(0, 1.8, 0)
		p.scale_amount_min = 0.6
		p.scale_amount_max = 1.2
		p.scale_amount_curve = FX._fade_curve()
		p.color_ramp = FX.fire_ramp()
		p.position = parent.to_local(at)
		parent.add_child(p)
		var tween := p.create_tween()
		tween.tween_interval(randf_range(0.0, 0.15))  # Catch after the blast.
		tween.tween_callback(func() -> void: p.emitting = true)
		tween.tween_interval(randf_range(1.0, 2.0))
		tween.tween_property(p, "color", Color(1, 1, 1, 0), 0.35)  # Dies down (see _ring_flames).
		tween.tween_callback(p.queue_free)


## A one-shot burst of `mesh` at `local` (parent space), set up but not started.
static func _particles(parent: Node3D, local: Vector3, mesh: Mesh, amount: int, lifetime: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.mesh = mesh
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = amount
	p.lifetime = lifetime
	p.lifetime_randomness = 0.3
	p.direction = Vector3.UP
	p.position = local
	parent.add_child(p)
	p.finished.connect(p.queue_free)
	return p


## One pane: triangle `tri` (unit directions or points), shrunk toward
## `centre` by `gap`, at `scale` m, flat `normal`, pane value `value`.
static func _pane(st: SurfaceTool, tri: Array, centre: Vector3, normal: Vector3, scale: float, gap: float, value: float) -> void:
	var corners := [Vector2(1, 0), Vector2(0, 1), Vector2(0, 0)]
	for c in 3:
		st.set_normal(normal)
		st.set_uv(Vector2(value, 0.0))
		st.set_uv2(corners[c])
		st.set_color(Color.WHITE)
		st.add_vertex((tri[c] as Vector3).lerp(centre, gap) * scale)
