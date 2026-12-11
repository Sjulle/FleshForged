class_name FootLayout
extends RefCounted
## A foot of the body passive tree, made by hand (HeadLayout's helpers are
## shared). One layout, mirrored on both feet. DEX, movement speed and action
## speed (Jacob). The artery runs down the top of the foot to the ball of the
## foot, where a row of nodes under the toes feeds a chain up each toe
## (PassiveTree.TOES; the big toe's tip is the big node). Round it: the ankle
## bones, the Achilles tendon down to the heel, the arch along the inner
## edge, and a trail of footprints on the outer half.
## In foot coordinates (PassiveTree.foot_local: a toward the toes, b across,
## + = outer side; a unit is 0.75 body units). Stats are placeholder text.

const DEX := PassiveTree.Attribute.DEXTERITY
const BONE := Color(0.88, 0.8, 0.64)

## Every cluster kind: [name, art icon, tint, small node stat, big node name,
## big node stat, icon] (as HeadLayout.INFO).
const INFO := {
	&"ankle": ["Ankle", &"hourglass", BONE, "+3% action speed",
			"Sure Footing", "Slows on you are 25% weaker; +5% action speed", &"sands-of-time"],
	&"achilles": ["Achilles Tendon", &"achilles-heel", Color(0.9, 0.55, 0.45), "+2% movement speed",
			"Spring Heel", "+8% movement speed", &"jump-across"],
	&"arch": ["Arch", &"run", Color(0.8, 0.9, 0.6), "+2% movement speed",
			"Coiled Arch", "+6% movement speed", &"run"],
	&"stride": ["Stride", &"footprint", Color(0.75, 0.85, 0.95), "+2% movement speed",
			"Long Stride", "+10% movement speed while no enemy is near", &"boot-stomp"],
	&"toes": ["Toes", &"clockwork", Color(0.95, 0.8, 0.55), "+2% action speed",
			"Push-off", "+8% action speed", &"fast-forward-button"],
}

static var _side := -1.0


## Builds one foot (`side` -1 left, 1 right) from the end of the leg artery.
## Returns the big toe's tip (the foot landmark).
static func build(tree: PassiveTree, side: float, ankle: int) -> int:
	_side = side
	HeadLayout.region = "foot"
	HeadLayout.attribute = DEX
	var highway := tree._artery(ankle, [_f(14, -2), _f(22, -2), _f(28, -1.5)], 6.0, DEX, "foot", 0.8)
	for id in highway:
		if tree.nodes[id].stat == "":
			tree.nodes[id].stat = "+10 Dexterity"
	_ankle(tree, highway)
	_achilles(tree, highway)
	_arch(tree, highway)
	_stride(tree, highway)
	var tip := _toes(tree, highway)
	HeadLayout.attribute = HeadLayout.INT
	HeadLayout.region = "head"
	return tip


## Foot coordinates to body units, this foot.
static func _f(a: float, b: float) -> Vector2:
	var p := PassiveTree.foot_point(Vector2(a, b))
	return Vector2(p.x * -_side, p.y)


static func _fv(q: Vector2) -> Vector2:
	return _f(q.x, q.y)


static func _chain(tree: PassiveTree, ids: Array) -> void:
	for k in range(1, ids.size()):
		HeadLayout._tie(tree, ids[k - 1], ids[k])


## The ankle bone (outer side): a ring round the big node.
static func _ankle(tree: PassiveTree, onto: Array) -> void:
	var mid := Vector2(4.5, 7.0)
	var c := HeadLayout._cluster(tree, &"ankle", _fv(mid), 3.2, _side)
	var ring: Array[int] = []
	for k in 6:
		ring.append(HeadLayout._node(tree, c, _fv(mid + Vector2.from_angle(TAU * k / 6.0) * 3.3)))
	for k in 6:
		HeadLayout._tie(tree, ring[k], ring[(k + 1) % 6], 0.3)
	HeadLayout._tie(tree, ring[3], HeadLayout._node(tree, c, _fv(mid), 2))
	HeadLayout._enter_best(tree, ring, onto)


## The Achilles tendon: a chain along the inner side back to the heel (the big node).
static func _achilles(tree: PassiveTree, onto: Array) -> void:
	var c := HeadLayout._cluster(tree, &"achilles", _f(1, -6.5), 3.6, _side)
	var ids: Array[int] = []
	for q in [Vector2(9.0, -8.6), Vector2(5.6, -8.4), Vector2(2.2, -8.0), Vector2(-1.2, -7.0), Vector2(-4.2, -5.0)]:
		ids.append(HeadLayout._node(tree, c, _fv(q)))
	ids.append(HeadLayout._node(tree, c, _f(-5.8, -1.8), 2))
	_chain(tree, ids)
	HeadLayout._enter(tree, ids[0], onto)


## The arch along the inner edge: a curve bowing in toward the middle of the
## foot, its peak the big node.
static func _arch(tree: PassiveTree, onto: Array) -> void:
	var c := HeadLayout._cluster(tree, &"arch", _f(21, -8.5), 3.8, _side)
	var ids: Array[int] = []
	var count := 7
	for k in count:
		var t := k / float(count - 1)
		var a := lerpf(13.0, 31.0, t)
		var b := -8.6 - 2.4 * t + 2.4 * sin(PI * t)
		ids.append(HeadLayout._node(tree, c, _f(a, b), 2 if k == 3 else 0))
	_chain(tree, ids)
	HeadLayout._enter(tree, ids[0], onto)


## Footprints on the outer half: three prints (heel and ball) stepping toward
## the toes, side to side; the last ball is the big node.
static func _stride(tree: PassiveTree, onto: Array) -> void:
	var c := HeadLayout._cluster(tree, &"stride", _f(19, 6), 3.8, _side)
	var ids: Array[int] = []
	for k in 3:
		var a := 11.0 + k * 6.5
		var b := 4.2 if k % 2 == 0 else 8.0
		ids.append(HeadLayout._node(tree, c, _f(a, b)))
		ids.append(HeadLayout._node(tree, c, _f(a + 2.9, b), 2 if k == 2 else 0))
	_chain(tree, ids)
	HeadLayout._enter(tree, ids[0], onto)


## The toes: a row across the ball of the foot, a chain up each toe; the big
## toe's tip is the big node. Returns it.
static func _toes(tree: PassiveTree, onto: Array) -> int:
	var c := HeadLayout._cluster(tree, &"toes", _f(40, 1), 4.0, _side)
	var row: Array[int] = []
	var tip := -1
	for i in PassiveTree.TOES.size():
		var toe: Array = PassiveTree.TOES[i]
		var root: Vector2 = toe[0]
		var d := Vector2.from_angle(deg_to_rad(toe[1]))
		var length: float = toe[2]
		var big: bool = i == PassiveTree.TOES.size() - 1
		var base := HeadLayout._node(tree, c, _fv(root - d * 2.2))
		row.append(base)
		var ids: Array[int] = [base]
		var end := length - float(toe[3]) * 0.6
		var count := roundi((end - 1.0) / 2.5) + 1
		for k in count:
			var t := lerpf(1.0, end, k / float(count - 1))
			ids.append(HeadLayout._node(tree, c, _fv(root + d * t), 2 if big and k == count - 1 else 0))
		_chain(tree, ids)
		if big:
			tip = ids[-1]
	_chain(tree, row)
	HeadLayout._enter_best(tree, row, onto)
	return tip
