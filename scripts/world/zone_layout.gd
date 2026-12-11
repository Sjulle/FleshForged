class_name ZoneLayout
extends RefCounted
## One zone (Jacob: closed areas like D2 / PoE, about 6 min each): its bounds,
## the main path the character walks from the entrance to the exit, the enemy
## packs and the landmarks. Pure data; World spawns the nodes near the
## character. All positions are flat world (x, z).
##
## The main path snakes across the whole zone: it climbs up the screen in rows,
## swinging far out to the left and right on each, with smaller wiggles between
## (Jacob: it can snake and change direction). Packs sit on it and off to its
## sides, so monsters come in from the sides; some lurk further out and charge
## in from afar (ambushes).
##
## `map` (1 px per metre over the bounds): distance to the path, for the ground
## shader (the worn trail) and for keeping props off the path.

## The zone's area: x from -86 to 86, z from 0 up the screen to -189 (was 90 and -220
## with 6 rows; Jacob 2026-12-10: zones 20% shorter, avg path 785 -> 628 m).
const BOUNDS := Rect2(-86.0, -189.0, 172.0, 189.0)
## Kept clear between the path and the zone's edge.
const MARGIN := 14.0
## Path samples every metre.
const STEP := 1.0
## The map stores path distance up to this (metres).
const MAP_MAX := 16.0
## Rows the path climbs in.
const ROWS := 5  # Was 6 (Jacob 2026-12-10: zones 20% shorter).
## Packs are 1 / 1.25 as far apart as at first (Jacob 2026-12-10: 25% more monsters, so
## the shorter zones keep their XP).
const PACK_GAP := 0.8

var path := PackedVector2Array()
var length: float = 0.0
## Each: {pos: Vector2, members: [{kind, off: Vector2}], dead: [bool], ambush: bool,
## cleared: bool, nodes: [Enemy]} (World fills `nodes` while spawned).
var packs: Array[Dictionary] = []
## Each: {pos: Vector2, kind: 0 skeleton / 1 ruin, side: float, rot: float, seed: int}.
var landmarks: Array[Dictionary] = []
## Test torches beside the path (Jacob: light sources that light up the fog).
## Each: {pos: Vector2, seed: int}.
var torches: Array[Dictionary] = []
var map: Image
var zone_seed: int = 0

var _rng := RandomNumberGenerator.new()
var _dist := PackedFloat32Array()


func _init(p_seed: int, brute_chance: float = 0.3) -> void:
	zone_seed = p_seed
	_rng.seed = p_seed
	_make_path()
	_make_map()
	_place_packs(brute_chance)
	_place_landmarks()
	_place_torches()  # Last, so the packs and landmarks of a seed stay the same.


func entrance() -> Vector2:
	return path[0]


## The point `s` metres along the main path (clamped to its ends).
func point_at(s: float) -> Vector2:
	var f := clampf(s / STEP, 0.0, path.size() - 1.001)
	var i := int(f)
	return path[i].lerp(path[i + 1], f - i)


## The path's direction at `s` (flat, normalized).
func dir_at(s: float) -> Vector2:
	return (point_at(s + 1.0) - point_at(s - 1.0)).normalized()


## Distance from `p` to the main path (up to MAP_MAX).
func path_distance(p: Vector2) -> float:
	var x := int(floor(p.x - BOUNDS.position.x))
	var y := int(floor(p.y - BOUNDS.position.y))
	if x < 0 or y < 0 or x >= int(BOUNDS.size.x) or y >= int(BOUNDS.size.y):
		return MAP_MAX
	return _dist[y * int(BOUNDS.size.x) + x]


## The arc length along the path nearest to `p`, searched from `from` to `to`.
func nearest_s(p: Vector2, from: float, to: float) -> float:
	var best := from
	var best_d := INF
	var s := maxf(from, 0.0)
	while s <= minf(to, length):
		var d := point_at(s).distance_squared_to(p)
		if d < best_d:
			best_d = d
			best = s
		s += STEP
	return best


## Waypoints: the entrance at the bottom, then per row one far out on
## alternating sides with a wiggle point between, then the exit at the top.
## A smooth curve through them, resampled every metre.
func _make_path() -> void:
	var lo := BOUNDS.position.x + MARGIN
	var hi := BOUNDS.end.x - MARGIN
	var top := BOUNDS.position.y + MARGIN * 0.6
	var bottom := BOUNDS.end.y - 6.0
	var points: Array[Vector2] = []
	var start := Vector2(_rng.randf_range(-20.0, 20.0), bottom)
	points.append(start + Vector2(0, 8))  # Behind the entrance, for the curve's ends.
	points.append(start)
	var side := -1.0 if _rng.randf() < 0.5 else 1.0
	var row_gap := (bottom - top) / (ROWS + 0.6)
	var last := start
	for r in ROWS:
		var z := bottom - row_gap * (r + 0.7)
		var far := Vector2(side * _rng.randf_range(hi * 0.45, hi), z + _rng.randf_range(-6.0, 6.0))
		# Two wiggle points on the way, pushed off the straight line.
		for k in [0.33, 0.67]:
			points.append(last.lerp(far, k) + Vector2(_rng.randf_range(-6.0, 6.0), _rng.randf_range(-9.0, 9.0)))
		# The row's end turns back in a wide U (in low, round the outer edge, out
		# high up the screen): one turning point folded the path back on itself
		# and the character got stuck in the fold.
		var half := minf(row_gap * 0.18, 5.0)
		far.x = clampf(far.x, lo + 3.0, hi - 3.0)  # Room for the U's outer edge.
		points.append(far + Vector2(0, half))
		points.append(far + Vector2(side * 3.0, 0))
		points.append(far - Vector2(0, half))
		last = far - Vector2(0, half)
		side = -side
	var exit := Vector2(_rng.randf_range(-25.0, 25.0), top)
	points.append((last + exit) * 0.5 + Vector2(_rng.randf_range(-8.0, 8.0), 0))
	points.append(exit)
	points.append(exit + Vector2(0, -8))
	for i in points.size():
		points[i].x = clampf(points[i].x, lo, hi)

	# Catmull-Rom through the points (fine), then even 1 m steps.
	var fine := PackedVector2Array()
	for i in range(1, points.size() - 2):
		var p0 := points[i - 1]
		var p1 := points[i]
		var p2 := points[i + 1]
		var p3 := points[i + 2]
		for k in 40:
			var t := k / 40.0
			var t2 := t * t
			var t3 := t2 * t
			fine.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3))
	fine.append(points[points.size() - 2])
	path.clear()
	path.append(fine[0])
	var need := STEP  # Metres to the next sample.
	for i in range(1, fine.size()):
		var a := fine[i - 1]
		var b := fine[i]
		var seg := a.distance_to(b)
		var at := 0.0
		while seg - at >= need:
			at += need
			path.append(a.lerp(b, at / seg))
			need = STEP
		need -= seg - at
	length = (path.size() - 1) * STEP


## Distance to the path per metre cell, stamped from every 2nd path point.
func _make_map() -> void:
	var w := int(BOUNDS.size.x)
	var h := int(BOUNDS.size.y)
	_dist.resize(w * h)
	_dist.fill(MAP_MAX)
	var r := int(MAP_MAX) + 1
	for i in range(0, path.size(), 2):
		var p := path[i] - BOUNDS.position
		var cx := int(p.x)
		var cy := int(p.y)
		for y in range(maxi(cy - r, 0), mini(cy + r + 1, h)):
			for x in range(maxi(cx - r, 0), mini(cx + r + 1, w)):
				var d := Vector2(x + 0.5, y + 0.5).distance_to(p)
				var k := y * w + x
				if d < _dist[k]:
					_dist[k] = d
	var bytes := PackedByteArray()
	bytes.resize(w * h)
	for k in w * h:
		bytes[k] = int(clampf(_dist[k] / MAP_MAX, 0.0, 1.0) * 255.0)
	map = Image.create_from_data(w, h, false, Image.FORMAT_L8, bytes)


## A pack every 14–24 m along the path: a third right on it, the rest 4–15 m
## off to a side; now and then an ambush lurking 17–24 m out that charges in
## from further away. 2–5 monsters each.
func _place_packs(brute_chance: float) -> void:
	var s := 22.0  # A short quiet walk from the entrance first.
	while s < length - 10.0:
		var at := point_at(s)
		var d := dir_at(s)
		var across := Vector2(-d.y, d.x) * (-1.0 if _rng.randf() < 0.5 else 1.0)
		var roll := _rng.randf()
		var ambush := roll < 0.15
		var out := _rng.randf_range(17.0, 24.0) if ambush else (_rng.randf_range(0.0, 3.0) if roll < 0.45 else _rng.randf_range(4.0, 15.0))
		var pos := _inside(at + across * out)
		var count := _rng.randi_range(2, 5)
		var members: Array = []
		var dead: Array = []
		for i in count:
			var kind := Enemy.Kind.BRUTE if _rng.randf() < brute_chance else Enemy.Kind.CRAWLER
			var a := _rng.randf() * TAU
			members.append({"kind": kind, "off": Vector2(cos(a), sin(a)) * _rng.randf_range(0.6, 2.2) * (1.0 if i > 0 else 0.0)})
			dead.append(false)
		packs.append({"pos": pos, "members": members, "dead": dead, "ambush": ambush, "cleared": false, "nodes": []})
		s += _rng.randf_range(14.0, 24.0) * PACK_GAP  # Jacob: 25% more monsters.


## A handful of big landmarks off the path (mostly giant skeletons; the sunken
## building is one of the few hints of the old world).
func _place_landmarks() -> void:
	var tries := 0
	while landmarks.size() < 10 and tries < 200:
		tries += 1
		var p := Vector2(_rng.randf_range(BOUNDS.position.x, BOUNDS.end.x), _rng.randf_range(BOUNDS.position.y, BOUNDS.end.y))
		if path_distance(p) < 11.0:
			continue
		var crowded := false
		for l in landmarks:
			if (l.pos as Vector2).distance_to(p) < 30.0:
				crowded = true
		if crowded:
			continue
		landmarks.append({"pos": p, "kind": 1 if _rng.randf() < 0.2 else 0,
				"side": -1.0 if _rng.randf() < 0.5 else 1.0, "rot": _rng.randf() * TAU, "seed": _rng.randi()})


## Test torches every 30–50 m along the path, 3–4.5 m to one side or the other.
func _place_torches() -> void:
	var s := 20.0
	while s < length - 10.0:
		var dir := dir_at(s)
		var side := -1.0 if _rng.randf() < 0.5 else 1.0
		var p := point_at(s) + Vector2(-dir.y, dir.x) * side * _rng.randf_range(3.0, 4.5)
		torches.append({"pos": p, "seed": _rng.randi()})
		s += _rng.randf_range(30.0, 50.0)


func _inside(p: Vector2) -> Vector2:
	return Vector2(clampf(p.x, BOUNDS.position.x + 4.0, BOUNDS.end.x - 4.0), clampf(p.y, BOUNDS.position.y + 4.0, BOUNDS.end.y - 4.0))
