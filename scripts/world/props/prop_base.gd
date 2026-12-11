class_name PropBase
extends Node3D
## Shared base for the procedural scenery props (SpineProp, MachineProp):
## a seeded RNG, mesh/blob/strand helpers, sparking cut-cable ends, and the
## shared materials (all on the prop shader). Props live in World's scenery, so
## they slide with the ground; everything they spawn is made in their own space.

static var _materials := {}
static var _sphere_mesh: SphereMesh

var _rng := RandomNumberGenerator.new()
var _sparks: Array = []  # [local position, direction, seconds until the next spark]


## Fires the sparks that are due. Call from `_process`.
func _tick_sparks(delta: float) -> void:
	for spark in _sparks:
		spark[2] -= delta
		if spark[2] <= 0.0:
			FX.spawn_spark(self, spark[0], spark[1])
			var at := to_global(spark[0])
			if Sfx.hears(at, &"spark"):  # Heard only close by.
				Sfx.play(&"spark", at)
			# Mostly a pause, sometimes a quick stutter of sparks.
			spark[2] = _rng.randf_range(0.06, 0.15) if _rng.randf() < 0.35 else _rng.randf_range(0.5, 2.4)


func _add_spark(at: Vector3, dir: Vector3) -> void:
	_sparks.append([at, dir, _rng.randf_range(0.2, 2.0)])


func _mesh_on(parent: Node3D, mesh: Mesh, material: Material, at: Vector3, scl: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.position = at
	mi.scale = scl
	parent.add_child(mi)
	return mi


## Merges every still mesh of this prop into one mesh per material (`MeshMerge`;
## Phase 5: a spine was ~150 draw calls). Meshes under a node in `keep` (they
## move, swell or get freed later) stay as they are. Then the prop sleeps while
## off screen. Call at the end of `_ready`, once everything is built.
## Debug `-- --nomerge` skips the merge (MeshMerge).
func _merge_static(keep: Array = []) -> void:
	MeshMerge.merge(self, keep, true)
	_sleep_off_screen()


## Off screen the prop stops: no `_process`, no particles (Phase 5: most
## loaded scenery is outside the view, and its drips and sparks ran anyway).
func _sleep_off_screen() -> void:
	var box := AABB()
	var first := true
	for node in find_children("*", "GeometryInstance3D", true, false):
		var gi := node as GeometryInstance3D
		var xf := global_transform.affine_inverse() * gi.global_transform
		var b := xf * gi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	var notifier := VisibleOnScreenNotifier3D.new()
	notifier.aabb = box.grow(2.0)  # Room for gushes and sparks.
	add_child(notifier)
	process_mode = PROCESS_MODE_DISABLED
	notifier.screen_entered.connect(func() -> void: process_mode = PROCESS_MODE_INHERIT)
	notifier.screen_exited.connect(func() -> void: process_mode = PROCESS_MODE_DISABLED)


## A blob (unit sphere scaled to `size`, in metres).
func _blob(size: Vector3, material: Material, at: Vector3, parent: Node3D = null) -> MeshInstance3D:
	if _sphere_mesh == null:
		_sphere_mesh = SphereMesh.new()
		_sphere_mesh.radius = 0.5
		_sphere_mesh.height = 1.0
		_sphere_mesh.radial_segments = 12
		_sphere_mesh.rings = 6
	var mi := _mesh_on(parent if parent != null else self, _sphere_mesh, material, at, size)
	mi.rotation.y = _rng.randf() * TAU
	return mi


func _rand_dir() -> Vector3:
	return Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)).normalized()


## A thin sinew strand from `from` to `to`, sagging a little, thicker at the ends.
func _strand(from: Vector3, to: Vector3, width: float, sag: float = 0.15) -> void:
	var mid := (from + to) * 0.5 + Vector3(0, -sag, 0)
	var path := PackedVector3Array()
	var radii := PackedFloat32Array()
	for i in 7:
		var t := i / 6.0
		path.append(PropMesh.bezier(from, mid, to, t))
		radii.append(width * (0.5 + 0.8 * abs(t - 0.5)))
	_mesh_on(self, PropMesh.sweep(path, radii, 5), _mat("flesh"), Vector3.ZERO, Vector3.ONE)


## A lumpy mound of flesh on the ground (a few flattened blobs).
func _mound(at: Vector3, size: float) -> void:
	for i in _rng.randi_range(4, 7):
		var s := size * _rng.randf_range(0.6, 1.2)
		var off := Vector3(_rng.randf_range(-0.6, 0.6), 0, _rng.randf_range(-0.6, 0.6)) * size * 0.6
		_blob(Vector3(s * 1.2, s * 0.55, s), _mat("flesh"), at + off)


## A cable from `from` drooping on a bezier through `mid` to `tip`, ending in
## frayed copper strands. `spark` = the tip sparks now and then.
func _loose_cable(from: Vector3, mid: Vector3, tip: Vector3, thick: float, spark: bool) -> void:
	var path := PackedVector3Array()
	var radii := PackedFloat32Array()
	for i in 9:
		path.append(PropMesh.bezier(from, mid, tip, i / 8.0))
		radii.append(thick)
	_mesh_on(self, PropMesh.sweep(path, radii, 5), _cable_mat(), Vector3.ZERO, Vector3.ONE)
	var dir := (tip - PropMesh.bezier(from, mid, tip, 0.85)).normalized()
	for k in 3:
		var strand := PropMesh.horn(tip, (dir + _rand_dir() * 0.6).normalized(), _rand_dir(),
				thick * _rng.randf_range(2.0, 4.0), thick * 0.35, 0.3)
		_mesh_on(self, strand, _mat("copper"), Vector3.ZERO, Vector3.ONE)
	if spark:
		_add_spark(tip, dir)


func _cable_mat() -> ShaderMaterial:
	var roll := _rng.randf()
	return _mat("cable_red") if roll < 0.2 else (_mat("cable_yellow") if roll < 0.4 else _mat("cable"))


## Shared materials (one per look), all on the prop shader.
static func _mat(name: String) -> ShaderMaterial:
	if _materials.has(name):
		return _materials[name]
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/prop.gdshader")
	var p: Dictionary = {}
	match name:
		"chitin":  # Dark glossy Alien chitin with sharp wet highlights.
			p = {"dark": Color(0.08, 0.08, 0.1), "mid": Color(0.19, 0.19, 0.22),
					"light": Color(0.35, 0.35, 0.39), "shine": Color(0.78, 0.82, 0.84),
					"shininess": 30.0, "shine_cut": 0.5}
		"bone":  # Scorn bone, darkening toward the tips (vertex colours).
			p = {"dark": Color(0.36, 0.30, 0.22), "mid": Color(0.56, 0.49, 0.37),
					"light": Color(0.76, 0.69, 0.55), "shine": Color(0.92, 0.88, 0.78),
					"shininess": 18.0, "shine_cut": 0.7, "vertex_tint": 1.0}
		"flesh":
			p = {"flesh": 1.0, "dark": Color(0.30, 0.12, 0.11), "mid": Color(0.50, 0.27, 0.22),
					"light": Color(0.68, 0.44, 0.36), "shine": Color(0.88, 0.68, 0.60),
					"shininess": 22.0, "shine_cut": 0.55, "swell": 0.05}
		"raw":  # Bright raw meat, slick with blood (the shrine tentacle).
			p = {"flesh": 1.0, "dark": Color(0.36, 0.06, 0.07), "mid": Color(0.62, 0.15, 0.13),
					"light": Color(0.84, 0.36, 0.30), "shine": Color(1.0, 0.78, 0.72),
					"shininess": 26.0, "shine_cut": 0.5, "swell": 0.06}
		"wound":
			p = {"flesh": 1.0, "dark": Color(0.18, 0.02, 0.03), "mid": Color(0.38, 0.04, 0.05),
					"light": Color(0.60, 0.08, 0.07), "shine": Color(0.90, 0.50, 0.45),
					"shininess": 26.0, "shine_cut": 0.5, "swell": 0.08}
		"throat":
			p = {"dark": Color(0.04, 0.0, 0.01), "mid": Color(0.10, 0.01, 0.02),
					"light": Color(0.16, 0.02, 0.03), "shine": Color(0.45, 0.15, 0.15)}
		"glow":  # Cold tech glow (dead tech still running), failing now and then.
			var c := Color(0.45, 0.95, 0.88)
			p = {"dark": c, "mid": c, "light": c, "shine": c, "flicker": 1.0}
		"cable":  # Black rubber insulation.
			p = {"dark": Color(0.05, 0.05, 0.05), "mid": Color(0.12, 0.11, 0.1),
					"light": Color(0.22, 0.2, 0.18), "shine": Color(0.5, 0.5, 0.45), "shininess": 20.0}
		"cable_red":  # Faded red insulation.
			p = {"dark": Color(0.16, 0.04, 0.03), "mid": Color(0.32, 0.08, 0.06),
					"light": Color(0.48, 0.14, 0.1), "shine": Color(0.7, 0.4, 0.35), "shininess": 20.0}
		"cable_yellow":  # Faded hazard-yellow insulation.
			p = {"dark": Color(0.2, 0.16, 0.05), "mid": Color(0.4, 0.33, 0.1),
					"light": Color(0.58, 0.5, 0.2), "shine": Color(0.8, 0.75, 0.5), "shininess": 20.0}
		"copper":
			p = {"dark": Color(0.35, 0.18, 0.08), "mid": Color(0.6, 0.35, 0.15),
					"light": Color(0.85, 0.55, 0.3), "shine": Color(1.0, 0.85, 0.6), "shininess": 24.0}
		"metal":  # Old machine steel, blotched with rust.
			p = {"dark": Color(0.11, 0.11, 0.1), "mid": Color(0.23, 0.22, 0.2),
					"light": Color(0.37, 0.35, 0.31), "shine": Color(0.62, 0.6, 0.54),
					"shininess": 16.0, "shine_cut": 0.65, "rust": 0.55, "noise_scale": 2.0}
		"olive":  # Worn olive-grey military paint, chipped to bare metal (the "rust" patches are bare steel).
			p = {"dark": Color(0.12, 0.13, 0.09), "mid": Color(0.27, 0.28, 0.21),
					"light": Color(0.39, 0.4, 0.31), "shine": Color(0.5, 0.52, 0.42),
					"shininess": 12.0, "shine_cut": 0.75, "rust": 0.32, "noise_scale": 7.0,
					"rust_dark": Color(0.2, 0.19, 0.17), "rust_light": Color(0.46, 0.44, 0.4)}
		"olive_dark":  # The second, darker tone (lid, trim), chipped too.
			p = {"dark": Color(0.07, 0.08, 0.06), "mid": Color(0.18, 0.19, 0.15),
					"light": Color(0.28, 0.29, 0.23), "shine": Color(0.42, 0.43, 0.36),
					"shininess": 14.0, "shine_cut": 0.7, "rust": 0.28, "noise_scale": 8.0,
					"rust_dark": Color(0.18, 0.17, 0.15), "rust_light": Color(0.42, 0.4, 0.36)}
		"rust_heavy":  # Steel eaten through with rust: orange-brown, flaking, barely any bare metal.
			p = {"dark": Color(0.16, 0.08, 0.05), "mid": Color(0.34, 0.17, 0.08),
					"light": Color(0.5, 0.28, 0.13), "shine": Color(0.62, 0.42, 0.25),
					"shininess": 8.0, "shine_cut": 0.85, "rust": 0.5, "noise_scale": 5.0,
					"rust_dark": Color(0.1, 0.05, 0.03), "rust_light": Color(0.58, 0.32, 0.12)}
		"scorched":  # Burnt steel: near black, a dull blue-violet sheen, rust blooming through.
			p = {"dark": Color(0.04, 0.04, 0.05), "mid": Color(0.1, 0.09, 0.11),
					"light": Color(0.18, 0.16, 0.2), "shine": Color(0.42, 0.38, 0.5),
					"shininess": 20.0, "shine_cut": 0.6, "rust": 0.3, "noise_scale": 4.0}
		"paint":  # Faded hazard-ochre panel paint, rusting through.
			p = {"dark": Color(0.24, 0.19, 0.08), "mid": Color(0.44, 0.36, 0.14),
					"light": Color(0.6, 0.5, 0.22), "shine": Color(0.78, 0.7, 0.45),
					"shininess": 12.0, "shine_cut": 0.75, "rust": 0.45, "noise_scale": 3.0}
		"hole":  # The dark inside of a machine.
			p = {"dark": Color(0.02, 0.02, 0.02), "mid": Color(0.04, 0.04, 0.04),
					"light": Color(0.07, 0.065, 0.06), "shine": Color(0.12, 0.11, 0.1)}
		"old_bone":  # Giant, old bone: darker, stained with dried blood in patches.
			p = {"dark": Color(0.3, 0.25, 0.18), "mid": Color(0.48, 0.41, 0.31),
					"light": Color(0.66, 0.59, 0.46), "shine": Color(0.82, 0.77, 0.66),
					"shininess": 14.0, "shine_cut": 0.75, "rust": 0.4, "noise_scale": 0.8,
					"rust_dark": Color(0.2, 0.06, 0.05), "rust_light": Color(0.36, 0.12, 0.08)}
		"ruin":  # Sunken building concrete: darker, soaked with dried blood in big patches.
			p = {"dark": Color(0.16, 0.13, 0.1), "mid": Color(0.27, 0.23, 0.17),
					"light": Color(0.38, 0.33, 0.25), "shine": Color(0.48, 0.43, 0.34),
					"shininess": 8.0, "shine_cut": 0.9, "rust": 0.6, "noise_scale": 0.5,
					"rust_dark": Color(0.16, 0.04, 0.04), "rust_light": Color(0.3, 0.08, 0.07)}
		"rock":  # Dark stone fused with bone (the bone wall), streaked with dried blood.
			p = {"dark": Color(0.17, 0.15, 0.13), "mid": Color(0.31, 0.27, 0.22),
					"light": Color(0.46, 0.41, 0.34), "shine": Color(0.6, 0.54, 0.45),
					"shininess": 8.0, "shine_cut": 0.9, "rust": 0.35, "noise_scale": 0.7}
		"concrete":  # Broken chunks of the road (matches the ground's bone-dust slabs).
			p = {"dark": Color(0.2, 0.17, 0.13), "mid": Color(0.33, 0.28, 0.21),
					"light": Color(0.46, 0.4, 0.3), "shine": Color(0.55, 0.49, 0.38),
					"shininess": 8.0, "shine_cut": 0.9, "rust": 0.2, "noise_scale": 6.0,
					"rust_dark": Color(0.14, 0.11, 0.08), "rust_light": Color(0.26, 0.21, 0.15)}
		"pus":  # Swollen pale-yellow blisters, throbbing.
			p = {"flesh": 1.0, "dark": Color(0.42, 0.33, 0.16), "mid": Color(0.66, 0.56, 0.3),
					"light": Color(0.82, 0.74, 0.45), "shine": Color(0.96, 0.93, 0.78),
					"shininess": 30.0, "shine_cut": 0.45, "swell": 0.03,
					"vein_color": Color(0.5, 0.2, 0.15), "blood_color": Color(0.7, 0.3, 0.15)}
		"glass":  # A dead screen: dark green-black glass with a cold reflection.
			p = {"dark": Color(0.02, 0.05, 0.05), "mid": Color(0.04, 0.09, 0.09),
					"light": Color(0.07, 0.14, 0.13), "shine": Color(0.45, 0.7, 0.68),
					"shininess": 40.0, "shine_cut": 0.4}
	for key in p:
		m.set_shader_parameter(key, p[key])
	_materials[name] = m
	return m
