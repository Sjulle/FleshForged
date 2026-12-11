class_name TorsoLayout
extends RefCounted
## The torso of the body passive tree, made by hand like the head and the arms
## (HeadLayout's shape helpers are shared). Mostly defensive (Jacob):
## - the chest: weapons (one-hand sword, mace, spear, dual wield), outside the
##   internal thoracic arteries;
## - bone: armour. The ribcage (rib arcs off the side artery) and the spine,
##   which replaces the aorta below the heart: its vertebrae are the way down;
## - organs: lungs (life), a flask on the right of the heart, the liver (chaos
##   resistance), the stomach (flasks), the kidneys (elemental resistances) and
##   the intestines, a big coil round the navel with four ways in (the spine
##   from above, the pelvis from below, the side arteries from the sides);
## - the flanks: evasion and dodge (serratus, obliques), a force field shell
##   between them (flat FF regen, no life regen in this game), the hip (movement).
## In body units: x positive is the character's left (where the heart is).
## Stats are placeholder text.

const STR := PassiveTree.Attribute.STRENGTH
const DEX := PassiveTree.Attribute.DEXTERITY
const BONE := Color(0.88, 0.8, 0.64)
const SPINE_TOP := Vector2(0, -121)
const SPINE_STEP := 3.6
const SPINE_COUNT := 15
const COIL := Vector2(0, -55)  ## Middle of the intestine coil (the navel).

## Every cluster kind: [name, art icon, tint, small node stat, big node name,
## big node stat, icon] (as HeadLayout.INFO).
const INFO := {
	&"sword": ["One-Hand Sword", &"pointy-sword", Color(0.8, 0.84, 0.92), "+5% one-handed sword damage",
			"Duellist's Edge", "+15% one-handed sword damage; +5% block chance", &"relic-blade"],
	&"mace": ["Mace", &"mace-head", Color(0.78, 0.72, 0.66), "+5% mace damage",
			"Skullcrack", "Mace hits stun enemies more often", &"spiked-mace"],
	&"spear": ["Spear", &"barbed-spear", Color(0.88, 0.76, 0.52), "+5% spear damage",
			"Impale", "Spear hits pin enemies in place for a moment", &"trident"],
	&"dual": ["Dual Wield", &"crossed-swords", Color(0.85, 0.86, 0.96), "+4% damage while dual wielding",
			"Twin Fury", "+10% attack speed while dual wielding", &"sword-clash"],
	&"lungs": ["Lungs", &"lungs", Color(0.95, 0.58, 0.64), "+4% maximum life",
			"Deep Lungs", "+15% maximum life", &"lungs"],
	&"ribs": ["Ribcage", &"ribcage", BONE, "+6% armour",
			"Cage of Bone", "+20% armour; +5% block chance", &"breastplate"],
	&"flask": ["Flask", &"bubbling-flask", Color(0.95, 0.35, 0.4), "+5% flask effect",
			"Bottomless", "Flasks hold one more charge", &"drink-me"],
	&"liver": ["Liver", &"liver", Color(0.55, 0.85, 0.45), "+4% chaos resistance",
			"Bile Duct", "+15% chaos resistance; poisons on you end 30% sooner", &"poison-bottle"],
	&"stomach": ["Stomach", &"stomach", Color(0.92, 0.62, 0.45), "+5% flask charges gained",
			"Gorge", "Flasks recover 20% more life", &"square-bottle"],
	&"kidneys": ["Kidney", &"kidneys", Color(0.9, 0.5, 0.42), "+3% to all elemental resistances",
			"Filter", "+10% to all elemental resistances", &"rosa-shield"],
	&"spine": ["Spine", &"spinal-coil", BONE, "+4% armour",
			"Iron Spine", "+15% armour; +10% stun threshold", &"spinal-coil"],
	&"intestines": ["Intestines", &"bowels", Color(0.88, 0.45, 0.5), "+3% maximum life",
			"Iron Gut", "+40% maximum life; flasks hold one less charge", &"bowels"],
	&"serratus": ["Serratus", &"dodging", Color(0.65, 0.9, 0.55), "+5% evasion",
			"Slip", "+20% evasion", &"shadow-follower"],
	&"oblique": ["Obliques", &"wind-slap", Color(0.55, 0.9, 0.78), "+2% chance to dodge hits",
			"Twist Away", "+6% chance to dodge hits", &"dodging"],
	&"hip": ["Hip", &"wingfoot", Color(0.82, 0.9, 0.6), "+2% movement speed",
			"Light Step", "+8% movement speed; +5% evasion", &"sprint"],
}

## The local frame shapes are placed in: its middle, its mirror (1 or -1, so
## local x is outward, away from the middle of the body) and its tilt.
static var _c := Vector2.ZERO
static var _sx := 1.0
static var _rot := 0.0
static var _scale := 1.0


## Builds the torso. `pelvis`: the node the leg arteries start from (below
## the coil). `thoracic`: per side (-1.0, 1.0) the internal thoracic artery's
## node ids, the highway the chest and flank clusters hang off.
static func build(tree: PassiveTree, pelvis: int, thoracic: Dictionary) -> void:
	HeadLayout.region = "torso"
	HeadLayout.attribute = STR
	var spine := _spine(tree)
	for side in [-1.0, 1.0]:
		for id in thoracic[side]:
			if tree.nodes[id].stat == "":
				tree.nodes[id].stat = "+10 Strength"
	_coil(tree, [
		[-90.0, [spine[-1]], "Iron Stomach", "+20% flask effect", &"drink-me"],
		[0.0, thoracic[1.0], "Bile", "+15% chaos resistance", &"poison-bottle"],
		[90.0, [pelvis], "Coiled Strength", "+20% maximum life", &"heart-organ"],
		[180.0, thoracic[-1.0], "Digest", "Flasks gain charges 20% faster", &"square-bottle"],
	])
	var inner: Array = spine.duplicate()
	inner.append_array(thoracic[-1.0])
	inner.append_array(thoracic[1.0])
	# The chest: two weapons a side, then the lungs, then the ribs.
	_sword(tree, Vector2(-36, -165), -1.0, thoracic[-1.0])
	_mace(tree, Vector2(36, -165), 1.0, thoracic[1.0])
	_spear(tree, Vector2(-36, -146), -1.0, thoracic[-1.0])
	_dual(tree, Vector2(36, -146), 1.0, thoracic[1.0])
	for side in [-1.0, 1.0]:
		_lung(tree, Vector2(side * 36, -127), side, thoracic[side])
		_ribs(tree, side, thoracic[side])
	# The organs between the side arteries.
	_flask(tree, Vector2(-18.6, -143), thoracic[-1.0])
	_liver(tree, Vector2(-13, -103), inner)
	_stomach(tree, Vector2(13, -101), inner)
	for side in [-1.0, 1.0]:
		_kidney(tree, Vector2(side * 15, -80), side, inner)
	# The flanks: evasion and dodge, a force field shell, the hip.
	for side in [-1.0, 1.0]:
		HeadLayout.attribute = DEX
		var oblique := _serratus_and_oblique(tree, side, thoracic[side])
		HeadLayout.attribute = STR
		HeadLayout._hexagon(tree, &"force_field", Vector2(side * 32, -66), 2.6, side, thoracic[side])
		HeadLayout.attribute = DEX
		_hip(tree, Vector2(side * 38, -30), side, oblique)
	HeadLayout.attribute = HeadLayout.INT
	HeadLayout.region = "head"


# --- Frame helpers -----------------------------------------------------------

static func _frame(center: Vector2, sx: float, tilt_deg := 0.0, scale := 1.3) -> void:
	_c = center
	_sx = sx
	_rot = deg_to_rad(tilt_deg)
	_scale = scale


## A point in the current frame (local x outward, y down).
static func _q(x: float, y: float) -> Vector2:
	return _c + Vector2(x * _sx, y).rotated(_rot * _sx) * _scale


## Nodes of cluster `c` at local points; `big` is the index of the big node (-1 none).
static func _ns(tree: PassiveTree, c: int, points: Array, big := -1) -> Array[int]:
	var ids: Array[int] = []
	for k in points.size():
		ids.append(HeadLayout._node(tree, c, _q(points[k][0], points[k][1]), 2 if k == big else 0))
	return ids


## Ties `ids` in order (`bend` as HeadLayout._tie, mirrored with the frame).
static func _chain(tree: PassiveTree, ids: Array, bend := 0.0) -> void:
	for i in range(1, ids.size()):
		HeadLayout._tie(tree, ids[i - 1], ids[i], bend * _sx)


## Ties `ids` round in a loop.
static func _loop(tree: PassiveTree, ids: Array, bend := 0.0) -> void:
	_chain(tree, ids, bend)
	HeadLayout._tie(tree, ids[-1], ids[0], bend * _sx)


static func _cluster(tree: PassiveTree, kind: StringName, radius: float) -> int:
	return HeadLayout._cluster(tree, kind, _c, radius * _scale, _sx)


# --- Bone ------------------------------------------------------------------------

## The spine (the aorta's way down from the heart): vertebrae in a column with
## a pair of short processes on every other one. Returns the column's ids, top first.
static func _spine(tree: PassiveTree) -> Array[int]:
	_frame(SPINE_TOP + Vector2(0, SPINE_STEP * (SPINE_COUNT - 1) * 0.5), 1.0)
	var c := _cluster(tree, &"spine", 4.0)
	var column: Array[int] = []
	for k in SPINE_COUNT:
		column.append(HeadLayout._node(tree, c, SPINE_TOP + Vector2(0, k * SPINE_STEP)))
	_chain(tree, column)
	for k in range(1, SPINE_COUNT - 1, 2):
		for side in [-1.0, 1.0]:
			var big: bool = k == 7 and side > 0.0
			var nub := HeadLayout._node(tree, c, SPINE_TOP + Vector2(side * 2.4, k * SPINE_STEP + 0.6), 2 if big else 0)
			HeadLayout._tie(tree, column[k], nub)
	HeadLayout._tie(tree, PassiveTree.HEART, column[0])
	return column


## The ribcage on one side: three ribs from the side artery out round the
## flank, bowing up and dropping at the ends, their inner ends joined by the
## costal cartilage. The middle rib's end is the big node.
static func _ribs(tree: PassiveTree, side: float, onto: Array) -> void:
	_frame(Vector2(side * 36.5, -104), side, 0.0, 1.0)
	var c := _cluster(tree, &"ribs", 9.0)
	var inner: Array[int] = []
	for i in 3:
		var y0 := -112.0 + i * 7.0
		var rib: Array[int] = []
		for k in 4:
			var t := k / 3.0
			var x := 29.0 + 14.5 * t
			var y := y0 - 2.0 * sin(PI * t) + 3.0 * t * t
			rib.append(HeadLayout._node(tree, c, Vector2(side * x, y), 2 if i == 1 and k == 3 else 0))
		for k in range(1, 4):
			HeadLayout._tie(tree, rib[k - 1], rib[k], 0.0)
		inner.append(rib[0])
	_chain(tree, inner, -0.6)
	HeadLayout._enter(tree, inner[1], onto)


# --- Weapons ---------------------------------------------------------------------

## One-handed sword, point down: pommel, grip, a short crossguard, one blade to the tip.
static func _sword(tree: PassiveTree, center: Vector2, side: float, onto: Array) -> void:
	_frame(center, side, -12.0)
	var c := _cluster(tree, &"sword", 6.5)
	var hilt := _ns(tree, c, [[0, -6.4], [0, -4.6], [0, -2.9]])
	var guard := _ns(tree, c, [[-2.4, -2.4], [2.4, -2.4]])
	var blade := _ns(tree, c, [[0, -0.6], [0, 1.7], [0, 4.0], [0, 6.4]], 3)
	_chain(tree, hilt + blade)
	HeadLayout._tie(tree, guard[0], hilt[2])
	HeadLayout._tie(tree, hilt[2], guard[1])
	HeadLayout._enter_best(tree, [hilt[0], guard[0]], onto)


## Mace, head up: a haft, the head a ring with three flanges (the top one the big node).
static func _mace(tree: PassiveTree, center: Vector2, side: float, onto: Array) -> void:
	_frame(center, side, 12.0)
	var c := _cluster(tree, &"mace", 6.5)
	var haft := _ns(tree, c, [[0, 6.4], [0, 4.0], [0, 1.6]])
	_chain(tree, haft)
	var head_mid := Vector2(0, -2.4)
	var ring: Array = []
	for i in 6:
		var p := head_mid + Vector2.from_angle(deg_to_rad(90.0 + 60.0 * i)) * 2.1
		ring.append([p.x, p.y])
	var head := _ns(tree, c, ring)
	_loop(tree, head, 0.25)
	HeadLayout._tie(tree, haft[2], head[0])
	for i in [2, 3, 4]:
		var p := head_mid + Vector2.from_angle(deg_to_rad(90.0 + 60.0 * i + 30.0)) * 4.2
		var flange := HeadLayout._node(tree, c, _q(p.x, p.y), 2 if i == 3 else 0)
		HeadLayout._tie(tree, head[i], flange)
	HeadLayout._enter(tree, haft[0], onto)


## Spear, point up: a long shaft, a socket with two barbs, a leaf head to the tip (the big node).
static func _spear(tree: PassiveTree, center: Vector2, side: float, onto: Array) -> void:
	_frame(center, side, 18.0)
	var c := _cluster(tree, &"spear", 7.0)
	var shaft := _ns(tree, c, [[0, 7.4], [0, 5.0], [0, 2.6], [0, 0.4], [0, -1.6]])
	_chain(tree, shaft)
	var barbs := _ns(tree, c, [[-1.9, -0.8], [1.9, -0.8]])
	HeadLayout._tie(tree, barbs[0], shaft[4])
	HeadLayout._tie(tree, shaft[4], barbs[1])
	var edges := _ns(tree, c, [[-1.1, -3.8], [1.1, -3.8]])
	var tip := HeadLayout._node(tree, c, _q(0, -6.4), 2)
	for e in edges:
		HeadLayout._tie(tree, shaft[4], e)
		HeadLayout._tie(tree, e, tip)
	HeadLayout._enter(tree, shaft[0], onto)


## Dual wield: two swords crossed, hilts down; they meet in the middle (the big node).
static func _dual(tree: PassiveTree, center: Vector2, side: float, onto: Array) -> void:
	_frame(center, side)
	var c := _cluster(tree, &"dual", 6.5)
	var cross := HeadLayout._node(tree, c, _q(0, 0), 2)
	var pommels: Array[int] = []
	for a in [-1.0, 1.0]:
		var pommel := Vector2(3.4 * a, 5.6)
		var dir := -pommel.normalized()
		var across := Vector2(-dir.y, dir.x) * 1.7
		var guard := pommel + dir * 2.2
		var ids := _ns(tree, c, [[pommel.x, pommel.y], [guard.x, guard.y], [guard.x + across.x, guard.y + across.y],
				[guard.x - across.x, guard.y - across.y], [-pommel.x * 0.5, -pommel.y * 0.5], [-pommel.x, -pommel.y]])
		_chain(tree, [ids[0], ids[1], cross, ids[4], ids[5]])
		HeadLayout._tie(tree, ids[2], ids[1])
		HeadLayout._tie(tree, ids[1], ids[3])
		pommels.append(ids[0])
	HeadLayout._enter_best(tree, pommels, onto)


# --- Organs -------------------------------------------------------------------------

## A lung: its outline (narrow at the top, broad at the base), a bronchus in
## from the inner side branching up and down; the lower branch is the big node.
static func _lung(tree: PassiveTree, center: Vector2, side: float, onto: Array) -> void:
	_frame(center, side)
	var c := _cluster(tree, &"lungs", 6.5)
	var rim := _ns(tree, c, [[0.0, -6.0], [2.6, -4.0], [3.7, -0.5], [3.4, 3.5], [1.0, 5.5], [-2.5, 5.0],
			[-3.1, 1.5], [-1.9, -3.0]])
	_loop(tree, rim, -0.25)
	var bronchus := _ns(tree, c, [[-0.6, 0.8], [1.3, -2.0], [1.3, 2.6]], 2)
	HeadLayout._tie(tree, rim[6], bronchus[0])
	HeadLayout._tie(tree, bronchus[0], bronchus[1])
	HeadLayout._tie(tree, bronchus[0], bronchus[2])
	HeadLayout._enter_best(tree, [rim[6], rim[7], rim[5]], onto)


## A flask (right of the heart): a neck, shoulders, a round belly with the big node inside.
static func _flask(tree: PassiveTree, center: Vector2, onto: Array) -> void:
	_frame(center, -1.0, 0.0, 1.0)
	var c := _cluster(tree, &"flask", 6.0)
	var neck := _ns(tree, c, [[0, -6.6], [0, -4.6]])
	var shoulders := _ns(tree, c, [[-1.3, -2.9], [1.3, -2.9]])
	var belly_mid := Vector2(0, 1.3)
	var belly_points: Array = []
	for deg in [-120.0, -60.0, 0.0, 60.0, 120.0, 180.0]:
		var p := belly_mid + Vector2.from_angle(deg_to_rad(deg)) * 2.7
		belly_points.append([p.x, p.y])
	var belly := _ns(tree, c, belly_points)
	_loop(tree, belly, -0.3)
	_chain(tree, neck)
	HeadLayout._tie(tree, neck[1], shoulders[0])
	HeadLayout._tie(tree, neck[1], shoulders[1])
	HeadLayout._tie(tree, shoulders[0], belly[0])
	HeadLayout._tie(tree, shoulders[1], belly[1])
	HeadLayout._tie(tree, belly[4], HeadLayout._node(tree, c, _q(belly_mid.x, belly_mid.y), 2))
	HeadLayout._enter(tree, neck[0], onto)


## The liver (the character's right): a wedge, thick on the outer side, a
## few ducts inside to the gallbladder (the big node).
static func _liver(tree: PassiveTree, center: Vector2, onto: Array) -> void:
	_frame(center, -1.0)
	var c := _cluster(tree, &"liver", 7.0)
	var rim := _ns(tree, c, [[6.5, -2.0], [4.0, -4.2], [0.0, -4.6], [-4.0, -3.6], [-6.4, -1.6], [-3.8, 0.8],
			[0.2, 2.8], [4.4, 3.1]])
	_loop(tree, rim, -0.3)
	var duct := HeadLayout._node(tree, c, _q(-0.6, -1.0))
	var gall := HeadLayout._node(tree, c, _q(2.4, 0.2), 2)
	HeadLayout._tie(tree, rim[2], duct)
	HeadLayout._tie(tree, duct, rim[5])
	HeadLayout._tie(tree, duct, gall)
	HeadLayout._enter_best(tree, rim, onto)


## The stomach (the character's left): a J-shaped bag, the greater curve
## outside and the lesser curve inside, the big node in its belly.
static func _stomach(tree: PassiveTree, center: Vector2, onto: Array) -> void:
	_frame(center, 1.0)
	var c := _cluster(tree, &"stomach", 7.0)
	var rim := _ns(tree, c, [[-1.2, -5.6], [2.4, -5.8], [4.9, -3.4], [5.4, 0.2], [3.9, 3.6], [0.4, 5.0],
			[-3.4, 4.2], [-5.6, 2.0], [-2.8, 1.0], [0.0, 1.6], [1.6, -1.0], [0.6, -3.6]])
	_loop(tree, rim, 0.0)
	HeadLayout._tie(tree, rim[3], HeadLayout._node(tree, c, _q(3.6, -2.0), 2))
	HeadLayout._enter_best(tree, [rim[0], rim[7], rim[8]], onto)


## A kidney: a bean, its dent (the hilum, the big node) toward the spine.
static func _kidney(tree: PassiveTree, center: Vector2, side: float, onto: Array) -> void:
	_frame(center, side)
	var c := _cluster(tree, &"kidneys", 4.5)
	var rim := _ns(tree, c, [[0.0, -3.6], [2.4, -2.6], [3.2, 0.0], [2.4, 2.6], [0.0, 3.6], [-1.6, 2.1],
			[-0.5, 0.0], [-1.6, -2.1]], 6)
	_loop(tree, rim, -0.2)
	HeadLayout._enter_best(tree, [rim[7], rim[5], rim[0]], onto)


## The intestines: one big coil round the navel (like the brain spiral), an
## arm per entry ([start angle in degrees, nodes to enter from, notable name,
## notable stat, notable icon]); all arms meet at the keystone in the middle.
static func _coil(tree: PassiveTree, arms: Array) -> void:
	var r_out := 9.5
	var r_in := 2.4
	var turns := 0.6
	_frame(COIL, 1.0, 0.0, 1.0)
	var c := _cluster(tree, &"intestines", r_out + 1.0)
	var keystone := HeadLayout._node(tree, c, COIL, 2)
	for arm in arms:
		var a0 := deg_to_rad(arm[0])
		var path: Array[Vector2] = []
		var length := 0.0
		for i in 101:
			var t := i / 100.0
			path.append(COIL + Vector2.from_angle(a0 + t * turns * TAU) * lerpf(r_out, r_in, t))
			if i > 0:
				length += path[i].distance_to(path[i - 1])
		var points := HeadLayout._along(path, maxi(4, roundi(length / 2.4)))
		var ids: Array[int] = []
		for k in points.size():
			var notable := k == int(points.size() / 2.0)
			var id := HeadLayout._node(tree, c, points[k], 1 if notable else 0)
			if notable:
				tree.nodes[id].name = arm[2]
				tree.nodes[id].stat = arm[3]
				tree.nodes[id].icon = arm[4]
			if k > 0:
				var chord := points[k].distance_to(points[k - 1])
				HeadLayout._tie(tree, ids[-1], id, chord * chord / (8.0 * maxf((points[k] - COIL).length(), 0.5)))
			ids.append(id)
		HeadLayout._tie(tree, ids[-1], keystone)
		HeadLayout._enter(tree, ids[0], arm[1])


# --- Flanks ---------------------------------------------------------------------------

## The serratus under the armpit (evasion): a row down the flank with
## finger-like slips reaching in and down; then the obliques at the waist
## (dodge): three diagonal bands, down and in, the middle one running on to
## the big node. Returns the obliques' ids (the hip hangs off them).
static func _serratus_and_oblique(tree: PassiveTree, side: float, onto: Array) -> Array[int]:
	_frame(Vector2(side * 40, -82), side)
	var c := _cluster(tree, &"serratus", 6.5)
	var base := _ns(tree, c, [[3.0, -6.0], [3.0, -2.0], [3.0, 2.0], [3.0, 6.0]])
	_chain(tree, base, 0.3)
	var tips: Array[int] = []
	for k in 4:
		var y := -6.0 + k * 4.0
		var slip := _ns(tree, c, [[0.4, y + 1.0], [-2.2, y + 2.0]])
		_chain(tree, [base[k], slip[0], slip[1]])
		tips.append(slip[1])
	HeadLayout._tie(tree, base[3], HeadLayout._node(tree, c, _q(3.0, 9.6), 2))
	HeadLayout._enter_best(tree, tips, onto)

	_frame(Vector2(side * 36, -52), side)
	c = _cluster(tree, &"oblique", 7.0)
	var d := Vector2(-0.55, 0.83)
	var n := Vector2(0.83, 0.55)
	var bands: Array = []
	var all: Array[int] = []
	for j in 3:
		var points: Array = []
		for t in [-4.5, -1.5, 1.5, 4.5]:
			var p: Vector2 = n * (j - 1) * 2.3 + d * t
			points.append([p.x, p.y])
		var band := _ns(tree, c, points)
		_chain(tree, band)
		bands.append(band)
		all.append_array(band)
	for k in [1, 2]:
		HeadLayout._tie(tree, bands[0][k], bands[1][k])
		HeadLayout._tie(tree, bands[1][k], bands[2][k])
	var end := d * 7.2
	HeadLayout._tie(tree, bands[1][3], HeadLayout._node(tree, c, _q(end.x, end.y), 2))
	HeadLayout._enter_best(tree, [bands[0][0], bands[1][0], bands[2][0], bands[0][3]], onto)
	return all


## The hip (movement): the iliac crest, an arc of bone, a short stem down to
## the big node.
static func _hip(tree: PassiveTree, center: Vector2, side: float, onto: Array) -> void:
	_frame(center, side)
	var c := _cluster(tree, &"hip", 6.0)
	var arc: Array = []
	for deg in [-165.0, -125.0, -90.0, -55.0, -15.0]:
		var p := Vector2.from_angle(deg_to_rad(deg)) * 4.6 + Vector2(0, 1.0)
		arc.append([p.x, p.y])
	var crest := _ns(tree, c, arc)
	_chain(tree, crest, 0.3)
	var stem := _ns(tree, c, [[0, -0.6], [0, 2.8]], 1)
	_chain(tree, [crest[2], stem[0], stem[1]])
	HeadLayout._enter_best(tree, crest, onto)
