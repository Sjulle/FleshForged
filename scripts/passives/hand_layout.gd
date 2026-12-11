class_name HandLayout
extends RefCounted
## A hand of the body passive tree, made by hand (HeadLayout's helpers are
## shared). One layout, mirrored on both hands. DEX, attack speed and bows
## (Jacob). The wrist artery runs into the palm and splits into the palmar
## arch; each finger is a cluster running along it (PassiveTree.FINGERS):
## nodes down the bone, a pair at each knuckle, the big node at the tip. In
## the palm: the grip (thumb muscle, attack speed) and a quiver.
## In hand coordinates (PassiveTree.hand_point: u toward the fingertips, v
## toward the thumb). Stats are placeholder text.

const DEX := PassiveTree.Attribute.DEXTERITY
const FINGER_KINDS: Array[StringName] = [&"thumb", &"index", &"middle", &"ring", &"little"]

## Every cluster kind: [name, art icon, tint, small node stat, big node name,
## big node stat, icon] (as HeadLayout.INFO).
const INFO := {
	&"thumb": ["Thumb", &"thumb-up", Color(0.9, 0.75, 0.5), "+4% bow damage",
			"Heavy Draw", "+20% bow damage; arrows knock enemies back", &"bowman"],
	&"index": ["Index Finger", &"target-arrows", Color(0.95, 0.85, 0.5), "+5% accuracy",
			"Dead Eye", "+25% critical strike chance with bows", &"high-shot"],
	&"middle": ["Middle Finger", &"bow-string", Color(0.75, 0.9, 0.5), "+3% attack speed",
			"Taut String", "+10% attack speed with bows", &"fast-arrow"],
	&"ring": ["Ring Finger", &"ring", Color(0.85, 0.7, 0.95), "+4% projectile damage",
			"Barbed Fletching", "Arrows pierce one more enemy", &"broadhead-arrow"],
	&"little": ["Little Finger", &"arrow-flights", Color(0.6, 0.9, 0.8), "+5% projectile speed",
			"Quick Nock", "+8% attack speed; +20% projectile speed", &"supersonic-arrow"],
	&"quiver": ["Quiver", &"quiver", Color(0.8, 0.65, 0.45), "+4% arrow damage",
			"Deep Quiver", "Arrows chain to one more enemy", &"arrow-cluster"],
	&"grip": ["Grip", &"grab", Color(0.9, 0.6, 0.45), "+3% attack speed",
			"Rapid Hands", "+8% attack speed", &"hand"],
}

static var _side := -1.0


## Builds one hand (`side` -1 left, 1 right) from the wrist node. Returns the
## middle fingertip's id (the hand landmark).
static func build(tree: PassiveTree, side: float, wrist: int) -> int:
	_side = side
	HeadLayout.region = "hand"
	HeadLayout.attribute = DEX
	# The highway: into the palm, then the palmar arch under the knuckles.
	var stem := tree._artery(wrist, [_p(6, 0), _p(14, 0)], 6.0, DEX, "hand", 0.9)
	var arch: Array[int] = []
	for q in [Vector2(19, 6.6), Vector2(20.5, 2.3), Vector2(20.5, -2.3), Vector2(19, -6.4)]:
		arch.append(tree._add_node(_p(q.x, q.y), DEX, "hand"))
	for k in range(1, arch.size()):
		tree._artery(arch[k - 1], [], 99.0, DEX, "hand", 0.8, arch[k])
	tree._artery(stem[-1], [], 99.0, DEX, "hand", 0.9, arch[1])
	tree._artery(stem[-1], [], 99.0, DEX, "hand", 0.9, arch[2])
	var highway: Array[int] = []
	highway.append_array(stem)
	highway.append_array(arch)
	for id in highway:
		if tree.nodes[id].stat == "":
			tree.nodes[id].stat = "+10 Dexterity"
	var tip := -1
	for i in 5:
		var end := _finger(tree, i, highway)
		if FINGER_KINDS[i] == &"middle":
			tip = end
	_grip(tree, highway)
	_quiver(tree, highway)
	HeadLayout.attribute = HeadLayout.INT
	HeadLayout.region = "head"
	return tip


## Hand coordinates to body units, this hand.
static func _p(u: float, v: float) -> Vector2:
	var p := PassiveTree.hand_point(Vector2(u, v))
	return Vector2(p.x * -_side, p.y)


static func _pv(q: Vector2) -> Vector2:
	return _p(q.x, q.y)


## A finger: nodes down its bone from the knuckle to the tip (the big node),
## a pair of side nodes at each joint. Returns the tip's id.
static func _finger(tree: PassiveTree, i: int, onto: Array) -> int:
	var finger: Array = PassiveTree.FINGERS[i]
	var root: Vector2 = finger[0]
	var d := Vector2.from_angle(deg_to_rad(finger[1]))
	var across := Vector2(-d.y, d.x)
	var length: float = finger[2]
	var hw: float = finger[3]
	var c := HeadLayout._cluster(tree, FINGER_KINDS[i], _pv(root + d * length * 0.5), 3.6, _side)
	var start := 1.4
	var end := length - hw * 0.7
	var count := roundi((end - start) / 2.3) + 1
	var bone: Array[int] = []
	var along: Array[float] = []
	for k in count:
		var t := lerpf(start, end, k / float(count - 1))
		along.append(t)
		bone.append(HeadLayout._node(tree, c, _pv(root + d * t), 2 if k == count - 1 else 0))
	for k in range(1, count):
		HeadLayout._tie(tree, bone[k - 1], bone[k])
	var joints: Array = [0.55] if i == 0 else [0.45, 0.72]
	for joint in joints:
		var t: float = length * joint
		var best := 0
		for k in count:
			if absf(along[k] - t) < absf(along[best] - t):
				best = k
		var off := maxf(1.7, hw * 0.85)
		for s in [-1.0, 1.0]:
			var knuckle := HeadLayout._node(tree, c, _pv(root + d * along[best] + across * off * s))
			HeadLayout._tie(tree, bone[best], knuckle)
	HeadLayout._enter(tree, bone[0], onto)
	return bone[-1]


## The grip: the thumb's muscle in the palm, an oval of nodes round the big one.
static func _grip(tree: PassiveTree, onto: Array) -> void:
	var mid := Vector2(8.5, 5.4)
	var c := HeadLayout._cluster(tree, &"grip", _pv(mid), 3.6, _side)
	var ring: Array[int] = []
	for k in 6:
		var a := TAU * k / 6.0
		ring.append(HeadLayout._node(tree, c, _pv(mid + Vector2(cos(a) * 3.6, sin(a) * 2.2))))
	for k in 6:
		HeadLayout._tie(tree, ring[k], ring[(k + 1) % 6], 0.3)
	HeadLayout._tie(tree, ring[0], HeadLayout._node(tree, c, _pv(mid), 2))
	HeadLayout._enter_best(tree, ring, onto)


## The quiver on the little-finger side of the palm: a tube, closed toward the
## knuckles, open toward the wrist, three arrows sticking out (the middle one
## the big node).
static func _quiver(tree: PassiveTree, onto: Array) -> void:
	var c := HeadLayout._cluster(tree, &"quiver", _p(9.5, -6), 4.5, _side)
	var walls: Array = []
	for v in [-4.2, -7.8]:
		var wall: Array[int] = []
		for u in [15.0, 11.0, 7.0, 4.0]:
			wall.append(HeadLayout._node(tree, c, _p(u, v)))
		for k in range(1, wall.size()):
			HeadLayout._tie(tree, wall[k - 1], wall[k])
		walls.append(wall)
	var bottom := HeadLayout._node(tree, c, _p(16.8, -6.0))
	HeadLayout._tie(tree, walls[0][0], bottom)
	HeadLayout._tie(tree, bottom, walls[1][0])
	var rim := HeadLayout._node(tree, c, _p(4.0, -6.0))
	HeadLayout._tie(tree, walls[0][3], rim)
	HeadLayout._tie(tree, rim, walls[1][3])
	var arrows := [[Vector2(1.6, -3.8), walls[0][3]], [Vector2(1.0, -6.0), rim], [Vector2(1.6, -8.2), walls[1][3]]]
	for k in 3:
		var a: Array = arrows[k]
		HeadLayout._tie(tree, a[1], HeadLayout._node(tree, c, _pv(a[0]), 2 if k == 1 else 0))
	HeadLayout._enter(tree, bottom, onto)
