class_name ArmLayout
extends RefCounted
## An arm of the body passive tree, made by hand like the head (HeadLayout;
## its shape helpers are shared). One layout, mirrored on both arms. The
## highway runs down the middle of the arm from the shoulder to the wrist;
## clusters hang off it on both sides, shaped like what they are (PoE 2), in
## the spirit of the classes (design doc):
## - upper arm, STR (Jacob: two-handers, shields, force field, life): the
##   shoulder joint, deltoid, biceps, a two-handed sword, a two-handed axe, a
##   two-hander grip, a shield, and a force field shell;
## - the elbow: armour (Jacob: it's hard), a plated ring with a spike;
## - forearm and wrist, DEX (the Predator: Ashwalker fire, Flayer dual
##   wielding, Spinehunter bow): the tendons (attack speed, Jacob), twin
##   daggers, an ash flame, a bow, flaying hooks, and a bracelet round the wrist.
## Placed in arm space: `s` body units down the arm's axis from the shoulder,
## `u` body units across it (positive outward). Stats are placeholder text.

const STR := PassiveTree.Attribute.STRENGTH
const DEX := PassiveTree.Attribute.DEXTERITY
const HIGHWAY_SPACING := 16.0
const ELBOW_S := 106.0
const BONE := Color(0.88, 0.8, 0.64)

## Every cluster kind: [name, art icon, tint, small node stat, big node name,
## big node stat, icon] (as HeadLayout.INFO).
const INFO := {
	&"shoulder": ["Shoulder Joint", &"shoulder-armor", BONE, "+6% armour",
			"Ball and Socket", "+20% armour; +5% block chance", &"armor-vest"],
	&"deltoid": ["Deltoid", &"muscle-up", Color(0.92, 0.4, 0.38), "+4% maximum life",
			"Brawn", "+12% maximum life; +10% stun threshold", &"heart-organ"],
	&"shield": ["Shield", &"checked-shield", Color(0.7, 0.78, 0.85), "+3% block chance",
			"Bulwark", "+10% block chance; +4 force field regenerated per second while you have a shield", &"checked-shield"],
	&"biceps": ["Biceps", &"biceps", Color(0.95, 0.45, 0.35), "+5% melee damage",
			"Flex", "+25% melee damage", &"fist"],
	&"grip": ["Two-Hander", &"strong", Color(0.85, 0.6, 0.4), "+5% two-handed weapon damage",
			"Iron Grip", "+20% two-handed damage; +10% stun chance", &"flat-hammer"],
	&"greatsword": ["Greatsword", &"broadsword", Color(0.8, 0.84, 0.92), "+5% two-handed sword damage",
			"Cleaving Edge", "Two-handed sword hits cleave 30% wider", &"broadsword"],
	&"greataxe": ["Greataxe", &"battle-axe", Color(0.9, 0.5, 0.3), "+5% two-handed axe damage",
			"Hew", "Two-handed axe hits make enemies bleed", &"battle-axe"],
	&"elbow": ["Elbow", &"elbow-pad", BONE, "+8% armour",
			"Hard Joint", "+25% armour", &"spiked-armor"],
	&"tendons": ["Tendons", &"stopwatch", Color(0.95, 0.8, 0.55), "+3% attack speed",
			"Snap", "+10% attack speed", &"sprint"],
	&"daggers": ["Twin Daggers", &"daggers", Color(0.65, 0.9, 0.55), "+4% damage while dual wielding",
			"Flurry", "+12% attack speed while dual wielding", &"plain-dagger"],
	&"flame": ["Ash Flame", &"fire-bowl", Color(1.0, 0.55, 0.2), "+4% fire damage",
			"Ashwalker's Brand", "Your hits ignite enemies", &"fire-ray"],
	&"bow": ["Bow", &"pocket-bow", Color(0.75, 0.9, 0.5), "+4% bow damage",
			"Spine Volley", "Bows fire one more arrow", &"striking-arrows"],
	&"hooks": ["Flaying Hooks", &"meat-hook", Color(0.85, 0.2, 0.2), "+5% bleed damage",
			"Skin Hook", "Bleeding enemies take 15% more damage", &"bleeding-wound"],
	&"wrist": ["Wrist", &"fist", Color(0.9, 0.85, 0.6), "+4% accuracy",
			"Quick Wrist", "+20% critical strike chance", &"claw-slashes"],
}

## The arm's axis for this build (`side` applied), from PassiveTree.ARM_AXIS.
static var _axis: Array[Vector2] = []
static var _side := 1.0


## Builds one arm (`side` -1 left, 1 right) from the end of the subclavian
## artery `shoulder` (a node id). Returns the wrist node id.
static func build(tree: PassiveTree, side: float, shoulder: int) -> int:
	_side = side
	_axis.clear()
	for p in PassiveTree.ARM_AXIS:
		_axis.append(Vector2(absf(p.x) * side, p.y))
	HeadLayout.region = "arm"
	# The highway down the middle: STR to the elbow, DEX on to the wrist.
	var upper := tree._artery(shoulder, [_at(30, 0), _at(60, 0), _at(88, 0), _at(ELBOW_S, 0)],
			HIGHWAY_SPACING, STR, "arm", 1.0)
	var lower := tree._artery(upper[-1], [_at(130, 0), _at(152, 0), _at(174, 0)], HIGHWAY_SPACING, DEX, "arm", 0.9)
	var highway: Array[int] = []
	highway.append_array(upper)
	highway.append_array(lower)
	for id in highway:
		if tree.nodes[id].stat == "":
			tree.nodes[id].stat = "+10 Strength" if tree.nodes[id].attribute == STR else "+10 Dexterity"

	HeadLayout.attribute = STR
	_joint(tree, 12, 8, highway)
	HeadLayout._hexagon(tree, &"force_field", _at(17, -8), 2.4, side, highway)
	_fan(tree, 31, 8.5, highway)
	_shield(tree, 37, -8, highway)
	_biceps(tree, 53, 7.5, highway)
	_grip(tree, 60, -7.5, highway)
	_greatsword(tree, 79, 7.2, highway)
	_greataxe(tree, 84, -7.0, highway)
	_elbow(tree, ELBOW_S, 5.5, highway)
	HeadLayout.attribute = DEX
	_tendons(tree, 116, -5.2, highway)
	_daggers(tree, 120, 5.6, highway)
	_flame(tree, 137, 5.6, highway)
	_hooks(tree, 153, 4.4, highway)
	_bow(tree, 151, -4.6, highway)
	_bracelet(tree, 167, highway)
	HeadLayout.attribute = HeadLayout.INT
	HeadLayout.region = "head"
	return lower[-1]


## A point in arm space: `s` body units down the axis from the shoulder, `u`
## across it (positive outward, away from the body).
static func _at(s: float, u: float) -> Vector2:
	var walked := 0.0
	for i in range(1, _axis.size()):
		var a := _axis[i - 1]
		var b := _axis[i]
		var length := a.distance_to(b)
		if s <= walked + length or i == _axis.size() - 1:
			var t := (s - walked) / length
			return a.lerp(b, t) + _out(i) * u
		walked += length
	return _axis[-1]


## Down the arm (unit) at `s`.
static func _down(s: float) -> Vector2:
	return (_at(s + 0.5, 0) - _at(s - 0.5, 0)).normalized()


## Outward (unit) along axis segment `i`.
static func _out(i: int) -> Vector2:
	var down := (_axis[i] - _axis[i - 1]).normalized()
	var n := Vector2(down.y, -down.x)
	return n if signf(n.x) == _side else -n


## A point near arm space (s, u) offset by (a, d): `a` across, `d` down, both
## body units, with `a` positive away from the highway (so shapes mirror to
## whichever side of the highway they hang on).
static func _p(s: float, u: float, a: float, d: float) -> Vector2:
	var away := signf(u) if u != 0.0 else 1.0
	return _at(s + d, u + a * away)


## Ties the cluster node of `ids` closest to the highway into it.
static func _enter(tree: PassiveTree, ids: Array, highway: Array) -> void:
	HeadLayout._enter_best(tree, ids, highway)


## Ties `ids` in order.
static func _chain(tree: PassiveTree, ids: Array, bend: float = 0.0) -> void:
	for i in range(1, ids.size()):
		HeadLayout._tie(tree, ids[i - 1], ids[i], bend)


## Nodes at offsets [a, d] (see `_p`) round (s, u); `big` is the index of the big node (-1 none).
static func _nodes(tree: PassiveTree, c: int, s: float, u: float, offsets: Array, big: int = -1) -> Array[int]:
	var ids: Array[int] = []
	for k in offsets.size():
		ids.append(HeadLayout._node(tree, c, _p(s, u, offsets[k][0], offsets[k][1]), 2 if k == big else 0))
	return ids


## Shoulder joint (ball and socket): a ring round the big node (the ball) with
## the socket's arc cupping it from above.
static func _joint(tree: PassiveTree, s: float, u: float, highway: Array) -> void:
	var c := HeadLayout._cluster(tree, &"shoulder", _at(s, u), 5.0, _side)
	var ring: Array[int] = []
	for i in 6:
		var a := Vector2.from_angle(TAU * i / 6.0) * 2.6
		ring.append(HeadLayout._node(tree, c, _p(s, u, a.x, a.y)))
	for i in 6:
		HeadLayout._tie(tree, ring[i], ring[(i + 1) % 6], 0.3)
	var ball := HeadLayout._node(tree, c, _at(s, u), 2)
	HeadLayout._tie(tree, ring[1], ball)
	var socket := _nodes(tree, c, s, u, [[-3.6, -2.2], [-1.4, -4.2], [1.4, -4.2], [3.6, -2.2]])
	_chain(tree, socket, 0.6)
	HeadLayout._tie(tree, socket[1], ring[4])
	HeadLayout._tie(tree, socket[2], ring[5])
	_enter(tree, socket + ring, highway)


## Deltoid: muscle fibres from an arc at the top converging down to the big
## node (its insertion), a V.
static func _fan(tree: PassiveTree, s: float, u: float, highway: Array) -> void:
	var c := HeadLayout._cluster(tree, &"deltoid", _at(s, u), 5.5, _side)
	var end := HeadLayout._node(tree, c, _p(s, u, 0, 5.5), 2)
	var tops: Array[int] = []
	for a in [-3.6, -1.2, 1.2, 3.6]:
		var top := HeadLayout._node(tree, c, _p(s, u, a, -4.0 + absf(a) * 0.35))
		var mid := HeadLayout._node(tree, c, _p(s, u, a * 0.5, 1.0))
		HeadLayout._tie(tree, top, mid)
		HeadLayout._tie(tree, mid, end)
		tops.append(top)
	_chain(tree, tops, 0.5)
	_enter(tree, tops, highway)


## Shield: a heater shield's outline round its boss (the big node), tied in at the point.
static func _shield(tree: PassiveTree, s: float, u: float, highway: Array) -> void:
	var c := HeadLayout._cluster(tree, &"shield", _at(s, u), 5.0, _side)
	var rim := _nodes(tree, c, s, u, [[-3.0, -3.4], [0.0, -3.8], [3.0, -3.4], [3.1, 0.2], [1.8, 2.8],
			[0.0, 4.4], [-1.8, 2.8], [-3.1, 0.2]])
	for i in rim.size():
		HeadLayout._tie(tree, rim[i], rim[(i + 1) % rim.size()])
	HeadLayout._tie(tree, rim[5], HeadLayout._node(tree, c, _p(s, u, 0, -0.2), 2))
	_enter(tree, rim, highway)


## Biceps: two heads from the top merging into the muscle belly (a diamond),
## then the tendon down to the big node. Both heads tie into the highway.
static func _biceps(tree: PassiveTree, s: float, u: float, highway: Array) -> void:
	var c := HeadLayout._cluster(tree, &"biceps", _at(s, u), 6.0, _side)
	var heads := _nodes(tree, c, s, u, [[-1.8, -7.0], [-1.5, -4.6], [1.8, -7.0], [1.5, -4.6]])
	var belly := _nodes(tree, c, s, u, [[0.0, -2.4], [-2.2, -0.2], [2.2, -0.2], [0.0, 2.0]])
	var tendon := HeadLayout._node(tree, c, _p(s, u, 0, 4.2))
	var end := HeadLayout._node(tree, c, _p(s, u, 0, 6.4), 2)
	HeadLayout._tie(tree, heads[0], heads[1], 0.3)
	HeadLayout._tie(tree, heads[2], heads[3], -0.3)
	HeadLayout._tie(tree, heads[1], belly[0])
	HeadLayout._tie(tree, heads[3], belly[0])
	_chain(tree, [belly[0], belly[1], belly[3], belly[2], belly[0]])
	_chain(tree, [belly[3], tendon, end])
	HeadLayout._enter(tree, heads[0], highway)
	HeadLayout._enter(tree, heads[2], highway)


## Two-hander grip: a haft with two hands round it (rungs across), the big
## node at the end of the haft.
static func _grip(tree: PassiveTree, s: float, u: float, highway: Array) -> void:
	var c := HeadLayout._cluster(tree, &"grip", _at(s, u), 5.0, _side)
	var haft := _nodes(tree, c, s, u, [[0, -4.5], [0, -2.2], [0, 0.0], [0, 2.2], [0, 4.6]], 4)
	_chain(tree, haft)
	for k in [1, 3]:
		var hand := _nodes(tree, c, s, u, [[-1.6, haft_d(k)], [1.6, haft_d(k)]])
		HeadLayout._tie(tree, hand[0], haft[k])
		HeadLayout._tie(tree, haft[k], hand[1])
	_enter(tree, [haft[0]], highway)


static func haft_d(k: int) -> float:
	return [-4.5, -2.2, 0.0, 2.2, 4.6][k]


## Two-handed sword: pommel and grip at the top, a wide crossguard, a blade of
## two edges narrowing to the tip (the big node) down the arm.
static func _greatsword(tree: PassiveTree, s: float, u: float, highway: Array) -> void:
	var c := HeadLayout._cluster(tree, &"greatsword", _at(s, u), 7.5, _side)
	var hilt := _nodes(tree, c, s, u, [[0, -10.0], [0, -8.2], [0, -6.4]])  # Pommel, grip, guard.
	var guard := _nodes(tree, c, s, u, [[-3.0, -6.4], [3.0, -6.4]])
	var left := _nodes(tree, c, s, u, [[-0.9, -4.2], [-0.9, -0.6], [-0.9, 3.0]])
	var right := _nodes(tree, c, s, u, [[0.9, -4.2], [0.9, -0.6], [0.9, 3.0]])
	var tip := HeadLayout._node(tree, c, _p(s, u, 0, 6.8), 2)
	_chain(tree, hilt)
	HeadLayout._tie(tree, guard[0], hilt[2])
	HeadLayout._tie(tree, hilt[2], guard[1])
	_chain(tree, [hilt[2]] + left + [tip])
	_chain(tree, [hilt[2]] + right + [tip])
	_enter(tree, [hilt[0], guard[0]], highway)


## Two-handed axe: a long haft, the head at the top: a crescent blade (its
## middle the big node) bearded back onto the haft.
static func _greataxe(tree: PassiveTree, s: float, u: float, highway: Array) -> void:
	var c := HeadLayout._cluster(tree, &"greataxe", _at(s, u - 1.0), 7.0, _side)
	var haft := _nodes(tree, c, s, u, [[0, -8.5], [0, -6.0], [0, -3.4], [0, -0.8], [0, 1.8], [0, 4.4], [0, 7.0]])
	_chain(tree, haft)
	var head: Array[int] = []
	for deg in [-70.0, -35.0, 0.0, 35.0, 70.0]:
		var dir := Vector2.from_angle(deg_to_rad(deg))
		head.append(HeadLayout._node(tree, c, _p(s, u, 1.2 + dir.x * 2.8, -6.8 + dir.y * 2.8), 2 if deg == 0.0 else 0))
	_chain(tree, head, -0.4)
	HeadLayout._tie(tree, haft[0], head[0])
	HeadLayout._tie(tree, haft[2], head[4])
	_enter(tree, haft, highway)


## Elbow (Jacob: hard, armour): a ring of plates with a spike jutting out (the big node).
static func _elbow(tree: PassiveTree, s: float, u: float, highway: Array) -> void:
	var c := HeadLayout._cluster(tree, &"elbow", _at(s, u), 4.5, _side)
	var ring: Array[int] = []
	for i in 7:
		var a := Vector2.from_angle(PI + TAU * i / 7.0) * 2.6
		ring.append(HeadLayout._node(tree, c, _p(s, u, a.x, a.y)))
	for i in 7:
		HeadLayout._tie(tree, ring[i], ring[(i + 1) % 7])
	var spike := HeadLayout._node(tree, c, _p(s, u, 5.0, 0.0), 2)
	HeadLayout._tie(tree, HeadLayout._nearest(tree, ring, tree.nodes[spike].pos), spike)
	_enter(tree, ring, highway)


## Forearm tendons (Jacob: attack speed): three long strands side by side
## with rungs between them, gathering at the big node at the bottom.
static func _tendons(tree: PassiveTree, s: float, u: float, highway: Array) -> void:
	var c := HeadLayout._cluster(tree, &"tendons", _at(s + 9, u), 8.0, _side)
	var strands: Array = []
	for a in [-1.5, 0.0, 1.5]:
		var strand := _nodes(tree, c, s, u, [[a, 0.0], [a, 4.0], [a, 8.0], [a, 12.0], [a, 16.0]])
		_chain(tree, strand)
		strands.append(strand)
	for row in [1, 3]:
		HeadLayout._tie(tree, strands[0][row], strands[1][row])
		HeadLayout._tie(tree, strands[1][row], strands[2][row])
	var end := HeadLayout._node(tree, c, _p(s, u, 0, 19.5), 2)
	for strand in strands:
		HeadLayout._tie(tree, strand[-1], end)
	HeadLayout._enter(tree, strands[1][0], highway)


## Twin daggers (Flayer): two short blades crossed, hilts up; each blade's tip
## a big node.
static func _daggers(tree: PassiveTree, s: float, u: float, highway: Array) -> void:
	var c := HeadLayout._cluster(tree, &"daggers", _at(s, u), 5.0, _side)
	var cross := HeadLayout._node(tree, c, _at(s, u))
	var pommels: Array[int] = []
	for a in [-1.0, 1.0]:
		var top := Vector2(-3.2 * a, -3.6)
		var dir := -top.normalized()
		var side := Vector2(-dir.y, dir.x) * 1.0
		var g := top * 0.55
		var ids := _nodes(tree, c, s, u, [[top.x, top.y], [g.x, g.y], [g.x + side.x, g.y + side.y],
				[g.x - side.x, g.y - side.y], [-top.x * 0.55, -top.y * 0.55], [-top.x, -top.y]], 5)
		_chain(tree, [ids[0], ids[1], cross, ids[4], ids[5]])
		HeadLayout._tie(tree, ids[2], ids[1])
		HeadLayout._tie(tree, ids[1], ids[3])
		pommels.append(ids[0])
	_enter(tree, pommels, highway)


## Ash flame (Ashwalker): a flame's outline, round at the bottom, three
## tongues licking up the arm, the tallest the big node; an ember inside.
static func _flame(tree: PassiveTree, s: float, u: float, highway: Array) -> void:
	var c := HeadLayout._cluster(tree, &"flame", _at(s, u), 5.5, _side)
	var rim := _nodes(tree, c, s, u, [[0.0, 3.2], [2.2, 2.0], [2.7, -0.4], [2.0, -3.4], [0.9, -1.9], [0.0, -6.0],
			[-0.8, -2.2], [-1.8, -4.0], [-2.7, -0.4], [-2.2, 2.0]], 5)
	for i in rim.size():
		HeadLayout._tie(tree, rim[i], rim[(i + 1) % rim.size()], 0.15)
	HeadLayout._tie(tree, rim[0], HeadLayout._node(tree, c, _p(s, u, 0, 0.4)))
	_enter(tree, rim, highway)


## Bow (Spinehunter): the limbs an arc bowing away from the highway, the
## string straight behind, an arrow from the nock out past the grip (its head
## the big node).
static func _bow(tree: PassiveTree, s: float, u: float, highway: Array) -> void:
	var c := HeadLayout._cluster(tree, &"bow", _at(s, u), 5.5, _side)
	var limbs: Array[int] = []
	for k in 5:
		var t := lerpf(-1.0, 1.0, k / 4.0)
		limbs.append(HeadLayout._node(tree, c, _p(s, u, 2.6 * (1.0 - t * t), t * 4.8)))
	_chain(tree, limbs, 0.0)
	var nock := HeadLayout._node(tree, c, _p(s, u, -0.6, 0))
	var shaft := HeadLayout._node(tree, c, _p(s, u, 1.0, 0))
	var head := HeadLayout._node(tree, c, _p(s, u, 4.4, 0), 2)
	HeadLayout._tie(tree, limbs[0], nock)
	HeadLayout._tie(tree, nock, limbs[4])
	_chain(tree, [nock, shaft, limbs[2], head])
	_enter(tree, [nock], highway)


## Flaying hooks (bleed): two hooks hanging from a bar, curling up at the
## bottom (away from the highway) into barbed points (big nodes).
static func _hooks(tree: PassiveTree, s: float, u: float, highway: Array) -> void:
	var c := HeadLayout._cluster(tree, &"hooks", _at(s, u), 5.0, _side)
	var bar := _nodes(tree, c, s, u, [[-1.3, -4.2], [0.0, -4.6], [1.3, -4.2]])
	_chain(tree, bar)
	for k in [0, 2]:
		var a: float = [-1.3, 0.0, 1.3][k]
		var curl := 1.0  # Both curl away from the highway.
		var ids := _nodes(tree, c, s, u, [[a, -1.8], [a, 0.6], [a + 0.5 * curl, 2.4], [a + 1.6 * curl, 2.8],
				[a + 2.2 * curl, 1.4]], 4)
		_chain(tree, [bar[k]] + ids, 0.2 * curl)
	_enter(tree, bar, highway)


## The wrist: a bracelet round it (across the whole wrist, the highway passing
## through), a gem on its outer side (the big node).
static func _bracelet(tree: PassiveTree, s: float, highway: Array) -> void:
	var c := HeadLayout._cluster(tree, &"wrist", _at(s, 0), 6.5, _side)
	var ring: Array[int] = []
	for i in 8:
		var a := Vector2.from_angle(TAU * (i + 0.5) / 8.0)
		ring.append(HeadLayout._node(tree, c, _at(s + a.y * 2.2, a.x * 6.0)))
	for i in 8:
		HeadLayout._tie(tree, ring[i], ring[(i + 1) % 8])
	HeadLayout._tie(tree, HeadLayout._nearest(tree, ring, _at(s, 6.0)), HeadLayout._node(tree, c, _at(s, 8.2), 2))
	_enter(tree, ring, highway)
