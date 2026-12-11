class_name PropMesh
extends RefCounted
## Procedural meshes for props. Everything is a tube swept along a path with a
## radius per point (spine sections, spikes, tendons, sinew, cables). Normals
## point straight out from the path, which is enough for the banded pixel
## lighting. The prop shader draws both sides, so open ends can't be seen through.

static var _joint: ArrayMesh


## A tube along `path` with one radius per point.
## `colors` (optional, one per point) become vertex colours (spike tips darken this way).
## `caps` closes both ends. `shape` (optional) = func(ring_index: int, angle: float) -> float,
## a radius multiplier per vertex (dents, crushed sides).
static func sweep(path: PackedVector3Array, radii: PackedFloat32Array, sides: int = 8,
		colors: PackedColorArray = PackedColorArray(), caps: bool = true,
		shape: Callable = Callable()) -> ArrayMesh:
	var n := path.size()
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var cols := PackedColorArray()
	var indices := PackedInt32Array()
	var normal := Vector3.ZERO
	var first_t := Vector3.ZERO
	var last_t := Vector3.ZERO
	for i in n:
		var t: Vector3
		if i == 0:
			t = path[1] - path[0]
		elif i == n - 1:
			t = path[n - 1] - path[n - 2]
		else:
			t = path[i + 1] - path[i - 1]
		t = t.normalized()
		if i == 0:
			first_t = t
			normal = t.cross(Vector3.UP)
			if normal.length() < 0.01:
				normal = t.cross(Vector3.RIGHT)
			normal = normal.normalized()
		else:
			# Parallel transport: keep the ring's frame from twisting along the path.
			normal = (normal - t * normal.dot(t)).normalized()
		last_t = t
		var binormal := t.cross(normal)
		var color := colors[i] if colors.size() == n else Color.WHITE
		for s in sides + 1:  # The last vertex repeats the first, so the seam closes.
			var a := TAU * s / sides
			var dir := normal * cos(a) + binormal * sin(a)
			var r := radii[i]
			if shape.is_valid():
				r *= shape.call(i, a)
			verts.append(path[i] + dir * r)
			normals.append(dir)
			cols.append(color)
	# Normals from the actual surface (around x along), so tapers and dents catch the light.
	var row := sides + 1
	for i in n:
		for s in sides + 1:
			var around := verts[i * row + (s + 1) % sides] - verts[i * row + (s - 1 + sides) % sides]
			var along := verts[mini(i + 1, n - 1) * row + s] - verts[maxi(i - 1, 0) * row + s]
			var nrm := around.cross(along)
			if nrm.length() > 0.00001:
				nrm = nrm.normalized()
				normals[i * row + s] = nrm if nrm.dot(normals[i * row + s]) > 0.0 else -nrm
	for i in n - 1:
		for s in sides:
			var a := i * (sides + 1) + s
			var b := a + sides + 1
			indices.append_array([a, a + 1, b, a + 1, b + 1, b])
	if caps:
		for end in [0, n - 1]:
			var centre := verts.size()
			verts.append(path[end])
			normals.append(-first_t if end == 0 else last_t)
			cols.append(colors[end] if colors.size() == n else Color.WHITE)
			var ring: int = end * (sides + 1)
			for s in sides:
				indices.append_array([centre, ring + s, ring + s + 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## A tube along the Y axis (-0.5..0.5) from a radius profile (sampled evenly).
static func lathe(profile: Array, sides: int, rings: int = -1, shape: Callable = Callable()) -> ArrayMesh:
	if rings < 2:
		rings = profile.size()
	var path := PackedVector3Array()
	var radii := PackedFloat32Array()
	for i in rings:
		var t := float(i) / (rings - 1)
		path.append(Vector3(0, -0.5 + t, 0))
		var f := t * (profile.size() - 1)
		var k := mini(int(f), profile.size() - 2)
		radii.append(lerpf(profile[k], profile[k + 1], f - k))
	return sweep(path, radii, sides, PackedColorArray(), true, shape)


## One spine section, unit size (radius ~1, length 1 along Y): a barrel with a
## raised ridge, made unique: uneven profile, a few dents, sometimes a side
## crushed in or a chunk knocked out. Scale the instance to size it.
static func vertebra(rng: RandomNumberGenerator) -> ArrayMesh:
	# Short flat-ish ends, a straight body and a sharp raised collar near one end.
	var profile := [0.5, 0.86, 0.98, 1.0, 1.0, 1.04, 1.2, 1.2, 0.98, 0.86, 0.5]
	if rng.randf() < 0.5:
		profile.reverse()
	for i in range(1, profile.size() - 1):
		profile[i] *= rng.randf_range(0.92, 1.07)
	var dents := []  # [along 0..1, angle, angular width, depth]
	for i in rng.randi_range(2, 5):
		dents.append([rng.randf(), rng.randf() * TAU, rng.randf_range(0.3, 0.8), rng.randf_range(0.12, 0.32)])
	if rng.randf() < 0.3:  # A chunk knocked out.
		dents.append([rng.randf_range(0.3, 0.7), rng.randf() * TAU, 0.5, 0.55])
	var crush_angle := rng.randf() * TAU
	var crush := rng.randf_range(0.0, 0.25)
	# Plated: a few raised ribs running along the section, unevenly spaced.
	var plates := rng.randi_range(4, 7)
	var plate_phase := rng.randf() * TAU
	var rings := 16
	var shape := func(ring: int, angle: float) -> float:
		var along := float(ring) / (rings - 1)
		var m := 1.0 - crush * pow(maxf(cos(angle - crush_angle), 0.0), 2.0)
		m += 0.06 * pow(maxf(cos(angle * plates + plate_phase + sin(angle * 2.0)), 0.0), 6.0)
		for d: Array in dents:
			var da: float = wrapf(angle - float(d[1]), -PI, PI) / float(d[2])
			var dt: float = (along - float(d[0])) / 0.16
			m -= float(d[3]) * exp(-da * da - dt * dt)
		return maxf(m, 0.35)
	return lathe(profile, 16, rings, shape)


## A radius-multiplier `shape` for `lathe`/`sweep`: `count` random dents up to
## `depth` deep (share of the radius). `rings` = the tube's ring count.
static func dents(rng: RandomNumberGenerator, count: int, depth: float, rings: int) -> Callable:
	var list := []  # [along 0..1, angle, angular width, depth]
	for i in count:
		list.append([rng.randf(), rng.randf() * TAU, rng.randf_range(0.3, 0.9), depth * rng.randf_range(0.4, 1.0)])
	return func(ring: int, angle: float) -> float:
		var along := float(ring) / (rings - 1)
		var m := 1.0
		for d: Array in list:
			var da: float = wrapf(angle - float(d[1]), -PI, PI) / float(d[2])
			var dt: float = (along - float(d[0])) / 0.18
			m -= float(d[3]) * exp(-da * da - dt * dt)
		return maxf(m, 0.4)


## A box (centred, `size` in metres) with `count` dents pushed into its faces,
## up to `depth` metres deep. The edges stay straight (the dents fade out toward
## them), so the faces never split apart. `div` = grid cells per face side.
static func dented_box(size: Vector3, rng: RandomNumberGenerator, count: int, depth: float, div: int = 7) -> ArrayMesh:
	var half := size * 0.5
	var hits := []  # [centre, radius, depth]
	for i in count:
		var c := Vector3(rng.randf_range(-half.x, half.x), rng.randf_range(-half.y, half.y), rng.randf_range(-half.z, half.z))
		var axis := rng.randi() % 3
		c[axis] = half[axis] * (-1.0 if rng.randf() < 0.5 else 1.0)
		var smallest := minf(size.x, minf(size.y, size.z))
		hits.append([c, smallest * rng.randf_range(0.2, 0.5), depth * rng.randf_range(0.4, 1.0)])
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var row := div + 1
	for axis in 3:
		for sgn in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[axis] = sgn
			var u := Vector3.ZERO
			u[(axis + 1) % 3] = 1.0
			var v := Vector3.ZERO
			v[(axis + 2) % 3] = 1.0
			var base := verts.size()
			var grid := PackedVector3Array()
			for j in row:
				for i in row:
					var s := float(i) / div
					var t := float(j) / div
					var p: Vector3 = n * half[axis] + u * (s - 0.5) * size[(axis + 1) % 3] + v * (t - 0.5) * size[(axis + 2) % 3]
					var fade := pow(sin(PI * s) * sin(PI * t), 0.6)
					var push := 0.0
					for h: Array in hits:
						var dist: float = (p - h[0]).length() / float(h[1])
						push += float(h[2]) * exp(-dist * dist)
					grid.append(p - n * push * fade)
			for j in row:
				for i in row:
					var du := grid[j * row + mini(i + 1, div)] - grid[j * row + maxi(i - 1, 0)]
					var dv := grid[mini(j + 1, div) * row + i] - grid[maxi(j - 1, 0) * row + i]
					var nrm := du.cross(dv).normalized()
					verts.append(grid[j * row + i])
					normals.append(nrm if nrm.dot(n) > 0.0 else -nrm)
			for j in div:
				for i in div:
					var a := base + j * row + i
					var b := a + row
					indices.append_array([a, a + 1, b, a + 1, b + 1, b])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## The wet sinew between two sections, unit size.
static func joint() -> ArrayMesh:
	if _joint == null:
		_joint = lathe([0.62, 0.82, 0.9, 0.82, 0.62], 10)
	return _joint


## A point on a quadratic bezier.
static func bezier(p0: Vector3, p1: Vector3, p2: Vector3, t: float) -> Vector3:
	var u := 1.0 - t
	return p0 * u * u + p1 * 2.0 * u * t + p2 * t * t


## A curved, tapering horn from `base` growing along `out`, bending toward `curl`
## by `bend` (0 = straight, 1 = hooked), with `wobble` pushing its middle off line.
## Pale at the base, dark at the tip (vertex colours).
static func horn(base: Vector3, out: Vector3, curl: Vector3, length: float, width: float,
		bend: float = 0.6, wobble: Vector3 = Vector3.ZERO) -> ArrayMesh:
	var p0 := base - out * width * 1.2
	var p1 := base + out * length * 0.6 + wobble * length * 0.25
	var p2 := base + out * length * 0.7 + curl * length * bend
	var path := PackedVector3Array()
	var radii := PackedFloat32Array()
	var colors := PackedColorArray()
	var steps := 7
	for i in steps:
		var t := float(i) / (steps - 1)
		path.append(bezier(p0, p1, p2, t))
		radii.append(maxf(width * pow(1.0 - t, 0.9), 0.004))
		colors.append(Color.WHITE.lerp(Color(0.25, 0.2, 0.18), smoothstep(0.45, 1.0, t)))
	return sweep(path, radii, 6, colors)


## Two perpendicular unit vectors to `axis`.
static func perpendiculars(axis: Vector3) -> Array:
	var u := axis.cross(Vector3.UP)
	if u.length() < 0.01:
		u = axis.cross(Vector3.RIGHT)
	u = u.normalized()
	return [u, axis.cross(u).normalized()]


## A basis whose Y axis points along `axis`.
static func basis_along(axis: Vector3) -> Basis:
	var p := perpendiculars(axis)
	return Basis(p[0], axis.normalized(), -p[1]).orthonormalized()
