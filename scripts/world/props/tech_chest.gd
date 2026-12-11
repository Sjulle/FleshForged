class_name TechChest
extends TapProp
## A tech chest (Jacob): a heavy military loot crate standing in a bulge of the
## road. Tap it and the character walks over and presses the panel on its front:
## LED lines light up one after another (cold cyan), the latches flip, and with
## a clunk the arched lid swings open, smoke hisses out of the sides and a cold
## glow rises from the hollow inside. It stays open, the lights slowly dimming.
## `opened` is where loot will drop once loot exists (nothing yet).
## Look: worn two-tone olive paint chipped to bare steel, bevelled corners,
## straps and rivets, handles, a side grille, hazard stripes, dried blood low
## down, meat creeping up its base, hoses trailing into the ground.
## Front (panel) is local +z; World turns it toward the road. Call `setup()`
## before adding it to the tree.

signal opened

const BODY := Vector3(1.7, 0.95, 1.05)
const CORNER := 0.13  # Bevel radius of the vertical corners.
const WALL := 0.06  # Wall thickness (it's hollow).
const ARCH := 0.3  # Height of the arched lid.
const LED_ON := Color(0.45, 0.95, 0.88)
const LED_OFF := Color(0.06, 0.09, 0.09)

static var _glow_tex: GradientTexture2D

var _holder: Node3D
var _lid: Node3D
var _latches: Array[Node3D] = []
var _led_mat := StandardMaterial3D.new()  # Not lit yet.
var _strips: Array[MeshInstance3D] = []
var _panel_mat := StandardMaterial3D.new()
var _screen_mat := StandardMaterial3D.new()
var _floor_mat := StandardMaterial3D.new()
var _halo_mat: StandardMaterial3D
var _hint: bool = false
var _time: float = 0.0
var _lit_mat: StandardMaterial3D


func setup(p_side: float, p_seed: int) -> void:
	side = p_side
	_rng.seed = p_seed


func _ready() -> void:
	for m in [_led_mat, _panel_mat, _screen_mat, _floor_mat]:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_led_mat.albedo_color = LED_OFF
	_panel_mat.albedo_color = LED_OFF
	_screen_mat.albedo_color = Color(0.08, 0.2, 0.18)
	_floor_mat.albedo_color = Color(0.02, 0.03, 0.03)
	_holder = Node3D.new()
	_holder.position.y = BODY.y * 0.5 + 0.06
	_holder.rotation = Vector3(_rng.randf_range(-0.03, 0.03), 0, _rng.randf_range(-0.04, 0.04))
	add_child(_holder)
	_build_shell()
	_build_front()
	_build_sides()
	_build_inside()
	_build_lid()
	_build_wear()
	_build_growth()


# --- Shape -------------------------------------------------------------------

## Rounded-rectangle outline in x/z (counter-clockwise): [points, outward normals].
static func _outline(hx: float, hz: float, r: float, steps: int) -> Array:
	var pts := PackedVector2Array()
	var nrm := PackedVector2Array()
	var corners := [Vector2(hx - r, hz - r), Vector2(r - hx, hz - r), Vector2(r - hx, r - hz), Vector2(hx - r, r - hz)]
	for c in 4:
		var centre: Vector2 = corners[c]
		for s in steps + 1:
			var a := (c + float(s) / steps) * PI * 0.5
			var n := Vector2(cos(a), sin(a))
			pts.append(centre + n * r)
			nrm.append(n)
	return [pts, nrm]


## An open wall band round a rounded rectangle from y0 to y1, flaring out
## `flare` metres at the bottom, with dents: [centre, radius, depth] each.
func _wall(hx: float, hz: float, r: float, y0: float, y1: float, flare: float, hits: Array) -> ArrayMesh:
	var o := _outline(hx, hz, r, 4)
	var pts: PackedVector2Array = o[0]
	var nrm: PackedVector2Array = o[1]
	var count := pts.size()
	var rings := 6
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var cols := PackedColorArray()
	var indices := PackedInt32Array()
	for i in rings:
		var t := float(i) / (rings - 1)
		var y := lerpf(y0, y1, t)
		var grow := flare * (1.0 - t) * (1.0 - t)
		for k in count + 1:
			var p := pts[k % count]
			var n := Vector3(nrm[k % count].x, 0, nrm[k % count].y)
			var base := Vector3(p.x, y, p.y)
			var d := grow
			for hit: Array in hits:
				var c: Vector3 = hit[0]
				var rad: float = hit[1]
				d -= float(hit[2]) * exp(-base.distance_squared_to(c) / (rad * rad))
			verts.append(base + n * d)
			normals.append(n)
			cols.append(Color.WHITE)
	var row := count + 1
	for i in rings - 1:
		for k in count:
			var a := i * row + k
			var b := a + row
			indices.append_array([a, a + 1, b, a + 1, b + 1, b])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## A tube following a rounded-rectangle outline at height y (rims, lips).
func _ring_tube(hx: float, hz: float, r: float, y: float, thick: float, material: Material, parent: Node3D, offset := Vector3.ZERO) -> void:
	var pts: PackedVector2Array = _outline(hx, hz, r, 4)[0]
	var path := PackedVector3Array()
	var radii := PackedFloat32Array()
	for k in pts.size() + 1:
		var p := pts[k % pts.size()]
		path.append(Vector3(p.x, y, p.y) + offset)
		radii.append(thick)
	_mesh_on(parent, PropMesh.sweep(path, radii, 6, PackedColorArray(), false), material, Vector3.ZERO, Vector3.ONE)


func _box(size: Vector3, material: Material, at: Vector3, parent: Node3D = null, rot := Vector3.ZERO) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	var mi := _mesh_on(parent if parent != null else _holder, box, material, at, Vector3.ONE)
	mi.rotation = rot
	return mi


func _rivet(at: Vector3, parent: Node3D = null) -> void:
	_blob(Vector3(0.035, 0.035, 0.025), _mat("metal"), at, parent if parent != null else _holder)


func _strip(size: Vector3, at: Vector3, parent: Node3D = null) -> MeshInstance3D:
	var mi := _box(size, _led_mat, at, parent)
	_strips.append(mi)
	return mi


# --- Body ----------------------------------------------------------------------

func _build_shell() -> void:
	var hx := BODY.x * 0.5
	var hz := BODY.z * 0.5
	var hy := BODY.y * 0.5
	var hits := []
	for i in 6:
		var face := _rng.randf() < 0.6
		var c := Vector3(_rng.randf_range(-hx, hx), _rng.randf_range(-hy * 0.7, hy * 0.8), hz if face else -hz)
		if not face and _rng.randf() < 0.5:
			c = Vector3(hx * (1.0 if _rng.randf() < 0.5 else -1.0), c.y, _rng.randf_range(-hz, hz))
		hits.append([c, _rng.randf_range(0.1, 0.2), _rng.randf_range(0.015, 0.035)])
	# Outer wall (olive, flaring a little at the foot), inner wall (dark machine inside).
	_mesh_on(_holder, _wall(hx, hz, CORNER, -hy, hy, 0.03, hits), _mat("olive"), Vector3.ZERO, Vector3.ONE)
	_mesh_on(_holder, _wall(hx - WALL, hz - WALL, CORNER * 0.6, -hy + 0.1, hy, 0.0, []), _mat("hole"), Vector3.ZERO, Vector3.ONE)
	# Rolled rim over the wall tops, a heavy plinth under it.
	_ring_tube(hx - WALL * 0.5, hz - WALL * 0.5, CORNER * 0.8, hy, 0.045, _mat("olive_dark"), _holder)
	_mesh_on(_holder, _wall(hx + 0.05, hz + 0.05, CORNER + 0.05, -hy - 0.07, -hy + 0.09, 0.03, []), _mat("chitin"), Vector3.ZERO, Vector3.ONE)
	_ring_tube(hx + 0.05, hz + 0.05, CORNER + 0.05, -hy + 0.09, 0.03, _mat("metal"), _holder)
	# Corner guards top and bottom, bolted.
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			for sy: float in [-1.0, 1.0]:
				var at := Vector3(sx * (hx - CORNER * 0.35), sy * (hy - 0.08), sz * (hz - CORNER * 0.35))
				_blob(Vector3(0.2, 0.2, 0.2), _mat("olive_dark"), at, _holder)
				_rivet(at + Vector3(sx * 0.06, 0, sz * 0.06) + Vector3(sx, 0, sz).normalized() * 0.04)
	# Straps round the front and back, riveted.
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var x := sx * 0.42
			_box(Vector3(0.1, BODY.y - 0.02, 0.025), _mat("olive_dark"), Vector3(x, 0, sz * (hz + 0.012)))
			for k in 4:
				_rivet(Vector3(x, -hy + 0.12 + k * 0.23, sz * (hz + 0.03)))


func _build_front() -> void:
	var hx := BODY.x * 0.5
	var hy := BODY.y * 0.5
	var f := BODY.z * 0.5 + 0.015
	# The bezel in the middle: a small dead screen, a keypad and the press panel.
	_box(Vector3(0.56, 0.44, 0.04), _mat("chitin"), Vector3(0, -0.02, f + 0.005))
	_box(Vector3(0.5, 0.38, 0.03), _mat("olive_dark"), Vector3(0, -0.02, f + 0.02))
	_box(Vector3(0.34, 0.12, 0.02), _mat("glass"), Vector3(0, 0.08, f + 0.04))
	_box(Vector3(0.22, 0.015, 0.01), _screen_mat, Vector3(-0.03, 0.09, f + 0.052))
	_box(Vector3(0.12, 0.015, 0.01), _screen_mat, Vector3(-0.08, 0.06, f + 0.052))
	for row in 2:
		for col in 3:
			_box(Vector3(0.045, 0.035, 0.025), _mat("metal"), Vector3(-0.13 + col * 0.06, -0.06 - row * 0.05, f + 0.045))
	_box(Vector3(0.11, 0.09, 0.03), _mat("chitin"), Vector3(0.14, -0.085, f + 0.04))
	_box(Vector3(0.08, 0.06, 0.02), _panel_mat, Vector3(0.14, -0.085, f + 0.055))
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			_rivet(Vector3(sx * 0.24, -0.02 + sy * 0.17, f + 0.045))
	# LED lines (dark until pressed): an upright one near each end, short ones beside the bezel.
	for sx: float in [-1.0, 1.0]:
		_box(Vector3(0.06, BODY.y * 0.62, 0.02), _mat("chitin"), Vector3(sx * (hx - 0.22), 0.02, f))
		_strip(Vector3(0.025, BODY.y * 0.56, 0.02), Vector3(sx * (hx - 0.22), 0.02, f + 0.012))
		for i in 2:
			_strip(Vector3(0.1, 0.02, 0.02), Vector3(sx * 0.31, 0.1 - i * 0.09, f + 0.01))
	# Hazard stripes along the foot: ochre bars slanted across a dark band.
	_box(Vector3(BODY.x - 0.5, 0.08, 0.02), _mat("chitin"), Vector3(0, -hy + 0.16, f))
	var n := 9
	for i in n:
		var x := (i - (n - 1) * 0.5) * 0.12
		if absf(x) < 0.08:
			continue
		_box(Vector3(0.04, 0.075, 0.015), _mat("paint"), Vector3(x, -hy + 0.16, f + 0.012), null, Vector3(0, 0, 0.6))
	# Two latches under the lid's front lip; they flip up at the clunk.
	for sx: float in [-1.0, 1.0]:
		var pivot := Node3D.new()
		pivot.position = Vector3(sx * 0.62, hy - 0.03, f + 0.025)
		_holder.add_child(pivot)
		_box(Vector3(0.14, 0.05, 0.04), _mat("metal"), Vector3(0, 0, -0.01), pivot)
		_box(Vector3(0.1, 0.17, 0.025), _mat("olive_dark"), Vector3(0, -0.09, 0.01), pivot)
		_box(Vector3(0.04, 0.04, 0.02), _mat("metal"), Vector3(0, -0.16, 0.025), pivot)
		_box(Vector3(0.12, 0.06, 0.03), _mat("chitin"), Vector3(sx * 0.62, hy - 0.2, f + 0.005))
		_latches.append(pivot)


func _build_sides() -> void:
	var hx := BODY.x * 0.5
	var hz := BODY.z * 0.5
	for sx: float in [-1.0, 1.0]:
		var x := sx * (hx + 0.012)
		# A slatted vent grille low down.
		_box(Vector3(0.03, 0.26, 0.48), _mat("chitin"), Vector3(x, -0.12, 0))
		for k in 5:
			_box(Vector3(0.03, 0.025, 0.42), _mat("metal"), Vector3(x + sx * 0.012, -0.21 + k * 0.045, 0), null, Vector3(sx * 0.5, 0, 0))
		# A tube handle above it.
		var path := PackedVector3Array()
		var radii := PackedFloat32Array()
		for p: Vector3 in [Vector3(0, 0, -0.2), Vector3(0.1, 0.02, -0.18), Vector3(0.12, 0.02, 0), Vector3(0.1, 0.02, 0.18), Vector3(0, 0, 0.2)]:
			path.append(Vector3(x + sx * p.x, 0.2 + p.y, p.z))
			radii.append(0.022)
		_mesh_on(_holder, PropMesh.sweep(path, radii, 6), _mat("metal"), Vector3.ZERO, Vector3.ONE)
		for sz: float in [-1.0, 1.0]:
			_box(Vector3(0.04, 0.08, 0.07), _mat("olive_dark"), Vector3(x + sx * 0.01, 0.2, sz * 0.2))
	# Back: ports with hoses and cables running off into the ground.
	var back := -hz - 0.012
	for i in 3:
		var at := Vector3(-0.45 + i * 0.4 + _rng.randf_range(-0.08, 0.08), _rng.randf_range(-0.2, 0.15), back)
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.06
		cyl.bottom_radius = 0.07
		cyl.height = 0.08
		var port := _mesh_on(_holder, cyl, _mat("metal"), at - Vector3(0, 0, 0.03), Vector3.ONE)
		port.rotation.x = PI * 0.5
		var from := _holder.position + at - Vector3(0, 0, 0.06)
		var tip := from + Vector3(_rng.randf_range(-0.7, 0.7), 0, -_rng.randf_range(0.9, 1.6))
		tip.y = 0.03
		_loose_cable(from, (from + tip) * 0.5 + Vector3(0, 0.15, 0), tip, 0.045 if i == 1 else 0.03, i == 2)
	_box(Vector3(0.5, 0.3, 0.03), _mat("chitin"), Vector3(0.3, -0.05, back - 0.01))


## The hollow inside: dark floor with ribs, padded walls, a cradle for the loot,
## and a glow that comes on when it opens.
func _build_inside() -> void:
	var hx := BODY.x * 0.5 - WALL
	var hz := BODY.z * 0.5 - WALL
	var floor_y := -BODY.y * 0.5 + 0.1
	_box(Vector3(hx * 2.0, 0.03, hz * 2.0), _mat("hole"), Vector3(0, floor_y, 0))
	_box(Vector3(hx * 2.0 - 0.1, 0.01, hz * 2.0 - 0.1), _floor_mat, Vector3(0, floor_y + 0.02, 0))
	for i in 6:
		_box(Vector3(0.04, 0.05, hz * 2.0 - 0.08), _mat("chitin"), Vector3(-hx + 0.15 + i * (hx * 2.0 - 0.3) / 5.0, floor_y + 0.035, 0))
	# Padding along the inner walls (black rubber cushions).
	for sz: float in [-1.0, 1.0]:
		for i in 4:
			_blob(Vector3(0.34, 0.3, 0.1), _mat("cable"), Vector3(-hx + 0.25 + i * (hx * 2.0 - 0.5) / 3.0, floor_y + 0.32, sz * (hz - 0.04)), _holder)
	for sx: float in [-1.0, 1.0]:
		_blob(Vector3(0.1, 0.3, 0.5), _mat("cable"), Vector3(sx * (hx - 0.04), floor_y + 0.32, 0), _holder)
	# The cradle (empty for now), outlined in LEDs.
	_box(Vector3(0.5, 0.1, 0.3), _mat("metal"), Vector3(0, floor_y + 0.07, 0))
	_box(Vector3(0.42, 0.02, 0.22), _mat("hole"), Vector3(0, floor_y + 0.125, 0))
	for sz: float in [-1.0, 1.0]:
		_strip(Vector3(0.48, 0.015, 0.015), Vector3(0, floor_y + 0.125, sz * 0.14))
	# A cold halo hanging over the opening; faded in by `open()`.
	_halo_mat = FX.glow_material(true)
	_halo_mat.albedo_texture = _cyan_glow()
	_halo_mat.albedo_color = Color(1, 1, 1, 0)
	_halo_mat.blend_mode = BaseMaterial3D.BLEND_MODE_MIX  # Additive under the smoke overflowed to black.
	var quad := QuadMesh.new()
	quad.size = Vector2(2.2, 1.6)
	_mesh_on(_holder, quad, _halo_mat, Vector3(0, BODY.y * 0.5 + 0.1, 0), Vector3.ONE)


static func _cyan_glow() -> GradientTexture2D:
	if _glow_tex == null:
		var gradient := Gradient.new()
		gradient.set_color(0, Color(0.6, 1.0, 0.95, 1.0))
		gradient.set_color(1, Color(0.1, 0.6, 0.6, 0.0))
		gradient.add_point(0.4, Color(0.25, 0.8, 0.75, 0.45))
		_glow_tex = GradientTexture2D.new()
		_glow_tex.gradient = gradient
		_glow_tex.fill = GradientTexture2D.FILL_RADIAL
		_glow_tex.fill_from = Vector2(0.5, 0.5)
		_glow_tex.fill_to = Vector2(1.0, 0.5)
		_glow_tex.width = 64
		_glow_tex.height = 64
	return _glow_tex


## The arched lid, hinged at the back top edge; opens by turning round x.
func _build_lid() -> void:
	var hx := BODY.x * 0.5
	var hz := BODY.z * 0.5
	_lid = Node3D.new()
	_lid.position = Vector3(0, BODY.y * 0.5 + 0.03, -hz)
	_holder.add_child(_lid)
	# A half-round barrel along x (flat underneath), squashed to a low arch.
	var path := PackedVector3Array([Vector3(-hx - 0.02, 0, 0), Vector3(-hx * 0.3, 0, 0), Vector3(hx * 0.3, 0, 0), Vector3(hx + 0.02, 0, 0)])
	var radii := PackedFloat32Array([1.0, 1.0, 1.0, 1.0])
	var flat := func(_ring: int, a: float) -> float:
		var s := sin(a)
		return minf(1.0, 0.05 / s) if s > 0.05 else 1.0
	var barrel := PropMesh.sweep(path, radii, 24, PackedColorArray(), true, flat)
	_mesh_on(_lid, barrel, _mat("olive"), Vector3(0, 0, hz), Vector3(1, ARCH, hz + 0.03))
	# Rolled lip round its edge.
	_ring_tube(hx + 0.02, hz + 0.03, CORNER, -0.01, 0.035, _mat("olive_dark"), _lid, Vector3(0, 0, hz))
	# Straps over the arch, riveted, and an end plate at each side.
	for sx: float in [-1.0, 1.0]:
		var spath := PackedVector3Array()
		var sradii := PackedFloat32Array()
		for i in 13:
			var a := PI * i / 12.0
			spath.append(Vector3(sx * 0.42, sin(a) * (ARCH + 0.012), hz + cos(a) * (hz + 0.045)))
			sradii.append(0.04)
		var strap := _mesh_on(_lid, PropMesh.sweep(spath, sradii, 4), _mat("metal"), Vector3.ZERO, Vector3.ONE)
		strap.scale = Vector3(1.2, 1, 1)
		for i in 5:
			var a := PI * (i + 0.5) / 5.0
			_rivet(Vector3(sx * 0.42, sin(a) * (ARCH + 0.04), hz + cos(a) * (hz + 0.07)), _lid)
		# Hinge knuckles at the back.
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.05
		cyl.bottom_radius = 0.05
		cyl.height = 0.22
		var hinge := _mesh_on(_lid, cyl, _mat("metal"), Vector3(sx * 0.55, -0.02, -0.04), Vector3.ONE)
		hinge.rotation.z = PI * 0.5
	# LED line along the crown, and one along the front lip.
	_strip(Vector3(BODY.x - 0.6, 0.02, 0.05), Vector3(0, ARCH + 0.008, hz), _lid)
	_strip(Vector3(BODY.x - 0.9, 0.025, 0.02), Vector3(0, 0.03, BODY.z + 0.03), _lid)
	# The latch plates on the lip.
	for sx: float in [-1.0, 1.0]:
		_box(Vector3(0.16, 0.06, 0.03), _mat("metal"), Vector3(sx * 0.62, 0.01, BODY.z + 0.045), _lid)
	# Underneath: a circuit board with traces (they light up with the rest).
	_box(Vector3(BODY.x - 0.3, 0.01, BODY.z - 0.3), _mat("glass"), Vector3(0, -0.02, hz), _lid)
	for i in 4:
		_strip(Vector3(_rng.randf_range(0.4, 1.0), 0.006, 0.015), Vector3(_rng.randf_range(-0.25, 0.25), -0.028, hz - 0.3 + i * 0.2), _lid)
	for i in 3:
		_strip(Vector3(0.015, 0.006, _rng.randf_range(0.2, 0.5)), Vector3(-0.5 + i * 0.5, -0.028, hz), _lid)
	for i in 3:
		_box(Vector3(0.12, 0.03, 0.1), _mat("chitin"), Vector3(-0.4 + i * 0.4, -0.04, hz + _rng.randf_range(-0.15, 0.15)), _lid)


# --- Wear ----------------------------------------------------------------------

## Scratches to bare steel, and dried blood splashed up from the ground.
func _build_wear() -> void:
	var hx := BODY.x * 0.5
	var hz := BODY.z * 0.5
	var hy := BODY.y * 0.5
	for i in 9:
		var front := _rng.randf() < 0.65
		var at: Vector3
		var rot := Vector3(0, 0, _rng.randf_range(-0.9, 0.9))
		if front:
			at = Vector3(_rng.randf_range(-hx + 0.2, hx - 0.2), _rng.randf_range(-hy + 0.25, hy - 0.1), hz + 0.006)
		else:
			var sx := 1.0 if _rng.randf() < 0.5 else -1.0
			at = Vector3(sx * (hx + 0.006), _rng.randf_range(-hy + 0.25, hy - 0.1), _rng.randf_range(-hz + 0.2, hz - 0.2))
			rot = Vector3(_rng.randf_range(-0.9, 0.9), PI * 0.5, 0)
		_box(Vector3(_rng.randf_range(0.08, 0.22), 0.007, 0.006), _mat("metal"), at, null, rot)
	# Blood: splats and drip streaks low on the front and sides.
	for i in 8:
		var sx := _rng.randf_range(-1.0, 1.0)
		var y := -hy + _rng.randf_range(0.02, 0.3)
		var on_side := _rng.randf() < 0.35
		var at := Vector3(sx * (hx - 0.1), y, hz + 0.01)
		var size := Vector3(_rng.randf_range(0.12, 0.3), _rng.randf_range(0.06, 0.16), 0.03)
		if on_side:
			at = Vector3(signf(sx) * (hx + 0.01), y, sx * (hz - 0.1))
			size = Vector3(0.03, size.y, size.x)
		_blob(size, _mat("wound"), at, _holder)
	for i in 5:
		var x := _rng.randf_range(-hx + 0.15, hx - 0.15)
		var run := _rng.randf_range(0.12, 0.35)
		_box(Vector3(0.022, run, 0.008), _mat("wound"), Vector3(x, -hy + 0.1 + run * 0.5, hz + 0.018))


func _build_growth() -> void:
	_mound(Vector3(0, 0, -0.4), 0.7)
	for i in _rng.randi_range(4, 6):
		var sx := 1.0 if _rng.randf() < 0.5 else -1.0
		_blob(Vector3(0.35, 0.3, 0.35) * _rng.randf_range(0.7, 1.3), _mat("flesh"),
				Vector3(sx * BODY.x * 0.5, _rng.randf_range(0.0, 0.25), _rng.randf_range(-0.4, 0.4)))
	for i in 2:
		_blob(Vector3(0.3, 0.12, 0.2), _mat("flesh"), Vector3(_rng.randf_range(-0.6, 0.6), 0.03, BODY.z * 0.5 + 0.08))


# --- Behaviour -----------------------------------------------------------------

func _process(delta: float) -> void:
	_time += delta
	_tick_sparks(delta)
	if not used:
		var on := _hint and fmod(_time, 0.8) < 0.4
		_panel_mat.albedo_color = LED_ON if on else LED_OFF
		# The dead screen flickers now and then.
		_screen_mat.albedo_color = Color(0.08, 0.2, 0.18) * (0.4 if fmod(_time * 1.7, 3.1) < 0.12 else 1.0)


func tap_point() -> Vector3:
	return _holder.global_transform * Vector3(0, 0, BODY.z * 0.5)


func stand_off() -> float:
	return 1.4


## The character stops in front of it (World pauses the march) as it gets here.
func arrive_z() -> float:
	return -0.9


func set_hint(on: bool) -> void:
	_hint = on and not tapped


## Pressed: LEDs light one after another, the latches flip, clunk, the lid
## swings open, smoke hisses out, the inside glows, `opened`; then it all dims.
func open() -> void:
	used = true
	_panel_mat.albedo_color = LED_ON
	_screen_mat.albedo_color = LED_ON * 0.8
	_lit_mat = StandardMaterial3D.new()
	_lit_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_lit_mat.albedo_color = LED_ON
	var tween := create_tween()
	for strip in _strips:
		tween.tween_interval(0.04)
		tween.tween_callback(func() -> void: strip.material_override = _lit_mat)
	tween.tween_interval(0.1)
	for latch in _latches:
		tween.parallel().tween_property(latch, "rotation:x", -2.0, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_callback(_clunk)
	tween.tween_property(_lid, "rotation:x", -1.95, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(_floor_mat, "albedo_color", LED_ON * 0.7, 0.3)
	tween.parallel().tween_property(_halo_mat, "albedo_color", Color(1, 1, 1, 0.75), 0.4)
	tween.tween_callback(opened.emit)
	tween.tween_interval(1.5)
	tween.tween_property(_lit_mat, "albedo_color", LED_ON * 0.45, 6.0)
	tween.parallel().tween_property(_floor_mat, "albedo_color", LED_ON * 0.3, 6.0)
	tween.parallel().tween_property(_halo_mat, "albedo_color", Color(1, 1, 1, 0.3), 6.0)


## The lock gives: a jolt through the crate, smoke hissing out of both sides and
## rolling up out of the opening, tinted by the cold light inside.
func _clunk() -> void:
	var shake := create_tween()
	shake.tween_property(_holder, "position:y", _holder.position.y + 0.07, 0.05)
	shake.tween_property(_holder, "position:y", _holder.position.y, 0.12)
	for sx: float in [-1.0, 1.0]:
		_puff(Vector3(sx * (BODY.x * 0.5 + 0.05), BODY.y * 0.4, 0), Vector3(sx, 0.4, 0), 18, 1.5, 3.0)
	_puff(Vector3(0, BODY.y * 0.5, 0.1), Vector3(0, 1, 0.3), 22, 0.8, 1.8)


func _puff(at: Vector3, dir: Vector3, amount: int, speed_min: float, speed_max: float) -> void:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.local_coords = true
	p.mesh = SmokeVent.puff_mesh()
	p.one_shot = true
	p.explosiveness = 0.6
	p.amount = amount
	p.lifetime = 1.8
	p.direction = dir
	p.spread = 25.0
	p.initial_velocity_min = speed_min
	p.initial_velocity_max = speed_max
	p.damping_min = 1.5
	p.damping_max = 3.0
	p.gravity = Vector3(0, 0.6, 0)
	p.scale_amount_min = 1.0
	p.scale_amount_max = 1.8
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.62, 0.86, 0.84, 0.85))
	ramp.set_color(1, Color(0.45, 0.5, 0.5, 0.0))
	p.color_ramp = ramp
	p.position = at
	_holder.add_child(p)
	p.finished.connect(p.queue_free)
	p.emitting = true
