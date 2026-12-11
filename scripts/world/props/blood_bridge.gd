class_name BloodBridge
extends PropBase
## The bridge set piece (Jacob): a river of blood cuts across the whole world
## and the road crosses it on an old steel bridge. The ground shader leaves the
## river's band open (World sets its `river`); below it the blood flows sideways
## (`shaders/blood_river.gdshader`) between banks of bone, rock and meat.
## The bridge (second pass, Jacob wanted a lot more juice): a sagging deck of
## mixed plates (rusty, painted, scorched grating, solid plates, old bone slabs,
## a couple of holes) with hazard-striped kerbs, pooled blood and creeping flesh;
## I-beam girders on concrete pillars; bent and broken railings; a ribcage over
## the walkway, steel truss arches taking turns with huge bone ribs, sinew and
## cables hanging off them, a red warning light blinking on top; old lamps (one
## flickering, one dead and sparking) pooling cold light on the deck and
## glinting on the blood. Under the character the deck dips, rust flakes fall
## and the plates rattle; blood drips off the girders. In the river: splashes
## and wakes at the pillars, bubbles, bone and meat drifting past, and now and
## then a hand, a tentacle or a big bubble breaking the surface. Red mist.
## Centred on the road's middle; the river runs along local x, the road along z.
## Call `setup()` before adding it to the tree. World asks `deck_height()` to
## keep the character's feet on the sagging deck.

## Half the river's width (along the road).
const RIVER_HALF := 6.0
## How far the deck runs onto the land at each end.
const LAND := 2.5
## Half the deck's width.
const DECK_HALF := 1.5
## The blood's surface, below the ground.
const SURFACE_Y := -1.5
## Blood flow speed (m/s, mid-stream it runs a bit faster).
const FLOW := 1.2
## How far either way the river is drawn (metres from the bridge).
const REACH := 26.0
## How far the deck sags in the middle, and dips under the character.
const SAG := 0.14
const DIP := 0.045
## Height of the ribcage arches over the deck.
const ARCH_H := 2.7
const LAMP_COLOR := Color(0.5, 0.95, 0.9)
const WARN_COLOR := Color(1.0, 0.15, 0.1)

static var _glow_tex: GradientTexture2D

var _dir: float = 1.0
var _plates: Array[Node3D] = []
var _floaters: Array = []  # [node, speed, bob phase]
var _pillars: Array[Vector3] = []
var _lamps: Array = []  # [kind, bulb material, glow materials, base alphas]
var _warn: Array = []  # [bulb material, glow material]
var _time: float = 0.0
var _next_splash: float = 0.5
var _next_drip: float = 0.3
var _next_rise: float = 2.5
var _last_plate: int = -1


## `dir` = which way the blood flows (+1 = toward +x).
func setup(p_seed: int, dir: float) -> void:
	_rng.seed = p_seed
	_dir = dir


func _ready() -> void:
	_build_girders()  # First: sets the pillars the river's wakes need.
	_build_river()
	for sz: float in [-1.0, 1.0]:
		_build_bank(sz)
	_build_deck()
	_build_railings()
	_build_arches()
	_build_lamps()
	_build_bone()
	_build_floaters()
	_build_mist()
	_build_drips()


# --- Helpers ---------------------------------------------------------------------

func _half() -> float:
	return RIVER_HALF + LAND


## The deck's resting height at local z (sagging toward the middle).
func _sag(z: float) -> float:
	var t := z / _half()
	return -SAG * (1.0 - t * t) if absf(t) < 1.0 else 0.0


## Where the character is along the deck (local z), and whether it's on it.
func _char_z() -> float:
	return Mood.focus.z - position.z


## Extra dip under the character's weight at local z.
func _dip(z: float) -> float:
	var c := _char_z()
	var t := z / _half()
	if absf(c) > _half() or absf(t) > 1.0:
		return 0.0
	var ct := c / _half()
	return DIP * maxf(0.0, 1.0 - absf(z - c) / 3.0) * (1.0 - ct * ct)


## Is local z under the arches (World draws the character on top there)?
func covers(z: float) -> bool:
	return absf(z) < 7.2


## The deck's top under the character right now (World puts its feet there).
func deck_height(z: float) -> float:
	return _sag(z) - _dip(z)


func _box(size: Vector3, material: Material, at: Vector3, parent: Node3D = null, rot := Vector3.ZERO) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	var mi := _mesh_on(parent if parent != null else self, box, material, at, Vector3.ONE)
	mi.rotation = rot
	return mi


func _tube(path: PackedVector3Array, radius: float, material: Material, parent: Node3D = null) -> MeshInstance3D:
	var radii := PackedFloat32Array()
	for i in path.size():
		radii.append(radius)
	return _mesh_on(parent if parent != null else self, PropMesh.sweep(path, radii, 6), material, Vector3.ZERO, Vector3.ONE)


## A sagging line (cable, sinew) between two points.
func _hang(a: Vector3, b: Vector3, sag: float, radius: float, material: Material) -> void:
	var path := PackedVector3Array()
	for k in 9:
		var t := k / 8.0
		path.append(a.lerp(b, t) + Vector3(0, -sag * sin(PI * t), 0))
	_tube(path, radius, material)


static func _glow_texture() -> GradientTexture2D:
	if _glow_tex == null:
		var gradient := Gradient.new()
		gradient.set_color(0, Color(1, 1, 1, 1))
		gradient.set_color(1, Color(1, 1, 1, 0))
		gradient.add_point(0.35, Color(1, 1, 1, 0.45))
		_glow_tex = GradientTexture2D.new()
		_glow_tex.gradient = gradient
		_glow_tex.fill = GradientTexture2D.FILL_RADIAL
		_glow_tex.fill_from = Vector2(0.5, 0.5)
		_glow_tex.fill_to = Vector2(1.0, 0.5)
		_glow_tex.width = 64
		_glow_tex.height = 64
	return _glow_tex


## A soft glow (blended, not added: additive under the mist overflowed to black).
## `flat` = lying on a surface (light pools, glints), else a billboard halo.
func _glow(color: Color, alpha: float, size: Vector2, at: Vector3, flat: bool) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_texture = _glow_texture()
	material.albedo_color = Color(color.r, color.g, color.b, alpha)
	if not flat:
		material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	var quad := QuadMesh.new()
	quad.size = size
	var mi := _mesh_on(self, quad, material, at, Vector3.ONE)
	if flat:
		mi.rotation.x = -PI * 0.5
	return material


func _bulb(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	return material


# --- River and banks -------------------------------------------------------------

func _build_river() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(REACH * 2.0, RIVER_HALF * 2.0 + 1.2)
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/blood_river.gdshader")
	material.set_shader_parameter("flow", FLOW * _dir)
	material.set_shader_parameter("half_width", RIVER_HALF)
	var spots := PackedVector2Array()
	for p in _pillars:
		spots.append(Vector2(p.x, p.z))
	material.set_shader_parameter("pillars", spots)
	_mesh_on(self, plane, material, Vector3(0, SURFACE_Y, 0), Vector3.ONE)


## One bank (sz = -1 far, +1 near): a face of rock and old bone dropping into
## the blood, ribs and vertebrae and skulls set in it, meat heaped on the lip
## and hanging down in sinews, blood dribbling; a concrete abutment under the deck.
func _build_bank(sz: float) -> void:
	var face := sz * (RIVER_HALF - 0.35)  # Where the face meets the river (covers the ragged ground edge).
	var x := -REACH
	while x < REACH:
		var w := _rng.randf_range(2.2, 3.2)
		var cx := x + w * 0.5
		x += w * 0.85
		if absf(cx) - w * 0.5 < DECK_HALF + 0.5:
			continue
		var depth := _rng.randf_range(1.0, 1.4)
		var top := _rng.randf_range(-0.08, 0.22)  # A ragged lip, poking up out of the ground.
		var stone := "ruin" if _rng.randf() < 0.45 else "old_bone"
		var chunk := _mesh_on(self, PropMesh.dented_box(Vector3(w, 1.95, depth), _rng, 9, 0.3, 6), _mat(stone),
				Vector3(cx, top - 0.975, face + sz * (depth * 0.5 - _rng.randf_range(0.0, 0.5))), Vector3.ONE)
		chunk.rotation = Vector3(sz * _rng.randf_range(-0.05, 0.15), _rng.randf_range(-0.2, 0.2), _rng.randf_range(-0.08, 0.08))
		# Boulders of bone and stone, and meat heaped along the lip.
		for k in _rng.randi_range(1, 2):
			var s := _rng.randf_range(0.4, 0.9)
			_mesh_on(self, PropMesh.dented_box(Vector3(s * 1.3, s, s), _rng, 4, 0.12, 4), _mat("old_bone" if _rng.randf() < 0.6 else "ruin"),
					Vector3(cx + _rng.randf_range(-w * 0.4, w * 0.4), top + s * 0.2, face + sz * _rng.randf_range(0.2, 0.9)), Vector3.ONE)
		for k in _rng.randi_range(2, 4):
			_blob(Vector3(_rng.randf_range(0.5, 1.2), _rng.randf_range(0.2, 0.4), 0.6), _mat("flesh" if _rng.randf() < 0.75 else "raw"),
					Vector3(cx + _rng.randf_range(-w * 0.45, w * 0.45), top + 0.05, face + sz * _rng.randf_range(0.1, 1.0)))
		# Bones set in the face: a rib arching along it, vertebrae, now and then a skull.
		if _rng.randf() < 0.6:
			var y := _rng.randf_range(-1.1, -0.3)
			var a := Vector3(cx - w * 0.4, y, face - sz * 0.08)
			var b := Vector3(cx + w * 0.4, y + _rng.randf_range(-0.3, 0.3), face - sz * 0.08)
			var path := PackedVector3Array()
			var radii := PackedFloat32Array()
			var cols := PackedColorArray()
			for k in 7:
				var t := k / 6.0
				path.append(a.lerp(b, t) + Vector3(0, 0, -sz * sin(PI * t) * 0.25))
				radii.append(0.07 * (1.0 - 0.5 * t))
				cols.append(Color.WHITE.lerp(Color(0.4, 0.33, 0.28), t))
			_mesh_on(self, PropMesh.sweep(path, radii, 6, cols), _mat("bone"), Vector3.ZERO, Vector3.ONE)
		for k in _rng.randi_range(0, 2):
			var v := _mesh_on(self, PropMesh.vertebra(_rng), _mat("bone"),
					Vector3(cx + _rng.randf_range(-w * 0.4, w * 0.4), _rng.randf_range(-1.2, -0.2), face - sz * 0.05), Vector3(0.16, 0.1, 0.16))
			v.rotation = Vector3(PI * 0.5, _rng.randf() * TAU, 0)
		if _rng.randf() < 0.2:
			var at := Vector3(cx + _rng.randf_range(-w * 0.3, w * 0.3), _rng.randf_range(-0.9, -0.4), face - sz * 0.1)
			_blob(Vector3(0.36, 0.4, 0.34), _mat("old_bone"), at)
			for ex: float in [-1.0, 1.0]:
				_blob(Vector3(0.1, 0.1, 0.06), _mat("throat"), at + Vector3(ex * 0.08, 0.04, -sz * 0.15))
		# Meat at the waterline, sinews and meat curtains hanging down the face.
		for k in _rng.randi_range(1, 3):
			_blob(Vector3(_rng.randf_range(0.5, 1.0), 0.3, 0.4), _mat("flesh"),
					Vector3(cx + _rng.randf_range(-w * 0.4, w * 0.4), SURFACE_Y + 0.05, face - sz * 0.05))
		for k in _rng.randi_range(0, 2):
			var hx := cx + _rng.randf_range(-w * 0.4, w * 0.4)
			_hang(Vector3(hx, top - 0.05, face - sz * 0.05), Vector3(hx + _rng.randf_range(-0.6, 0.6), SURFACE_Y + 0.05, face - sz * 0.2),
					-0.15, _rng.randf_range(0.03, 0.06), _mat("flesh"))
		if _rng.randf() < 0.5:
			_blob(Vector3(0.35, _rng.randf_range(0.6, 1.0), 0.2), _mat("raw"),
					Vector3(cx + _rng.randf_range(-w * 0.3, w * 0.3), -0.55, face - sz * 0.08))
		# Blood dribbling down.
		for k in _rng.randi_range(1, 3):
			var run := _rng.randf_range(0.4, 1.3)
			_box(Vector3(0.05, run, 0.02), _mat("wound"), Vector3(cx + _rng.randf_range(-w * 0.4, w * 0.4), top - 0.05 - run * 0.5, face - sz * 0.03))
	# The abutment the deck rests on, meat crawling up it.
	_box(Vector3(DECK_HALF * 2.0 + 1.4, 1.95, 1.3), _mat("concrete"), Vector3(0, -1.0, face + sz * 0.5))
	for sx: float in [-1.0, 1.0]:
		_blob(Vector3(0.8, 0.35, 0.5), _mat("flesh"), Vector3(sx * (DECK_HALF + 0.3), SURFACE_Y + 0.05, face - sz * 0.05))
		_blob(Vector3(0.4, 0.8, 0.25), _mat("flesh"), Vector3(sx * (DECK_HALF + 0.4), -0.6, face - sz * 0.02))


# --- The deck --------------------------------------------------------------------

## Mixed plates (each its own node, so it can sag, dip and rattle): mostly
## grating in rusty, olive, scorched or bare steel, some solid plates, some old
## bone slabs, two with a hole at one side. Kerbs striped hazard-yellow and black.
## Blood pooled in the sag, flesh creeping in over the edges.
func _build_deck() -> void:
	var half := _half()
	var count := int(half * 2.0)
	var holes := [_rng.randi_range(4, 7), _rng.randi_range(count - 8, count - 5)]
	for i in count:
		var plate := Node3D.new()
		plate.position = Vector3(0, _sag(-half + 0.5 + i), -half + 0.5 + i)
		if _rng.randf() < 0.25:
			plate.rotation = Vector3(_rng.randf_range(-0.03, 0.03), 0, _rng.randf_range(-0.025, 0.025))
		add_child(plate)
		_plates.append(plate)
		var roll := _rng.randf()
		if i in holes:
			_grating(plate, true)
		elif roll < 0.6:
			_grating(plate, false)
		elif roll < 0.85:
			var tone: String = ["olive", "rust_heavy", "scorched", "metal"][_rng.randi() % 4]
			_mesh_on(plate, PropMesh.dented_box(Vector3(DECK_HALF * 2.0 - 0.1, 0.05, 0.94), _rng, 3, 0.015, 4), _mat(tone),
					Vector3(0, -0.03, 0), Vector3.ONE)
			for sx: float in [-1.0, 1.0]:
				for sz: float in [-1.0, 1.0]:
					_blob(Vector3(0.04, 0.03, 0.04), _mat("metal"), Vector3(sx * (DECK_HALF - 0.15), 0.0, sz * 0.38), plate)
			for k in 4:  # Tread ridges.
				_box(Vector3(DECK_HALF * 1.6, 0.012, 0.03), _mat(tone), Vector3(0, 0.0, -0.3 + k * 0.2), plate)
		else:
			_mesh_on(plate, PropMesh.dented_box(Vector3(DECK_HALF * 2.0 - 0.15, 0.08, 0.92), _rng, 5, 0.03, 5), _mat("old_bone"),
					Vector3(0, -0.045, 0), Vector3.ONE)
		# Kerbs: hazard stripes, worn to rust here and there.
		for sx: float in [-1.0, 1.0]:
			var kerb := "paint" if i % 2 == 0 else "scorched"
			if _rng.randf() < 0.2:
				kerb = "rust_heavy"
			_box(Vector3(0.1, 0.14, 0.98), _mat(kerb), Vector3(sx * (DECK_HALF - 0.02), 0.02, 0), plate)
			# Flesh creeping in over the edge (and hanging off it).
			if _rng.randf() < 0.35:
				_blob(Vector3(0.35, 0.16, _rng.randf_range(0.5, 0.9)), _mat("flesh"), Vector3(sx * (DECK_HALF - 0.12), 0.04, _rng.randf_range(-0.2, 0.2)), plate)
				_blob(Vector3(0.18, _rng.randf_range(0.3, 0.6), 0.25), _mat("flesh"), Vector3(sx * (DECK_HALF + 0.06), -0.2, 0), plate)
		# Blood pooled where it sags most.
		var mid := 1.0 - absf(-half + 0.5 + i) / half
		if _rng.randf() < mid * 0.55:
			_blob(Vector3(_rng.randf_range(0.5, 1.3), 0.025, _rng.randf_range(0.35, 0.8)), _mat("wound"),
					Vector3(_rng.randf_range(-0.7, 0.7), 0.005, _rng.randf_range(-0.2, 0.2)), plate)


## A grating plate: bars over a dark sub-plate. `hole` = the bars and the
## sub-plate are gone at one side (the blood shows through).
func _grating(plate: Node3D, hole: bool) -> void:
	var tone: String = ["metal", "rust_heavy", "olive", "scorched", "rust_heavy"][_rng.randi() % 5]
	var width := DECK_HALF * 2.0 - 0.14
	var gap_side := 1.0 if _rng.randf() < 0.5 else -1.0
	var gap := _rng.randf_range(0.5, 0.75) if hole else 0.0
	_box(Vector3(width - gap, 0.02, 0.92), _mat("hole"), Vector3(-gap_side * gap * 0.5, -0.06, 0), plate)
	for k in 6:
		var z := -0.4 + k * 0.16
		var bar_len := width - gap - (_rng.randf_range(0.0, 0.25) if hole else 0.0)
		var bar_x := -gap_side * (width - bar_len) * 0.5
		if not hole and _rng.randf() < 0.08:  # A bar snapped off at one end.
			var cut := _rng.randf_range(0.3, 0.8)
			bar_len -= cut
			bar_x = cut * 0.5 * (1.0 if _rng.randf() < 0.5 else -1.0)
		var bar := _box(Vector3(bar_len, 0.035, 0.06), _mat(tone), Vector3(bar_x, -0.02, z), plate)
		if hole and _rng.randf() < 0.4:
			bar.rotation.z = gap_side * _rng.randf_range(0.05, 0.15)  # Bent down into the gap.
	_box(Vector3(0.06, 0.04, 0.92), _mat(tone), Vector3(0, -0.025, 0), plate)
	if hole:
		for k in 3:  # Torn-off bar stubs hanging down.
			var stub := _box(Vector3(0.05, 0.25, 0.05), _mat("rust_heavy"),
					Vector3(gap_side * (width * 0.5 - gap + 0.05), -0.14, -0.35 + k * 0.35), plate)
			stub.rotation.z = gap_side * _rng.randf_range(0.2, 0.6)


## Two I-beams under the deck edges on concrete pillars, cross beams between,
## rivets and rust streaks; cables hanging into the blood.
func _build_girders() -> void:
	var half := _half()
	for sx: float in [-1.0, 1.0]:
		var x := sx * (DECK_HALF - 0.15)
		_box(Vector3(0.06, 0.5, half * 2.0), _mat("metal"), Vector3(x, -0.5, 0))
		_box(Vector3(0.28, 0.05, half * 2.0), _mat("rust_heavy"), Vector3(x, -0.25, 0))
		_box(Vector3(0.28, 0.05, half * 2.0), _mat("rust_heavy"), Vector3(x, -0.75, 0))
		for k in int(half * 2.0 / 0.5):
			_blob(Vector3(0.03, 0.03, 0.03), _mat("chitin"), Vector3(x + sx * 0.04, -0.32, -half + 0.25 + k * 0.5), self)
		for k in 10:
			var run := _rng.randf_range(0.15, 0.4)
			_box(Vector3(0.012, run, _rng.randf_range(0.04, 0.12)), _mat("rust_heavy" if _rng.randf() < 0.6 else "wound"),
					Vector3(x + sx * 0.035, -0.3 - run * 0.5, _rng.randf_range(-half, half)))
	var z := -half + 1.0
	while z < half:
		_box(Vector3(DECK_HALF * 2.0 - 0.3, 0.1, 0.08), _mat("metal"), Vector3(0, -0.55, z))
		z += 2.0
	for sz: float in [-1.0, 1.0]:
		for sx: float in [-1.0, 1.0]:
			var at := Vector3(sx * (DECK_HALF - 0.15), 0, sz * RIVER_HALF * 0.42)
			_pillars.append(at)
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.2
			cyl.bottom_radius = 0.26
			cyl.height = 1.3
			_mesh_on(self, cyl, _mat("concrete"), at + Vector3(0, -1.45, 0), Vector3.ONE)
			_box(Vector3(0.5, 0.1, 0.5), _mat("concrete"), at + Vector3(0, -0.82, 0))
			for k in 4:
				var a := TAU * k / 4.0 + _rng.randf() * 0.8
				_blob(Vector3(0.3, 0.22, 0.3), _mat("flesh"), at + Vector3(cos(a) * 0.24, SURFACE_Y + 0.04, sin(a) * 0.24))
	for i in 4:
		var sx := 1.0 if _rng.randf() < 0.5 else -1.0
		var from := Vector3(sx * (DECK_HALF - 0.05), -0.75, _rng.randf_range(-RIVER_HALF + 1.0, RIVER_HALF - 1.0))
		var tip := from + Vector3(sx * _rng.randf_range(0.2, 0.8), 0, _rng.randf_range(-0.6, 0.6))
		tip.y = SURFACE_Y + 0.02
		_loose_cable(from, (from + tip) * 0.5 + Vector3(sx * 0.3, 0.1, 0), tip, 0.03, i == 0)


## Posts along both edges, some bent outward or short, some missing; rails sag
## between the ones still standing.
func _build_railings() -> void:
	var half := _half()
	var count := 9
	for sx: float in [-1.0, 1.0]:
		var tops: Array = []
		for i in count:
			var z := -half + 0.3 + i * (half * 2.0 - 0.6) / (count - 1)
			if _rng.randf() < 0.15:
				tops.append(null)
				continue
			var post := Node3D.new()
			post.position = Vector3(sx * (DECK_HALF - 0.02), _sag(z) + 0.08, z)
			var bent := _rng.randf() < 0.3
			post.rotation = Vector3(_rng.randf_range(-0.08, 0.08), 0, sx * (-_rng.randf_range(0.25, 0.6) if bent else _rng.randf_range(-0.05, 0.05)))
			add_child(post)
			var height := _rng.randf_range(0.85, 0.95) if not bent or _rng.randf() < 0.6 else _rng.randf_range(0.35, 0.6)
			_box(Vector3(0.06, height, 0.06), _mat("rust_heavy" if _rng.randf() < 0.5 else "metal"), Vector3(0, height * 0.5, 0), post)
			tops.append(post.transform * Vector3(0, height, 0) if height > 0.7 else null)
		for i in count - 1:
			if tops[i] == null or tops[i + 1] == null:
				continue
			var a: Vector3 = tops[i]
			var b: Vector3 = tops[i + 1]
			_hang(a, b, _rng.randf_range(0.02, 0.12), 0.022, _mat("metal"))
			_hang(a + Vector3(0, -0.4, 0), b + Vector3(0, -0.4, 0), _rng.randf_range(0.02, 0.1), 0.015, _mat("rust_heavy"))


# --- Over the deck ---------------------------------------------------------------

## The ribcage over the walkway: steel truss arches taking turns with pairs of
## huge bone ribs (their tips don't meet), sinew from the ribs down to the
## railings, cables slung from arch to arch, a red warning light on the middle one.
func _build_arches() -> void:
	var zs := [-6.2, -3.1, 0.0, 3.1, 6.2]
	var w := DECK_HALF + 0.12
	var apexes: Array[Vector3] = []
	for n in zs.size():
		var z: float = zs[n]
		var base := _sag(z)
		if n % 2 == 0:
			# Steel truss: two curves joined by zigzag struts, bolted feet.
			var tone := "rust_heavy" if _rng.randf() < 0.6 else "metal"
			var rows: Array = []
			for dz: float in [-0.13, 0.13]:
				var path := PackedVector3Array()
				for i in 15:
					var a := PI * i / 14.0
					path.append(Vector3(-cos(a) * w, base + sin(a) * ARCH_H, z + dz))
				_tube(path, 0.055, _mat(tone))
				rows.append(path)
			var inner := PackedVector3Array()
			for i in 15:
				var a := PI * i / 14.0
				inner.append(Vector3(-cos(a) * (w - 0.28), base + sin(a) * (ARCH_H - 0.3), z))
			_tube(inner, 0.035, _mat(tone))
			for i in 14:
				var row_a: PackedVector3Array = rows[i % 2]
				_tube(PackedVector3Array([row_a[i], inner[i + 1]]), 0.02, _mat("metal"))
			for sx: float in [-1.0, 1.0]:
				_box(Vector3(0.3, 0.12, 0.45), _mat("scorched"), Vector3(sx * w, base + 0.06, z))
			apexes.append(Vector3(0, base + ARCH_H, z))
			if n == 2:
				var bulb := _bulb(WARN_COLOR)
				_box(Vector3(0.14, 0.1, 0.14), _mat("chitin"), Vector3(0, base + ARCH_H + 0.08, z))
				_box(Vector3(0.09, 0.08, 0.09), bulb, Vector3(0, base + ARCH_H + 0.17, z))
				_warn = [bulb, _glow(WARN_COLOR, 0.35, Vector2(0.8, 0.8), Vector3(0, base + ARCH_H + 0.2, z), false)]
		else:
			# Bone ribs rising from both sides and curling in.
			for sx: float in [-1.0, 1.0]:
				var p0 := Vector3(sx * w, base - 0.3, z)
				var p1 := Vector3(sx * (w + 0.35), base + ARCH_H * 0.85, z + _rng.randf_range(-0.2, 0.2))
				var p2 := Vector3(sx * _rng.randf_range(0.2, 0.5), base + ARCH_H * _rng.randf_range(0.95, 1.1), z + _rng.randf_range(-0.3, 0.3))
				var path := PackedVector3Array()
				var radii := PackedFloat32Array()
				var cols := PackedColorArray()
				for i in 11:
					var t := i / 10.0
					path.append(PropMesh.bezier(p0, p1, p2, t))
					radii.append(lerpf(0.14, 0.035, t))
					cols.append(Color.WHITE.lerp(Color(0.35, 0.28, 0.24), smoothstep(0.5, 1.0, t)))
				_mesh_on(self, PropMesh.sweep(path, radii, 7, cols), _mat("bone"), Vector3.ZERO, Vector3.ONE)
				# Flesh where it roots, sinew down to the railing.
				_blob(Vector3(0.45, 0.3, 0.45), _mat("flesh"), p0 + Vector3(sx * 0.1, 0.25, 0))
				var mid := PropMesh.bezier(p0, p1, p2, 0.55)
				_hang(mid, Vector3(sx * (DECK_HALF - 0.02), base + 0.95, z + _rng.randf_range(-0.8, 0.8)), -0.1, 0.03, _mat("flesh"))
				if _rng.randf() < 0.6:
					_hang(PropMesh.bezier(p0, p1, p2, 0.8), PropMesh.bezier(p0, p1, p2, 0.8) + Vector3(-sx * 0.3, -1.1, 0), -0.05, 0.02, _mat("flesh"))
			apexes.append(Vector3(0, base + ARCH_H * 0.95, z))
	# Cables slung from arch to arch, hanging low.
	for n in apexes.size() - 1:
		for k in 1:
			var off := Vector3(_rng.randf_range(-0.6, 0.6), -_rng.randf_range(0.0, 0.3), 0)
			_hang(apexes[n] + off, apexes[n + 1] + off * 0.8, _rng.randf_range(0.25, 0.45), 0.025, _cable_mat())


## Old lamps on posts along the edges: cold light pooling on the deck below and
## glinting on the blood. One flickers, one is dead and spits sparks.
func _build_lamps() -> void:
	var kinds := ["on", "flicker", "on", "dead"]
	for i in 4:
		var j := _rng.randi_range(i, 3)
		var swap: String = kinds[i]
		kinds[i] = kinds[j]
		kinds[j] = swap
	var zs := [-5.0, -1.6, 1.6, 5.0]
	for i in 4:
		var sx := -1.0 if i % 2 == 0 else 1.0
		var z: float = zs[i]
		var base := _sag(z)
		var x := sx * (DECK_HALF + 0.08)
		_box(Vector3(0.08, 1.7, 0.08), _mat("scorched"), Vector3(x, base + 0.85, z))
		var arm := _box(Vector3(0.6, 0.05, 0.05), _mat("scorched"), Vector3(x - sx * 0.28, base + 1.68, z))
		arm.rotation.z = sx * 0.12
		var head_at := Vector3(x - sx * 0.55, base + 1.62, z)
		_box(Vector3(0.24, 0.1, 0.18), _mat("chitin"), head_at)
		var kind: String = kinds[i]
		var bulb := _bulb(LAMP_COLOR if kind != "dead" else Color(0.05, 0.07, 0.07))
		_box(Vector3(0.18, 0.03, 0.12), bulb, head_at + Vector3(0, -0.06, 0))
		if kind == "dead":
			_add_spark(head_at + Vector3(0, -0.08, 0), Vector3(0, -1, 0))
			continue
		var glows: Array[StandardMaterial3D] = [
			_glow(LAMP_COLOR, 0.45, Vector2(0.9, 0.9), head_at + Vector3(0, -0.08, 0), false),
			_glow(LAMP_COLOR, 0.22, Vector2(2.4, 2.0), Vector3(head_at.x * 0.6, base + 0.06, z), true),
			_glow(LAMP_COLOR, 0.3, Vector2(1.0, 3.5), Vector3(sx * (DECK_HALF + 1.6), SURFACE_Y + 0.03, z), true),
		]
		_lamps.append([kind, bulb, glows, [0.45, 0.22, 0.3]])


## Bone grown over the steel: ribs curling down off the girders, vertebrae
## climbing a pillar, knobs fused onto the beams.
func _build_bone() -> void:
	var half := _half()
	for i in 10:
		var sx := 1.0 if _rng.randf() < 0.5 else -1.0
		var base := Vector3(sx * (DECK_HALF - 0.05), _rng.randf_range(-0.7, -0.35), _rng.randf_range(-half + 1.5, half - 1.5))
		var out := Vector3(sx * _rng.randf_range(0.4, 0.8), -1.0, _rng.randf_range(-0.3, 0.3)).normalized()
		var curl := Vector3(-sx * 0.6, -0.2, _rng.randf_range(-0.4, 0.4)).normalized()
		_mesh_on(self, PropMesh.horn(base, out, curl, _rng.randf_range(0.6, 1.1), _rng.randf_range(0.05, 0.08), 0.7),
				_mat("bone"), Vector3.ZERO, Vector3.ONE)
	var pillar: Vector3 = _pillars[_rng.randi() % _pillars.size()]
	for k in 4:
		var v := _mesh_on(self, PropMesh.vertebra(_rng), _mat("bone"),
				pillar + Vector3(0.22, SURFACE_Y + 0.15 + k * 0.17, 0.05), Vector3(0.13, 0.08, 0.13))
		v.rotation = Vector3(0, _rng.randf() * TAU, 0.2)
	for i in 6:
		var sx := 1.0 if _rng.randf() < 0.5 else -1.0
		_blob(Vector3(0.16, 0.12, 0.22) * _rng.randf_range(0.8, 1.4), _mat("old_bone"),
				Vector3(sx * (DECK_HALF - 0.12), -0.78, _rng.randf_range(-half, half)), self)


# --- Life ------------------------------------------------------------------------

## Bone and meat drifting past with the flow.
func _build_floaters() -> void:
	for i in 9:
		var node := Node3D.new()
		var z := _rng.randf_range(-RIVER_HALF + 1.0, RIVER_HALF - 1.0)
		node.position = Vector3(_rng.randf_range(-REACH, REACH), SURFACE_Y, z)
		node.rotation.y = _rng.randf() * TAU
		add_child(node)
		var kind := _rng.randi() % 3
		if kind == 0:
			_mesh_on(node, PropMesh.horn(Vector3(-0.4, 0.02, 0), Vector3.RIGHT, Vector3.FORWARD, 0.8, 0.06, 0.4), _mat("bone"), Vector3.ZERO, Vector3.ONE)
		elif kind == 1:
			var v := _mesh_on(node, PropMesh.vertebra(_rng), _mat("bone"), Vector3(0, 0.02, 0), Vector3(0.18, 0.1, 0.18))
			v.rotation.x = PI * 0.5
		else:
			_blob(Vector3(0.45, 0.16, 0.35), _mat("flesh"), Vector3(0, 0.02, 0), node)
			_blob(Vector3(0.25, 0.12, 0.2), _mat("raw"), Vector3(0.1, 0.06, 0.05), node)
		_floaters.append([node, _flow_at(z), _rng.randf() * TAU])


## The blood's speed at local z (as in the river shader: faster mid-stream).
func _flow_at(z: float) -> float:
	return FLOW * _dir * (0.55 + 0.6 * (1.0 - clampf(absf(z) / RIVER_HALF, 0.0, 1.0)))


## A low red haze hanging over the blood, drifting with it.
func _build_mist() -> void:
	var p := CPUParticles3D.new()
	p.local_coords = true
	p.mesh = SmokeVent.puff_mesh()
	p.amount = 36
	p.lifetime = 6.0
	p.preprocess = 6.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(REACH * 0.7, 0.1, RIVER_HALF - 1.0)
	p.direction = Vector3(_dir, 0.3, 0)
	p.spread = 30.0
	p.initial_velocity_min = 0.3
	p.initial_velocity_max = 0.8
	p.gravity = Vector3(0, 0.08, 0)
	p.scale_amount_min = 3.0
	p.scale_amount_max = 5.5
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.35, 0.12, 0.1, 0.0))
	ramp.set_color(1, Color(0.3, 0.2, 0.18, 0.0))
	ramp.add_point(0.3, Color(0.4, 0.1, 0.09, 0.12))
	ramp.add_point(0.7, Color(0.32, 0.12, 0.11, 0.08))
	p.color_ramp = ramp
	p.position = Vector3(0, SURFACE_Y + 0.35, 0)
	add_child(p)


## Blood dripping off the girders' undersides.
func _build_drips() -> void:
	for sx: float in [-1.0, 1.0]:
		var p := CPUParticles3D.new()
		p.local_coords = true
		p.mesh = FX.blood_drop_mesh()
		p.amount = 7
		p.lifetime = 0.6
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.emission_box_extents = Vector3(0.1, 0.0, RIVER_HALF)
		p.direction = Vector3.DOWN
		p.spread = 0.0
		p.initial_velocity_min = 0.0
		p.initial_velocity_max = 0.3
		p.gravity = Vector3(0, -9.8, 0)
		p.scale_amount_min = 0.8
		p.scale_amount_max = 1.4
		p.color_ramp = FX.blood_ramp()
		p.position = Vector3(sx * (DECK_HALF - 0.15), -0.8, 0)
		add_child(p)
		SoundSpot.add(self, &"drip", p.position, Vector2(0.3, 1.0))  # Into the river.


func _process(delta: float) -> void:
	_time += delta
	_tick_sparks(delta)
	for f: Array in _floaters:
		var node: Node3D = f[0]
		node.position.x += float(f[1]) * delta
		if node.position.x > REACH:
			node.position.x -= REACH * 2.0
		elif node.position.x < -REACH:
			node.position.x += REACH * 2.0
		node.position.y = SURFACE_Y + sin(_time * 1.8 + float(f[2])) * 0.03
		node.rotation.y += delta * 0.3 * signf(float(f[1]))
	# The deck: sag, a dip under the character, rattling plates; rust flakes
	# falling into the blood as it steps onto each plate.
	var c := _char_z()
	for i in _plates.size():
		var plate := _plates[i]
		var near := 1.0 - clampf(absf(plate.position.z - c) / 0.7, 0.0, 1.0)
		plate.position.y = _sag(plate.position.z) - _dip(plate.position.z) - 0.018 * near * (0.5 + 0.5 * sin(_time * 30.0 + i))
	var on := int(floor(c + _half()))
	if on != _last_plate and on >= 0 and on < _plates.size():
		_flakes(Vector3(_rng.randf_range(-0.8, 0.8), _sag(c) - 0.1, c))
	_last_plate = on
	_tick_lights()
	_next_splash -= delta
	if _next_splash <= 0.0:
		_next_splash = _rng.randf_range(0.5, 1.4)
		_splash(_pillars[_rng.randi() % _pillars.size()])
	_next_drip -= delta
	if _next_drip <= 0.0:
		_next_drip = _rng.randf_range(0.25, 0.7)
		var sx := 1.0 if _rng.randf() < 0.5 else -1.0
		_ripple(Vector3(sx * (DECK_HALF - 0.15), SURFACE_Y + 0.02, _rng.randf_range(-RIVER_HALF, RIVER_HALF)), 0.5, 0.6)
	_next_rise -= delta
	if _next_rise <= 0.0:
		_next_rise = _rng.randf_range(4.0, 8.0)
		_rise()
	# Free once it's well behind (World leaves it: its far bank is still on screen at the usual despawn).
	if position.z - Mood.focus.z > RIVER_HALF + 20.0:
		queue_free()


func _tick_lights() -> void:
	for lamp: Array in _lamps:
		var level := 1.0
		if lamp[0] == "flicker":
			# Mostly on, dropping out in stutters.
			var n := fmod(_time * 7.3, 13.0)
			level = 0.15 if (n < 0.6 or (n > 4.0 and n < 4.3) or (n > 4.6 and n < 4.8)) else 0.9 + 0.1 * sin(_time * 40.0)
		else:
			level = 0.93 + 0.07 * sin(_time * 3.1 + float(_lamps.find(lamp)))
		var bulb: StandardMaterial3D = lamp[1]
		bulb.albedo_color = LAMP_COLOR * level
		var glows: Array[StandardMaterial3D] = lamp[2]
		for k in glows.size():
			var shimmer := (0.75 + 0.25 * sin(_time * 2.3 + k)) if k == 2 else 1.0
			glows[k].albedo_color.a = float(lamp[3][k]) * level * shimmer
	if not _warn.is_empty():
		var on := fmod(_time, 1.6) < 0.5
		var bulb: StandardMaterial3D = _warn[0]
		var glow: StandardMaterial3D = _warn[1]
		bulb.albedo_color = WARN_COLOR if on else WARN_COLOR * 0.15
		glow.albedo_color.a = 0.35 if on else 0.0


## Rust flakes shaken off the plate the character steps on, falling into the blood.
func _flakes(at: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.local_coords = true
	p.mesh = FX.blood_drop_mesh()
	p.one_shot = true
	p.explosiveness = 0.7
	p.amount = 8
	p.lifetime = 1.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.6, 0.02, 0.3)
	p.direction = Vector3.DOWN
	p.spread = 40.0
	p.initial_velocity_min = 0.2
	p.initial_velocity_max = 0.8
	p.gravity = Vector3(0, -6, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.0
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.55, 0.3, 0.13))
	ramp.set_color(1, Color(0.3, 0.15, 0.07, 0.6))
	p.color_ramp = ramp
	p.position = at
	add_child(p)
	p.finished.connect(p.queue_free)
	p.emitting = true


## A ring spreading on the blood's surface.
func _ripple(at: Vector3, size: float, time: float) -> void:
	var torus := TorusMesh.new()
	torus.inner_radius = 0.45
	torus.outer_radius = 0.5
	var ring := _mesh_on(self, torus, _mat("wound"), at, Vector3(0.2, 0.05, 0.2) * size)
	var tween := ring.create_tween()
	tween.set_parallel(true)
	tween.tween_property(ring, "scale", Vector3(2.0, 0.03, 2.0) * size, time).set_ease(Tween.EASE_OUT)
	tween.tween_property(ring, "position:x", at.x + _flow_at(at.z) * time, time)
	tween.chain().tween_callback(ring.queue_free)


## Something breaks the surface for a moment: a hand, a tentacle, or a big bubble.
func _rise() -> void:
	var x := _rng.randf_range(2.5, 9.0) * (1.0 if _rng.randf() < 0.5 else -1.0)
	var z := _rng.randf_range(-RIVER_HALF + 1.5, RIVER_HALF - 1.5)
	var node := Node3D.new()
	node.position = Vector3(x, SURFACE_Y - 0.7, z)
	add_child(node)
	var kind := _rng.randi() % 3
	var drift := _flow_at(z)
	var tween := node.create_tween()
	if kind == 0:
		_build_hand(node)
		node.rotation = Vector3(_rng.randf_range(-0.3, 0.3), _rng.randf() * TAU, _rng.randf_range(-0.3, 0.3))
		tween.tween_property(node, "position:y", SURFACE_Y + 0.15, 0.9).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
		tween.tween_property(node, "rotation:z", node.rotation.z + 0.4, 1.4).set_trans(Tween.TRANS_SINE)
		tween.tween_property(node, "position:y", SURFACE_Y - 0.9, 1.1).set_ease(Tween.EASE_IN)
	elif kind == 1:
		_build_tentacle(node)
		node.rotation.y = _rng.randf() * TAU
		tween.tween_property(node, "position:y", SURFACE_Y - 0.1, 0.8).set_ease(Tween.EASE_OUT)
		tween.parallel().tween_property(node, "rotation:y", node.rotation.y + 1.6, 3.2)
		tween.tween_property(node, "rotation:x", 0.5, 1.2).set_trans(Tween.TRANS_SINE)
		tween.tween_property(node, "position:y", SURFACE_Y - 1.4, 1.2).set_ease(Tween.EASE_IN)
	else:
		node.position.y = SURFACE_Y
		var dome := _blob(Vector3(0.1, 0.05, 0.1), _mat("wound"), Vector3.ZERO, node)
		tween.tween_property(dome, "scale", Vector3(1.1, 0.55, 1.1), 1.6).set_ease(Tween.EASE_OUT)
		var pop := func() -> void:
			dome.visible = false
			_burst_blood(node.position + Vector3(0, 0.1, 0))
		tween.tween_callback(pop)
		tween.tween_interval(0.6)
	tween.parallel().tween_property(node, "position:x", x + drift * 4.0, 4.0)
	tween.chain().tween_callback(node.queue_free)
	_ripple(Vector3(x, SURFACE_Y + 0.02, z), 1.4, 1.6)


## A swollen grey-pink hand reaching up, fingers clawed.
func _build_hand(node: Node3D) -> void:
	_blob(Vector3(0.24, 0.5, 0.2), _mat("flesh"), Vector3(0, 0.05, 0), node)  # Wrist.
	_blob(Vector3(0.3, 0.28, 0.14), _mat("flesh"), Vector3(0, 0.38, 0), node)  # Palm.
	for k in 4:
		var bx := -0.1 + k * 0.067
		var path := PackedVector3Array([Vector3(bx, 0.48, 0), Vector3(bx * 1.2, 0.66, 0.03), Vector3(bx * 1.3, 0.78, 0.1), Vector3(bx * 1.3, 0.82, 0.18)])
		var radii := PackedFloat32Array([0.035, 0.03, 0.025, 0.015])
		_mesh_on(node, PropMesh.sweep(path, radii, 5), _mat("flesh"), Vector3.ZERO, Vector3.ONE)
	var thumb := PackedVector3Array([Vector3(0.13, 0.32, 0), Vector3(0.22, 0.45, 0.04), Vector3(0.25, 0.55, 0.1)])
	_mesh_on(node, PropMesh.sweep(thumb, PackedFloat32Array([0.04, 0.03, 0.018]), 5), _mat("flesh"), Vector3.ZERO, Vector3.ONE)
	_blob(Vector3(0.28, 0.12, 0.22), _mat("wound"), Vector3(0, 0.0, 0), node)  # Blood running off it.


## A thick raw tentacle curling up out of the blood, spiked with bone.
func _build_tentacle(node: Node3D) -> void:
	var path := PackedVector3Array()
	var radii := PackedFloat32Array()
	for i in 10:
		var t := i / 9.0
		path.append(Vector3(sin(t * 2.6) * 0.45 * t, t * 1.5, cos(t * 2.0) * 0.2 - 0.2))
		radii.append(lerpf(0.16, 0.025, t))
	_mesh_on(node, PropMesh.sweep(path, radii, 7), _mat("raw"), Vector3.ZERO, Vector3.ONE)
	for i in range(2, 8, 2):
		var p := path[i]
		var out := Vector3(_rng.randf_range(-1, 1), 0.3, _rng.randf_range(-1, 1)).normalized()
		_mesh_on(node, PropMesh.horn(p, out, Vector3.UP, 0.18, radii[i] * 0.5, 0.4), _mat("bone"), Vector3.ZERO, Vector3.ONE)


func _burst_blood(at: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.local_coords = true
	p.mesh = FX.blood_drop_mesh()
	p.one_shot = true
	p.explosiveness = 0.9
	p.amount = 26
	p.lifetime = 0.9
	p.direction = Vector3.UP
	p.spread = 50.0
	p.initial_velocity_min = 1.5
	p.initial_velocity_max = 3.5
	p.gravity = Vector3(0, -12, 0)
	p.scale_amount_min = 1.2
	p.scale_amount_max = 2.6
	p.color_ramp = FX.blood_ramp()
	p.color_initial_ramp = FX.blood_variation()
	p.position = at
	add_child(p)
	p.finished.connect(p.queue_free)
	p.emitting = true
	_ripple(Vector3(at.x, SURFACE_Y + 0.02, at.z), 1.6, 1.0)


func _splash(pillar: Vector3) -> void:
	var spot := pillar + Vector3(-_dir * 0.28, SURFACE_Y + 0.05, 0)
	var crest := _blob(Vector3(0.5, 0.05, 0.5), _mat("wound"), spot)
	var tween := crest.create_tween()
	tween.tween_property(crest, "scale:y", 0.35, 0.18).set_ease(Tween.EASE_OUT)
	tween.tween_property(crest, "scale:y", 0.03, 0.5).set_ease(Tween.EASE_IN)
	tween.tween_callback(crest.queue_free)
	var p := CPUParticles3D.new()
	p.emitting = false
	p.local_coords = true
	p.mesh = FX.blood_drop_mesh()
	p.one_shot = true
	p.explosiveness = 0.85
	p.amount = 18
	p.lifetime = 0.8
	p.direction = Vector3(-_dir * 0.5, 1, 0)
	p.spread = 30.0
	p.initial_velocity_min = 1.5
	p.initial_velocity_max = 3.2
	p.gravity = Vector3(0, -12, 0)
	p.scale_amount_min = 1.2
	p.scale_amount_max = 2.4
	p.color_ramp = FX.blood_ramp()
	p.color_initial_ramp = FX.blood_variation()
	p.position = spot + Vector3(0, 0.05, 0)
	add_child(p)
	p.finished.connect(p.queue_free)
	p.emitting = true
