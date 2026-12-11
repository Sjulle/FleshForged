class_name MultishotTree
extends RefCounted
## Multishot's tree, shaped like the skill: three arrows fanned from one nock.
## You start at the nock (bottom); two fletching nodes sit beside it. Each
## arrow's shaft is a row of small nodes; its head has two barbs (big nodes)
## and a tip (the biggest, taken last). The middle arrow is the longest: its
## tip (Rain of Arrows) is the farthest payoff. Lashings tie the shafts
## together halfway up, and a spur juts off each side arrow near the nock.
## Tree space: the nock at (0, NOCK_Y), the arrows point up (y down).
## `numbers(tree)` turns the points spent into Multishot's numbers.

const NOCK_Y := 3.2
## Degrees off straight up for the left and right arrows.
const FAN := 28.0
## The middle arrow's shaft nodes and head (distances from the nock).
const MID_SHAFT := [
	[1.1, "Steady Aim", &"tight", 0.08],
	[2.1, "Heavy Shafts", &"damage", 0.08],
	[3.1, "Keen Edge", &"damage", 0.08],
]
const MID_BARB := 3.8
const MID_TIP := 4.6
## A side arrow's shaft nodes (left, mirrored right) and head.
const LEFT_SHAFT := [
	[1.3, "Sharp Tips", &"damage", 0.08],
	[2.5, "Long Shot", &"range", 0.08],
]
const RIGHT_SHAFT := [
	[1.3, "Sharp Tips", &"damage", 0.08],
	[2.5, "Quick Draw", &"draw", 0.06],
]
const SIDE_BARB := 3.3
const SIDE_TIP := 4.1
const BARB_OUT := 0.5
## The bow behind it: half its width, where the grip crosses the middle
## shaft, and how far the limbs bend back.
const BOW_HALF := 2.45
const BOW_GRIP_Y := 1.55
const BOW_BEND := 0.6
## Fletching beside the nock: [x, name, stat, per point].
const FLETCHING := [
	[-0.6, "Quick Draw", &"draw", 0.06],
	[0.6, "Taut String", &"arrow_speed", 0.10],
]
## Big nodes: [id, name, text].
const POINT_BLANK := [&"point_blank", "Point Blank", "Arrows hit up to 40% harder the closer the enemy is."]
const PINNING := [&"pinning", "Pinning", "Arrows pin what they hit: it moves at half speed for 1 s."]
const BARBED := [&"barbed", "Barbed", "Arrows tear: the enemy bleeds 40% of the hit again over 3 s."]
const FIRE_ARROWS := [&"fire_arrows", "Fire Arrows", "Arrows burn: half the hit again as fire over 3 s."]
const PIERCING := [&"piercing", "Piercing", "Arrows pass through one more enemy."]
const BONE_SPLINTERS := [&"bone_splinters", "Bone Splinters", "An enemy an arrow kills bursts, hitting enemies within 2 m for half the arrow's damage."]
const VOLLEY := [&"volley", "Volley", "Two more arrows each shot, in a wider fan."]
const RICOCHET := [&"ricochet", "Ricochet", "An arrow that stops in an enemy bounces once to the next enemy within 6 m."]
const BARRAGE := [&"barrage", "Barrage", "A second volley follows right after the first, at 60% damage."]
const HOMING := [&"homing", "Homing", "Arrows bend toward the enemy ahead of them."]
const RAIN := [&"rain", "Rain of Arrows", "Each shot, 6 more arrows fall from the sky round the target, at 60% damage."]
const BIG := [POINT_BLANK, PINNING, BARBED, FIRE_ARROWS, PIERCING, BONE_SPLINTERS, VOLLEY, RICOCHET, BARRAGE, HOMING, RAIN]
const STAT_TEXT := {
	&"damage": "%d%% more damage",
	&"tight": "%d%% tighter spread",
	&"range": "%d%% longer range",
	&"draw": "%d%% faster draw",
	&"arrow_speed": "%d%% faster arrows",
}


static func build() -> SkillTree:
	var tree := SkillTree.new()
	tree.skill = &"multishot"
	tree.add(&"start", "Nock", SkillTree.Kind.START, Vector2(0, NOCK_Y), 0, {}, &"",
			"Where it starts: three arrows on the string. Climb a shaft to its head.")
	for f in FLETCHING:
		var id := StringName("fletch_%s" % ("l" if f[0] < 0.0 else "r"))
		_small(tree, id, f[1], Vector2(f[0], NOCK_Y - 0.2), f[2], f[3])
		tree.link(&"start", id)
	_arrow(tree, &"mid", 0.0, MID_SHAFT, MID_BARB, MID_TIP, BARRAGE, HOMING, RAIN)
	_arrow(tree, &"left", -FAN, LEFT_SHAFT, SIDE_BARB, SIDE_TIP, BARBED, FIRE_ARROWS, VOLLEY)
	_arrow(tree, &"right", FAN, RIGHT_SHAFT, SIDE_BARB, SIDE_TIP, PIERCING, BONE_SPLINTERS, RICOCHET)
	# Lashings: the second shaft node of each side arrow to the middle one's.
	tree.link(&"left_1", &"mid_1")
	tree.link(&"right_1", &"mid_1")
	# Spurs: off each side arrow's first node, out and back toward the nock.
	_big(tree, POINT_BLANK, Vector2(-1.45, 2.45))
	tree.link(POINT_BLANK[0], &"left_0")
	_big(tree, PINNING, Vector2(1.45, 2.45))
	tree.link(PINNING[0], &"right_0")
	tree.stat_text = STAT_TEXT
	_silhouette(tree)
	return tree


## One arrow: shaft nodes `<name>_0..`, barbs (outer, inner) and the tip.
## `outer`/`inner` are the barb on the arrow's outside and inside (for the
## middle arrow, left and right).
static func _arrow(tree: SkillTree, arrow: StringName, angle: float, shaft: Array, barb: float, tip: float,
		outer: Array, inner: Array, tip_node: Array) -> void:
	var prev := &"start"
	for k in shaft.size():
		var id := StringName("%s_%d" % [arrow, k])
		_small(tree, id, shaft[k][1], along(angle, shaft[k][0]), shaft[k][2], shaft[k][3])
		tree.link(prev, id)
		prev = id
	var side := -1.0 if angle < 0.0 else 1.0  # Which way is outside.
	if angle == 0.0:
		side = -1.0
	_big(tree, outer, along(angle, barb) + across(angle) * BARB_OUT * side)
	_big(tree, inner, along(angle, barb) - across(angle) * BARB_OUT * side)
	_big(tree, tip_node, along(angle, tip))
	for b in [outer, inner]:
		tree.link(prev, b[0])
		tree.link(b[0], tip_node[0])


## A point `d` from the nock along an arrow `angle` degrees off straight up.
static func along(angle: float, d: float) -> Vector2:
	var a := deg_to_rad(angle)
	return Vector2(0, NOCK_Y) + Vector2(sin(a), -cos(a)) * d


## The unit vector across an arrow (to its right).
static func across(angle: float) -> Vector2:
	var a := deg_to_rad(angle)
	return Vector2(cos(a), sin(a))


## Multishot's numbers with the tree's points: damage, arrows, spread
## (degrees), pierce, range, speed (arrow), draw (speed multiplier), and the big
## nodes' flags (bools).
static func numbers(tree: SkillTree) -> Dictionary:
	var n := {
		"damage": Multishot.DAMAGE,
		"arrows": Multishot.ARROWS,
		"spread": Multishot.SPREAD_DEGREES,
		"pierce": Multishot.PIERCE,
		"range": Multishot.RANGE,
		"speed": Multishot.ARROW_SPEED,
		"draw": 1.0,
	}
	for big in BIG:
		n[String(big[0])] = false
	if tree == null:
		return n
	n.damage *= 1.0 + tree.stat(&"damage")
	n.spread *= maxf(0.4, 1.0 - tree.stat(&"tight"))
	n.range *= 1.0 + tree.stat(&"range")
	n.speed *= 1.0 + tree.stat(&"arrow_speed")
	n.draw = 1.0 + tree.stat(&"draw")
	for big in BIG:
		n[String(big[0])] = tree.has(big[0])
	if n.volley:
		n.arrows += 2
		n.spread *= 1.6
	if n.piercing:
		n.pierce += 1
	return n


static func _small(tree: SkillTree, id: StringName, node_name: String, pos: Vector2, stat: StringName, amount: float) -> void:
	tree.add(id, node_name, SkillTree.Kind.SMALL, pos, 3, {stat: amount})


static func _big(tree: SkillTree, info: Array, pos: Vector2) -> void:
	tree.add(info[0], info[1], SkillTree.Kind.BIG, pos, 1, {}, info[0], info[2])


## A drawn bow behind the nodes: three arrows (shafts, heads with swept-back
## barbs) on the string pulled back to the nock, the bow's limbs arcing across
## the shafts, and a thorn off each side arrow for the spurs.
static func _silhouette(tree: SkillTree) -> void:
	for spec in [[-FAN, SIDE_BARB, SIDE_TIP], [FAN, SIDE_BARB, SIDE_TIP], [0.0, MID_BARB, MID_TIP]]:
		var angle: float = spec[0]
		var barb: float = spec[1]
		var tip: float = spec[2]
		var x := across(angle)
		tree.shapes.append(PackedVector2Array([
			along(angle, 0.1) + x * 0.16, along(angle, barb - 0.3) + x * 0.16,
			along(angle, barb - 0.3) - x * 0.16, along(angle, 0.1) - x * 0.16]))
		tree.shapes.append(PackedVector2Array([
			along(angle, tip + 0.45),
			along(angle, barb + 0.05) + x * 0.8,
			along(angle, barb - 0.5) + x * 0.72,
			along(angle, barb - 0.3) + x * 0.16,
			along(angle, barb - 0.3) - x * 0.16,
			along(angle, barb - 0.5) - x * 0.72,
			along(angle, barb + 0.05) - x * 0.8,
		]))
	for s in [-1.0, 1.0]:
		var base := along(FAN * s, 1.3)
		var point := Vector2(1.45 * s, 2.45)
		var out := (point - base).normalized()
		var side := Vector2(-out.y, out.x) * 0.2
		tree.shapes.append(PackedVector2Array([base + side, point + out * 0.45, base - side]))
	# The bow: limbs arcing over the shafts, the string pulled back to the nock.
	var limbs := PackedVector2Array()
	for i in 25:
		var t := lerpf(-1.0, 1.0, i / 24.0)
		limbs.append(Vector2(t * BOW_HALF, BOW_GRIP_Y + BOW_BEND * t * t))
	tree.bands.append([limbs, 14.0])
	var nock := Vector2(0, NOCK_Y + 0.05)
	tree.bands.append([PackedVector2Array([limbs[0], nock, limbs[24]]), 4.0])
