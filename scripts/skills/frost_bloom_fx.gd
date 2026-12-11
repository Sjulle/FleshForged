class_name FrostBloomFx
extends RefCounted
## Frost Bloom's look (FrostBloom has the numbers and geometry, AutoCombat the hits).
## `air_rune`: the cold rune (Ansuz, knowledge) drawn in the air before the cast.
## `burst`: one layer of the bloom. Round: each section erupts as a wedge of
## icy spikes leaning outward (Jacob's side view), the outer ones a moment
## later so it opens like a bloom; outer layers are rings further out.
## Glacier Line: the sections are boxes in a row ahead, bursting one after
## another along it. Glowing seams on the ground split the sections; a cold
## mist rolls out; a cold flash, a frost ring (round) and flying ice shards.
## `missed_rune` / `spend_runes`: Unspent Verses' runes over missed sections.
## `shatter`: Absolute Zero breaking a frozen enemy.
## All in `parent`'s space (the ground: it stays where it burst).

## Square metres of ground per spike (more sections: the same area cut finer,
## not more ice), and the most spikes in one section and in one burst.
const SPIKE_AREA := 0.6
const SPIKES_PER_SECTION := 24
const SPIKES_MAX := 160
## Seconds: shooting up, standing, sinking back.
const GROW := 0.12
const HOLD := 0.45
const SINK := 0.3
## Radians: the gap left free either side of a border, so the seams show.
const BORDER_GAP := 0.07
## Seconds a missed section's rune hangs if no cast spends it.
const RUNE_HANG := 10.0

static var _spike_mesh: ArrayMesh
static var _rune_texture: Texture2D


## The rune drawn in the air at `at` (parent space) over `draw` seconds, then
## it flares (the burst) and fades.
static func air_rune(parent: Node3D, at: Vector3, draw: float) -> void:
	var mi := _rune_quad(parent, at, 1.0)
	var mat := mi.material_override as ShaderMaterial
	var tween := mi.create_tween()
	tween.tween_property(mat, "shader_parameter/progress", 1.0, draw * 0.9)
	tween.tween_interval(draw * 0.1)
	tween.tween_property(mat, "shader_parameter/flare", 1.0, 0.05)
	tween.tween_property(mat, "shader_parameter/fade", 0.0, 0.3)
	tween.tween_callback(mi.queue_free)
	LightSource.flash(parent, at, 2.5, FrostBloom.COLOR, draw + 0.2)


## Unspent Verses: a faint rune hanging over a section that hit nothing,
## bobbing, until a cast spends it (`spend_runes`) or it fades out.
static func missed_rune(parent: Node3D, at: Vector3) -> Node3D:
	var mi := _rune_quad(parent, at, 0.55)
	var mat := mi.material_override as ShaderMaterial
	mat.set_shader_parameter("progress", 1.0)
	mat.set_shader_parameter("fade", 0.0)
	var tween := mi.create_tween()
	tween.tween_property(mat, "shader_parameter/fade", 0.4, 0.3)
	tween.tween_interval(RUNE_HANG)
	tween.tween_property(mat, "shader_parameter/fade", 0.0, 0.5)
	tween.tween_callback(mi.queue_free)
	var bob := mi.create_tween().set_loops()
	bob.tween_property(mi, "position:y", at.y + 0.12, 0.9).set_trans(Tween.TRANS_SINE)
	bob.tween_property(mi, "position:y", at.y - 0.05, 0.9).set_trans(Tween.TRANS_SINE)
	return mi


## The stored runes flare and burst with the empowered cast.
static func spend_runes(runes: Array[Node3D]) -> void:
	for mi in runes:
		if not is_instance_valid(mi):
			continue
		var mat := (mi as MeshInstance3D).material_override as ShaderMaterial
		var tween := mi.create_tween()
		tween.tween_property(mat, "shader_parameter/fade", 1.0, 0.05)
		tween.parallel().tween_property(mat, "shader_parameter/flare", 1.0, 0.05)
		tween.tween_property(mat, "shader_parameter/fade", 0.0, 0.3)
		tween.tween_callback(mi.queue_free)


## Absolute Zero: a frozen enemy shatters, ice chunks flying.
static func shatter(parent: Node3D, at: Vector3) -> void:
	var p := _shard_particles(18, 0.06, 0.12, 0.6)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.35
	p.spread = 70.0
	p.position = at + Vector3(0, 0.5, 0)
	parent.add_child(p)
	p.finished.connect(p.queue_free)
	LightSource.flash(parent, at + Vector3(0, 0.7, 0), 2.0, FrostBloom.COLOR, 0.3)


## One layer of the bloom bursting at `at` (parent space, on the ground):
## `count` sections, the first centred on `facing` (Glacier Line: along it),
## sized by `n` (FrostBloom numbers).
static func burst(parent: Node3D, at: Vector3, facing: Vector3, n: Dictionary, count: int, layer: int) -> void:
	var root := Node3D.new()
	root.position = at
	parent.add_child(root)
	var line: bool = n.glacier_line
	var spikes := _spikes(root, facing, n, count, layer)
	var seams := _seams(root, facing, n, count, layer)
	# The mist, shards and flash: round the middle, or along this stretch of the line.
	var frame := Node3D.new()
	root.add_child(frame)
	var size: Vector2
	if line:
		var l := FrostBloom.seg_length(n) * count
		var w := FrostBloom.line_width(n)
		frame.position = facing * (FrostBloom.LINE_START + l * (layer + 0.5))
		frame.rotation.y = -atan2(facing.z, facing.x)  # Its x runs along the line.
		size = Vector2(l * 0.5, w * 0.7)
	else:
		var r := FrostBloom.ring(n, layer).y
		size = Vector2(r, r)
		_ring(frame, r)
	var mists := _mist(frame, size * 1.1, 3 if layer == 0 else 2)
	_shards(frame, size, line)
	LightSource.flash(parent, at + frame.position + Vector3(0, 0.8, 0), maxf(size.x, size.y) + 2.5, FrostBloom.COLOR, 0.45)
	var life := GROW + HOLD + SINK + 0.4 + (0.03 * count if line else 0.1)
	var spike_mat := spikes.material_override as ShaderMaterial
	var step := func(t: float) -> void:
		spike_mat.set_shader_parameter("t", t)
		for m: ShaderMaterial in mists:
			m.set_shader_parameter("t", t)
		var seam := Color(FrostBloom.COLOR.lightened(0.3), 1.0 - smoothstep(0.1, 0.7, t))
		for s: StandardMaterial3D in seams:
			s.albedo_color = seam
	var tween := root.create_tween()
	tween.tween_method(step, 0.0, life, life)
	tween.tween_callback(root.queue_free)


## The spikes: one MultiMesh. Each section gets its share by its area,
## scattered over it (kept off the borders), leaning outward.
static func _spikes(root: Node3D, facing: Vector3, n: Dictionary, count: int, layer: int) -> MultiMeshInstance3D:
	var line: bool = n.glacier_line
	var radius: float = n.radius
	var start := atan2(facing.z, facing.x)
	var side := facing.cross(Vector3.UP)
	var width := TAU / count
	var bounds := FrostBloom.ring(n, layer)
	var inner := maxf(bounds.x, 0.35)
	var l := FrostBloom.seg_length(n)
	var w := FrostBloom.line_width(n)
	var area := l * w if line else PI * (bounds.y * bounds.y - inner * inner) / count
	var per := clampi(roundi(area / SPIKE_AREA), 3, mini(SPIKES_PER_SECTION, SPIKES_MAX / count))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _spike()
	mm.instance_count = per * count
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var k := 0
	for s in count:
		for j in per:
			var u := (j + rng.randf()) / per
			var pos: Vector3
			var out: Vector3
			var h: float
			var delay: float
			if line:
				var along := FrostBloom.LINE_START + l * (count * layer + s) + lerpf(0.15, l - 0.15, rng.randf())
				var across := rng.randf_range(-0.5, 0.5) * w
				pos = facing * along + side * across
				out = (facing + side * signf(across) * 0.8).normalized()
				h = lerpf(1.3, 0.6, absf(across) / (w * 0.5)) * rng.randf_range(0.8, 1.15)
				delay = 0.03 * s + rng.randf() * 0.03  # It runs along the line.
			else:
				var r := lerpf(inner, bounds.y * 0.95, sqrt(u))
				var gap := minf(BORDER_GAP + 0.18 / r, width * 0.3)
				var a := start + s * width + rng.randf_range(-width * 0.5 + gap, width * 0.5 - gap)
				out = Vector3(cos(a), 0, sin(a))
				pos = out * r
				h = clampf(lerpf(0.45, 1.35, r / radius), 0.45, 1.6) * rng.randf_range(0.75, 1.2)
				delay = 0.06 * clampf((r - inner) / radius, 0.0, 1.0) + rng.randf() * 0.03
			var lean := deg_to_rad(rng.randf_range(22.0, 42.0))
			var thick := h * rng.randf_range(0.22, 0.32)
			var axis := out.cross(Vector3.UP).normalized()
			var basis := Basis(axis, -lean) * Basis(Vector3.UP, rng.randf() * TAU)
			basis = basis.scaled_local(Vector3(thick, h, thick))
			mm.set_instance_transform(k, Transform3D(basis, pos + Vector3(0, -0.04, 0)))
			mm.set_instance_custom_data(k, Color(delay, rng.randf(), 0, 0))
			k += 1
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/ice_spike.gdshader")
	mat.set_shader_parameter("grow", GROW)
	mat.set_shader_parameter("hold", HOLD)
	mat.set_shader_parameter("sink", SINK)
	mat.set_shader_parameter("rim_color", FrostBloom.COLOR)
	var inst := MultiMeshInstance3D.new()
	inst.multimesh = mm
	inst.material_override = mat
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(inst)
	return inst


## The seams: a thin glowing cut along each border (round: from the inner
## edge out; Glacier Line: across the line between boxes).
static func _seams(root: Node3D, facing: Vector3, n: Dictionary, count: int, layer: int) -> Array[StandardMaterial3D]:
	var out: Array[StandardMaterial3D] = []
	var line: bool = n.glacier_line
	var cuts: Array = []  # [middle, angle of the cut, length]
	if line:
		var side := facing.cross(Vector3.UP)
		var l := FrostBloom.seg_length(n)
		var base := FrostBloom.LINE_START + l * count * layer
		for k in range(0 if layer > 0 else 1, count):
			cuts.append([facing * (base + k * l), atan2(side.z, side.x), FrostBloom.line_width(n)])
	else:
		var bounds := FrostBloom.ring(n, layer)
		var inner := maxf(bounds.x, 0.3)
		var width := TAU / count
		for s in count:
			var a := atan2(facing.z, facing.x) + width * (s + 0.5)
			var dir := Vector3(cos(a), 0, sin(a))
			cuts.append([dir * (inner + bounds.y) * 0.5, a, bounds.y - inner])
	for cut: Array in cuts:
		var plane := PlaneMesh.new()
		plane.size = Vector2(cut[2], 0.06)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.albedo_color = Color(FrostBloom.COLOR.lightened(0.3), 1.0)
		var mi := MeshInstance3D.new()
		mi.mesh = plane
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = (cut[0] as Vector3) + Vector3(0, 0.05, 0)
		mi.rotation.y = -float(cut[1])
		root.add_child(mi)
		out.append(mat)
	return out


## The cold mist: low layers rolling out over `reach` (x along, y across; m).
static func _mist(frame: Node3D, reach: Vector2, layers: int) -> Array[ShaderMaterial]:
	var out: Array[ShaderMaterial] = []
	var size := reach * 2.4
	var base := randf() * 40.0
	for i in layers:
		var plane := PlaneMesh.new()
		plane.size = size
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://shaders/frost_mist.gdshader")
		mat.set_shader_parameter("radius", reach * (1.0 + 0.08 * i))
		mat.set_shader_parameter("size", size)
		mat.set_shader_parameter("seed", base + i * 5.3)
		mat.set_shader_parameter("color", Color(FrostBloom.MIST, 0.36 - 0.09 * i))
		var mi := MeshInstance3D.new()
		mi.mesh = plane
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position.y = 0.08 + 0.16 * i
		frame.add_child(mi)
		out.append(mat)
	return out


## Ice shards thrown up and out with the burst (round: off a ring; Glacier
## Line: all along this stretch).
static func _shards(frame: Node3D, reach: Vector2, line: bool) -> void:
	var p := _shard_particles(16 if not line else 20, 0.03, 0.07, 0.7)
	if line:
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.emission_box_extents = Vector3(reach.x, 0.1, reach.y * 0.6)
	else:
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
		p.emission_ring_axis = Vector3.UP
		p.emission_ring_radius = reach.x * 0.6
		p.emission_ring_inner_radius = 0.4
		p.emission_ring_height = 0.1
	p.position.y = 0.2
	frame.add_child(p)


static func _shard_particles(amount: int, size_min: float, size_max: float, life: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.mesh = TechFX.shard_mesh()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = FrostBloom.COLOR.lightened(0.4)
	p.material_override = mat
	p.amount = amount
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = 0.9
	p.direction = Vector3(0, 1, 0)
	p.spread = 50.0
	p.initial_velocity_min = 2.5
	p.initial_velocity_max = 5.0
	p.gravity = Vector3(0, -14, 0)
	p.scale_amount_min = size_min
	p.scale_amount_max = size_max
	p.angular_velocity_min = -400.0
	p.angular_velocity_max = 400.0
	p.emitting = true
	return p


## A frost ring sweeping out over the ground to `radius`.
static func _ring(frame: Node3D, radius: float) -> void:
	var mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(2.0, 2.0)
	mesh.mesh = plane
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_texture = RuneStoneArt.ring_texture()
	mat.albedo_color = Color(FrostBloom.COLOR, 0.9)
	mesh.material_override = mat
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.position.y = 0.04
	mesh.scale = Vector3.ONE * 0.3
	frame.add_child(mesh)
	var tween := mesh.create_tween().set_parallel()
	tween.tween_property(mesh, "scale", Vector3.ONE * radius * 1.05, 0.25).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(mat, "albedo_color", Color(FrostBloom.COLOR, 0.0), 0.4).set_delay(0.1)


## A billboard quad with the air rune shader, `size` m.
static func _rune_quad(parent: Node3D, at: Vector3, size: float) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/air_rune.gdshader")
	mat.set_shader_parameter("rune", _rune())
	mat.set_shader_parameter("color", FrostBloom.COLOR)
	for param: String in ["progress", "flare"]:  # Set first, so tweens find them.
		mat.set_shader_parameter(param, 0.0)
	mat.set_shader_parameter("fade", 1.0)
	var mi := MeshInstance3D.new()
	mi.mesh = quad
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = at
	parent.add_child(mi)
	return mi


## One spike: a six-sided ice crystal, 1 high (+y), 1 wide at the base, a
## short straight body then a long point. Flat facets; UV.y = height (0..1),
## UV.x = which face (for the facets' shading).
static func _spike() -> ArrayMesh:
	if _spike_mesh != null:
		return _spike_mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides := 6
	var body := 0.22
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		var b0 := Vector3(cos(a0), 0, sin(a0)) * 0.5
		var b1 := Vector3(cos(a1), 0, sin(a1)) * 0.5
		var m0 := b0 * 0.85 + Vector3(0, body, 0)
		var m1 := b1 * 0.85 + Vector3(0, body, 0)
		var tip := Vector3(0, 1, 0)
		var f := float(i) / sides
		_tri(st, b0, m1, b1, f, [0.0, body, 0.0])
		_tri(st, b0, m0, m1, f, [0.0, body, body])
		_tri(st, m0, tip, m1, f, [body, 1.0, body])
	_spike_mesh = st.commit()
	return _spike_mesh


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, face: float, hs: Array) -> void:
	var n := (b - a).cross(c - a).normalized()
	if n.dot(a + b + c - Vector3(0, (a.y + b.y + c.y), 0)) < 0.0:  # Face outward.
		var tmp := b
		b = c
		c = tmp
		var th: float = hs[1]
		hs[1] = hs[2]
		hs[2] = th
		n = -n
	var pts := [a, b, c]
	for i in 3:
		st.set_normal(n)
		st.set_uv(Vector2(face, hs[i]))
		st.add_vertex(pts[i])


## The air rune's texture: Ansuz (UiOrnaments.FUTHARK) as glowing strokes.
## Red = glow, green = how far along the strokes (in drawing order).
static func _rune() -> Texture2D:
	if _rune_texture != null:
		return _rune_texture
	var size := 128
	var unit := 16.0
	var off := Vector2(40.0 - unit, 16.0)  # The rune's x 1..4, y 0..6 centred.
	var segs: Array = []  # [a, b, start length]
	var total := 0.0
	for stroke: Array in UiOrnaments.FUTHARK[3]:
		for i in stroke.size() - 1:
			var a: Vector2 = off + (stroke[i] as Vector2) * unit
			var b: Vector2 = off + (stroke[i + 1] as Vector2) * unit
			segs.append([a, b, total])
			total += a.distance_to(b)
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var q := Vector2(x + 0.5, y + 0.5)
			var best := INF
			var along := 0.0
			for seg: Array in segs:
				var a: Vector2 = seg[0]
				var b: Vector2 = seg[1]
				var ab := b - a
				var t := clampf((q - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
				var d := q.distance_to(a + ab * t)
				if d < best:
					best = d
					along = (float(seg[2]) + ab.length() * t) / total
			var glow := smoothstep(4.5, 1.2, best) + 0.4 * exp(-best / 6.0)
			img.set_pixel(x, y, Color(clampf(glow, 0.0, 1.0), along, 0.0, 1.0))
	_rune_texture = ImageTexture.create_from_image(img)
	return _rune_texture
