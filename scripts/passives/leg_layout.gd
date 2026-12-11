class_name LegLayout
extends RefCounted
## A leg of the body passive tree, made by hand like the arm (HeadLayout's
## helpers are shared). One layout, mirrored on both legs. DEX, defensive and
## movement-based (Jacob OK, 2026-12-08). The artery runs down the inner thigh,
## behind the knee and down the shin; clusters hang off both sides:
## - thigh, outer: the hip joint (dodge) with the femur running down from it
##   (evasion), the quadriceps (four bands into the kneecap; damage after
##   moving); inner: the adductors (a fan from the groin; dodge) and the
##   hamstrings (two strands; attack speed after a dodge);
## - the kneecap: armour and stun threshold;
## - lower leg, outer: a snare (traps, slows) and a trail of burning
##   footprints (Ashwalker); inner: the calf (movement speed) and the shin bone
##   (evasion).
## In leg space: `s` body units down the leg's axis from the hip, `u` across
## (positive outward). Stats are placeholder text.

const DEX := PassiveTree.Attribute.DEXTERITY
const BONE := Color(0.88, 0.8, 0.64)
const HIGHWAY_SPACING := 14.0

## Every cluster kind: [name, art icon, tint, small node stat, big node name,
## big node stat, icon] (as HeadLayout.INFO).
const INFO := {
	&"hip_joint": ["Hip Joint", &"dodging", BONE, "+2% chance to dodge hits",
			"Swivel", "+6% chance to dodge hits", &"leapfrog"],
	&"femur": ["Femur", &"broken-bone", BONE, "+5% evasion",
			"Thighbone", "+20% evasion", &"bone-gnawer"],
	&"quads": ["Quadriceps", &"leg", Color(0.92, 0.45, 0.38), "+4% damage for 4 seconds after moving",
			"Pounce", "+20% damage for 4 seconds after moving", &"muscle-fat"],
	&"adductors": ["Adductors", &"kneeling", Color(0.75, 0.88, 0.55), "+2% chance to dodge hits",
			"Low Stance", "+5% chance to dodge hits; +10% evasion", &"high-kick"],
	&"hamstrings": ["Hamstrings", &"sprint", Color(0.95, 0.75, 0.5), "+3% attack speed after you dodge",
			"Recoil", "+12% attack speed for 3 seconds after you dodge", &"stopwatch"],
	&"kneecap": ["Kneecap", &"knee-pad", BONE, "+6% armour",
			"Iron Knee", "+20% armour; +15% stun threshold", &"leg-armor"],
	&"calf": ["Calf", &"leapfrog", Color(0.85, 0.55, 0.45), "+2% movement speed",
			"Bounding", "+8% movement speed", &"sprint"],
	&"snare": ["Snare", &"wolf-trap", Color(0.75, 0.7, 0.55), "+5% trap damage",
			"Noose", "Your traps slow enemies by 30%", &"lasso"],
	&"ash_trail": ["Ash Trail", &"fire-dash", Color(1.0, 0.55, 0.2), "+4% fire damage",
			"Burning Steps", "You leave burning ground where you walk", &"burning-embers"],
	&"tibia": ["Shin Bone", &"bone-knife", BONE, "+5% evasion",
			"Shinguard", "+15% evasion; +5% armour", &"crossed-bones"],
}

static var _axis: Array[Vector2] = []
static var _side := 1.0


## Builds one leg (`side` -1 left, 1 right) from the end of the iliac artery
## `groin` (a node id). Returns the artery's last node (at the ankle), where
## the foot starts.
static func build(tree: PassiveTree, side: float, groin: int) -> int:
	_side = side
	_axis.clear()
	for p in PassiveTree.LEG_AXIS:
		_axis.append(Vector2(absf(p.x) * side, p.y))
	HeadLayout.region = "leg"
	HeadLayout.attribute = DEX
	var highway := tree._artery(groin, [_at(18, -3), _at(60, -4), _at(105, -4), _at(128, -8), _at(145, -3),
			_at(180, -1.5), _at(215, -1.5), Vector2(side * 34, 258)], HIGHWAY_SPACING, DEX, "leg", 1.1)
	for id in highway:
		if tree.nodes[id].stat == "":
			tree.nodes[id].stat = "+10 Dexterity"
	_hip_and_femur(tree, highway)
	var quad_end := _quads(tree, highway)
	_adductors(tree, highway)
	_hamstrings(tree, highway)
	_kneecap(tree, quad_end, highway)
	_snare(tree, highway)
	_calf(tree, highway)
	_ash_trail(tree, highway)
	_tibia(tree, highway)
	HeadLayout.attribute = HeadLayout.INT
	HeadLayout.region = "head"
	return highway[-1]


## A point in leg space: `s` down the axis from the hip, `u` across it (positive outward).
static func _at(s: float, u: float) -> Vector2:
	var walked := 0.0
	for i in range(1, _axis.size()):
		var a := _axis[i - 1]
		var b := _axis[i]
		var length := a.distance_to(b)
		if s <= walked + length or i == _axis.size() - 1:
			return a.lerp(b, (s - walked) / length) + _out(i) * u
		walked += length
	return _axis[-1]


## Outward (unit) along axis segment `i`.
static func _out(i: int) -> Vector2:
	var down := (_axis[i] - _axis[i - 1]).normalized()
	var n := Vector2(down.y, -down.x)
	return n if signf(n.x) == _side else -n


static func _cluster(tree: PassiveTree, kind: StringName, s: float, u: float, radius: float) -> int:
	return HeadLayout._cluster(tree, kind, _at(s, u), radius, _side)


## Nodes at leg-space points [[s, u], ...]; `big` is the index of the big node (-1 none).
static func _ns(tree: PassiveTree, c: int, points: Array, big := -1) -> Array[int]:
	var ids: Array[int] = []
	for k in points.size():
		ids.append(HeadLayout._node(tree, c, _at(points[k][0], points[k][1]), 2 if k == big else 0))
	return ids


static func _chain(tree: PassiveTree, ids: Array, bend := 0.0) -> void:
	for k in range(1, ids.size()):
		HeadLayout._tie(tree, ids[k - 1], ids[k], bend)


static func _ring(tree: PassiveTree, c: int, s: float, u: float, r: float, count: int, start_deg := 0.0) -> Array[int]:
	var points: Array = []
	for k in count:
		var a := Vector2.from_angle(deg_to_rad(start_deg) + TAU * k / count) * r
		points.append([s + a.y, u + a.x])
	var ids := _ns(tree, c, points)
	for k in count:
		HeadLayout._tie(tree, ids[k], ids[(k + 1) % count], r * 0.15)
	return ids


## The hip joint (ball and socket, the socket's arc over it) and the femur
## hanging from the ball down the outer thigh to its knobbed end (the big node).
static func _hip_and_femur(tree: PassiveTree, highway: Array) -> void:
	var c := _cluster(tree, &"hip_joint", 14, 11, 4.5)
	var ball := _ring(tree, c, 14, 11, 3.0, 6, 30.0)
	HeadLayout._tie(tree, ball[3], HeadLayout._node(tree, c, _at(14, 11), 2))
	var socket := _ns(tree, c, [[11.0, 6.6], [8.6, 9.0], [8.0, 12.2], [9.4, 15.2]])
	_chain(tree, socket, 0.5)
	HeadLayout._tie(tree, socket[0], HeadLayout._nearest(tree, ball, _at(11.5, 8.5)))
	HeadLayout._enter_best(tree, ball + socket, highway)

	c = _cluster(tree, &"femur", 62, 15, 6.0)
	var shaft: Array[int] = []
	var count := 20
	for k in count:
		var t := k / float(count - 1)
		shaft.append(HeadLayout._node(tree, c, _at(lerpf(21.5, 97.0, t), lerpf(15.0, 14.0, t))))
	_chain(tree, shaft)
	HeadLayout._tie(tree, HeadLayout._nearest(tree, ball, _at(17, 13)), shaft[0])
	var knob := _ns(tree, c, [[101.0, 11.8], [101.0, 16.2], [104.5, 14.0]], 2)
	HeadLayout._tie(tree, shaft[-1], knob[0])
	HeadLayout._tie(tree, shaft[-1], knob[1])
	HeadLayout._tie(tree, knob[0], knob[2])
	HeadLayout._tie(tree, knob[1], knob[2])


## The quadriceps: four bands down the front of the thigh, drawing together
## into the tendon over the knee. Returns the tendon's last node.
static func _quads(tree: PassiveTree, highway: Array) -> int:
	var c := _cluster(tree, &"quads", 72, 6, 7.0)
	var bands: Array = []
	for k in 4:
		var top_u := 1.6 + k * 2.9
		var bottom_u := 3.2 + (k - 1.5) * 2.1
		var points: Array = []
		for j in 11:
			var t := j / 10.0
			points.append([lerpf(36.0, 106.0, t), lerpf(top_u, bottom_u, t) + (k - 1.5) * 1.1 * sin(PI * t)])
		var band := _ns(tree, c, points)
		_chain(tree, band)
		bands.append(band)
	for j in [3, 7]:
		for k in 3:
			HeadLayout._tie(tree, bands[k][j], bands[k + 1][j])
	var tendon := _ns(tree, c, [[111.5, 3.2], [116.5, 3.4]])
	HeadLayout._tie(tree, bands[1][10], tendon[0])
	HeadLayout._tie(tree, bands[2][10], tendon[0])
	HeadLayout._tie(tree, tendon[0], tendon[1])
	HeadLayout._enter(tree, bands[0][0], highway)
	return tendon[1]


## The adductors: a fan from the groin over the inner thigh, the bottom row
## tied across; the big node hangs below it.
static func _adductors(tree: PassiveTree, highway: Array) -> void:
	var c := _cluster(tree, &"adductors", 26, -16, 6.0)
	var apex := HeadLayout._node(tree, c, _at(7, -14))
	var bottom: Array[int] = []
	for end_u in [-9.5, -13.5, -17.5, -21.5]:
		var line: Array[int] = [apex]
		for t in [0.48, 0.74, 1.0]:
			line.append(HeadLayout._node(tree, c, _at(lerpf(7.0, 40.0, t), lerpf(-14.0, end_u, t))))
		_chain(tree, line)
		bottom.append(line[-1])
	_chain(tree, bottom, -0.4)
	var big := HeadLayout._node(tree, c, _at(45, -15.5), 2)
	HeadLayout._tie(tree, bottom[1], big)
	HeadLayout._tie(tree, bottom[2], big)
	HeadLayout._enter(tree, apex, highway)


## The hamstrings: two strands down the inner back of the thigh with rungs,
## meeting at the big node above the knee.
static func _hamstrings(tree: PassiveTree, highway: Array) -> void:
	var c := _cluster(tree, &"hamstrings", 84, -12.5, 6.0)
	var strands: Array = []
	for k in 2:
		var points: Array = []
		for j in 12:
			var t := j / 11.0
			var u := -10.0 + 1.0 * sin(PI * t) if k == 0 else lerpf(-16.0, -14.6, t) - 1.2 * sin(PI * t)
			points.append([lerpf(56.0, 108.0, t), u])
		var strand := _ns(tree, c, points)
		_chain(tree, strand)
		strands.append(strand)
	for j in [2, 5, 8]:
		HeadLayout._tie(tree, strands[0][j], strands[1][j])
	var big := HeadLayout._node(tree, c, _at(113, -12.4), 2)
	HeadLayout._tie(tree, strands[0][-1], big)
	HeadLayout._tie(tree, strands[1][-1], big)
	HeadLayout._enter(tree, strands[0][0], highway)


## The kneecap: a rounded plate round the big node, the quadriceps tendon
## coming in at the top, the patellar ligament running on below.
static func _kneecap(tree: PassiveTree, tendon: int, highway: Array) -> void:
	var c := _cluster(tree, &"kneecap", 129, 4, 4.5)
	var rim := _ns(tree, c, [[124.6, 4.0], [125.8, 6.9], [129.0, 7.9], [132.4, 6.5], [134.4, 4.0],
			[132.4, 1.5], [129.0, 0.1], [125.8, 1.1]])
	for k in rim.size():
		HeadLayout._tie(tree, rim[k], rim[(k + 1) % rim.size()], 0.3)
	HeadLayout._tie(tree, rim[6], HeadLayout._node(tree, c, _at(129, 4), 2))
	HeadLayout._tie(tree, tendon, rim[0])
	var ligament := _ns(tree, c, [[138.0, 3.8], [141.6, 3.6]])
	HeadLayout._tie(tree, rim[4], ligament[0])
	HeadLayout._tie(tree, ligament[0], ligament[1])
	HeadLayout._enter(tree, rim[6], highway)


## The snare on the outer calf: a noose (a loop) hanging from a knot (the big
## node) on a short rope.
static func _snare(tree: PassiveTree, highway: Array) -> void:
	var c := _cluster(tree, &"snare", 158, 8.5, 4.5)
	var loop := _ring(tree, c, 161, 9.0, 2.8, 7, -90.0)
	var rope := _ns(tree, c, [[150.5, 7.4], [153.8, 8.6]], 0)
	HeadLayout._tie(tree, rope[0], rope[1])
	HeadLayout._tie(tree, rope[1], loop[0])
	var tail := _ns(tree, c, [[147.6, 9.8]])
	HeadLayout._tie(tree, rope[0], tail[0])
	HeadLayout._enter_best(tree, loop, highway)


## The calf on the inner side: two heads into the muscle belly (a diamond),
## the tendon on down to the big node.
static func _calf(tree: PassiveTree, highway: Array) -> void:
	var c := _cluster(tree, &"calf", 168, -8.5, 6.0)
	var heads := _ns(tree, c, [[147.5, -6.0], [152.5, -6.4], [147.5, -11.0], [152.5, -11.2]])
	HeadLayout._tie(tree, heads[0], heads[1])
	HeadLayout._tie(tree, heads[2], heads[3])
	var belly := _ns(tree, c, [[158.0, -8.6], [163.5, -5.6], [163.5, -11.6], [169.0, -8.6]])
	HeadLayout._tie(tree, heads[1], belly[0])
	HeadLayout._tie(tree, heads[3], belly[0])
	_chain(tree, [belly[0], belly[1], belly[3], belly[2], belly[0]])
	var tendon := _ns(tree, c, [[174.5, -8.2], [180.0, -7.8], [186.0, -7.4]], 2)
	_chain(tree, [belly[3]] + tendon)
	HeadLayout._enter(tree, heads[0], highway)


## The ash trail down the outer shin: burning footprints (heel and ball)
## stepping side to side; the last one is the big node.
static func _ash_trail(tree: PassiveTree, highway: Array) -> void:
	var c := _cluster(tree, &"ash_trail", 200, 6, 5.0)
	var ids: Array[int] = []
	for k in 4:
		var s := 178.0 + k * 11.5
		var u := 4.4 if k % 2 == 0 else 7.6
		ids.append(HeadLayout._node(tree, c, _at(s, u)))
		ids.append(HeadLayout._node(tree, c, _at(s + 3.0, u), 2 if k == 3 else 0))
	_chain(tree, ids)
	HeadLayout._enter(tree, ids[0], highway)


## The shin bone on the inner side: its flat top, the shaft, the ankle knob
## at the bottom (the big node).
static func _tibia(tree: PassiveTree, highway: Array) -> void:
	var c := _cluster(tree, &"tibia", 215, -5.5, 5.0)
	var top := _ns(tree, c, [[194.0, -3.8], [194.0, -7.4]])
	var shaft: Array[int] = []
	for k in 10:
		shaft.append(HeadLayout._node(tree, c, _at(lerpf(197.5, 230.0, k / 9.0), -5.6)))
	_chain(tree, shaft)
	HeadLayout._tie(tree, top[0], shaft[0])
	HeadLayout._tie(tree, shaft[0], top[1])
	HeadLayout._tie(tree, shaft[-1], HeadLayout._node(tree, c, _at(234.0, -6.8), 2))
	HeadLayout._enter_best(tree, top, highway)
