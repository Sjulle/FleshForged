class_name HeadLayout
extends RefCounted
## The head of the body passive tree, made by hand (Jacob's sketch): the neck
## artery is the highway; above the throat it splits into a diamond round the
## face, meeting again at the crown. A hub on the bridge of the nose ties the
## diamond's sides together and runs up to the third eye. Clusters sit on the
## real features and are shaped like them, using the shapes of PoE 2's tree
## (spirals, hubs with spokes, rings round a big node, triangle webs, short
## chains, and shapes of the things themselves: a book, a wand, icicles, a heart), all themed to the INT character (design doc:
## the Archivist; cold, corruption and damage over time, runes that stay as
## traps and turrets, the combined life/mana pool):
## - the brain, all one purple with one brain drawn behind it (Jacob): the
##   cerebrum one big spiral filling the top of the skull (PoE 2: arms entered
##   from four sides curling into the Overmind keystone), occipital lobes
##   rings, temporal lobes hubs;
## - the third eye in a triangle on the forehead (Jacob);
## - the eyes (rings round the pupil) in their sockets (bone rings, no art so
##   the eye shows clearly), ears (cochlea spirals), the jaw (tooth art, Jacob
##   liked it), the sinuses (triangle webs), nose, mouth with the tongue, and
##   the throat (short chains).
## Each cluster ends in a big node. Body units (as PassiveTree builds in): x = 0
## down the middle, y up negative; the top of the head is at -273, the chin
## about -206. Small, so the tree can be zoomed far in (Jacob: make it feel
## big). Stats are placeholder text; nothing reads them yet.

const INT := PassiveTree.Attribute.INTELLIGENCE
const HIGHWAY_SPACING := 8.0  ## Jacob: half as many travel nodes in the head.
const HIGHWAY_WIDTH := 1.1
const CLUSTER_LINK_WIDTH := 0.5
const BRAIN := Color(0.78, 0.5, 1.0)  ## Jacob liked the purple brain: every lobe is this.
## What new clusters' nodes are (ArmLayout sets these before its clusters;
## the shape helpers here are shared).
static var attribute: int = INT
static var region := "head"

## Every cluster kind: [name, art icon (&"" for none), tint, small node stat,
## big node name, big node stat, icon].
const INFO := {
	&"cerebrum": ["Cerebrum", &"", BRAIN, "+3% spell damage",
			"Overmind", "Life and mana become one pool; spells cost 20% more", &"brain"],
	&"occipital": ["Occipital Lobe", &"", BRAIN, "+4% cold damage",
			"Rime Sight", "+20% cold damage; chilled enemies take more damage", &"snowflake-1"],
	&"temporal": ["Temporal Lobe", &"", BRAIN, "+6% rune duration",
			"Rune Memory", "One more rune trap or turret at a time", &"rune-stone"],
	&"third_eye": ["Third Eye", &"third-eye", Color(1.0, 0.8, 0.35), "+3% skill effect duration",
			"Third Eye", "You see what's hidden; +15% to all skill effects", &"third-eye"],
	&"orbit": ["Eye Socket", &"", Color(0.88, 0.8, 0.64), "+4% spell critical chance",
			"Hollow Socket", "+25% critical damage", &"split-cross"],
	&"eye": ["Eye", &"eyeball", Color(1.0, 0.86, 0.45), "+5% light radius",
			"Lidless Eye", "+25% light radius; enemies show up sooner", &"sunbeams"],
	&"ear": ["Ear", &"human-ear", Color(0.5, 0.78, 1.0), "+4% area of effect",
			"Ringing Cochlea", "+15% area of effect", &"psychic-waves"],
	&"cheekbone": ["Cheekbone", &"broken-bone", Color(0.9, 0.82, 0.66), "+3% maximum life",
			"Hard Bone", "+10% maximum life; take 5% less physical damage", &"bone-gnawer"],
	&"molars": ["Molars", &"tooth", Color(0.95, 0.25, 0.22), "0.3% of damage leeched as life",
			"Bite", "2% of damage leeched as life", &"droplets"],
	&"jawbone": ["Jawbone", &"jawbone", Color(0.86, 0.78, 0.62), "+4% damage over time",
			"Lockjaw", "Damage over time effects last 25% longer", &"fangs-circle"],
	&"tome": ["Tome", &"open-book", Color(0.95, 0.78, 0.5), "+4% rune effect",
			"Forbidden Index", "Runes you draw are 25% stronger", &"book-cover"],
	&"wand": ["Wand", &"crystal-wand", Color(0.75, 0.7, 1.0), "+3% cast speed",
			"Focus Crystal", "+30% spell critical damage", &"fairy-wand"],
	&"rime": ["Rime", &"crystal-growth", Color(0.6, 0.88, 1.0), "+4% chill effect",
			"Hoarfrost", "Chilled enemies can be frozen solid", &"frozen-orb"],
	&"chaos": ["Chaos", &"spiral-bloom", Color(0.5, 0.95, 0.6), "+4% corruption damage",
			"Unravelling", "Corrupted enemies sometimes turn on each other", &"ink-swirl"],
	&"mana": ["Mana", &"drop", Color(0.4, 0.6, 1.0), "+5% maximum mana",
			"Wellspring", "+30% mana regeneration", &"potion-ball"],
	&"life": ["Life", &"glass-heart", Color(0.95, 0.3, 0.35), "+5% maximum life",
			"Bloodpump", "+15% maximum life", &"heart-plus"],
	&"force_field": ["Force Field", &"shieldcomb", Color(0.35, 0.95, 0.9), "+5% maximum force field",
			"Aegis Lattice", "+3 force field regenerated per second", &"bubble-field"],
	&"sinus": ["Sinus", &"snowflake-2", Color(0.6, 0.9, 1.0), "+4% cold damage",
			"Frost Breath", "Spells breathe out a puff of cold", &"icicles-aura"],
	&"nose": ["Nose", &"nose-front", Color(0.7, 0.92, 0.5), "+5% item rarity found",
			"Bloodhound", "+20% item rarity found; loot glints from farther away", &"nose-front"],
	&"mouth": ["Mouth", &"sharp-lips", Color(1.0, 0.38, 0.3), "+4% damage",
			"Hungry Maw", "+20% damage", &"fangs"],
	&"voice": ["Voice Box", &"screaming", Color(0.5, 0.92, 0.95), "+3% cast speed",
			"Voice Box", "+12% cast speed", &"sonic-shout"],
	&"windpipe": ["Windpipe", &"lungs", Color(0.95, 0.62, 0.72), "+5% maximum mana",
			"Deep Breath", "+20% mana regeneration", &"lungs"],
}


## Builds the head onto `tree` (from the heart up the neck). Returns the crown
## node's id (the head landmark).
static func build(tree: PassiveTree) -> int:
	attribute = INT
	region = "head"
	var neck := tree._artery(PassiveTree.HEART, [Vector2(-2, -172), Vector2(0, -190)], 16.0, INT, "head", 1.3)
	var throat := tree._artery(neck[-1], [Vector2(0, -197), Vector2(0, -204)], 14.0, INT, "head", 1.2)
	var chin: int = throat[-1]
	var highway: Array[int] = []
	highway.append_array(neck)
	highway.append_array(throat)
	# The diamond: up both sides of the face to the crown.
	var sides := {}
	var crown := -1
	for side in [-1.0, 1.0]:
		var lower := tree._artery(chin, [Vector2(side * 9, -208), Vector2(side * 14, -218), Vector2(side * 18, -231)],
				HIGHWAY_SPACING, INT, "head", HIGHWAY_WIDTH)
		var upper_points: Array = [Vector2(side * 15, -249), Vector2(side * 10.5, -264)]  # Wide, round the spiral.
		if crown < 0:
			upper_points.append(Vector2(0, -271))
		var upper := tree._artery(lower[-1], upper_points, HIGHWAY_SPACING, INT, "head", HIGHWAY_WIDTH, crown)
		crown = upper[-1]
		sides[side] = lower[-1]
		highway.append_array(lower)
		highway.append_array(upper)
	# The hub on the bridge of the nose: thin veins to both sides of the
	# diamond and up to the third eye.
	var hub := tree._add_node(Vector2(0, -236), INT, "head")
	var face: Array[int] = [hub]  # Veins inside the face.
	for side in [-1.0, 1.0]:
		face.append_array(tree._artery(hub, [Vector2(side * 9, -234)], 12.0, INT, "head", 0.7, sides[side]))
	var third_eye := _third_eye(tree, Vector2(0, -247), 2.4)
	face.append_array(tree._artery(hub, [Vector2(0, -241)], 10.0, INT, "head", 0.7, third_eye.bottom))
	face.erase(third_eye.bottom)
	for id in highway + face:
		if tree.nodes[id].stat == "":
			tree.nodes[id].stat = "+10 Intelligence"
	var veins: Array[int] = []
	veins.append_array(highway)
	veins.append_array(face)

	# The brain: one purple brain drawn behind all its lobes.
	var first_lobe := tree.clusters.size()
	_brain_spiral(tree, Vector2(0, -261), 7.2, 2.6, 0.55, [
		[0.0, highway, "Frontal Surge", "+25% spell damage", &"magic-swirl"],
		[90.0, [third_eye.top], "Cold Logic", "+20% cold damage", &"snowflake-1"],
		[180.0, highway, "Rot of Thought", "+20% damage over time; corruption spreads to enemies close by", &"dripping-goo"],
		[270.0, [crown], "Deep Thought", "+20% maximum mana", &"vortex"],
	])
	for side in [-1.0, 1.0]:
		_ring(tree, &"occipital", Vector2(side * 18.5, -253), 2.1, 6, side, highway)
		_hub(tree, &"temporal", Vector2(side * 19.5, -244.5), 1.5, 5, side, highway)
	var lobes: Array[int] = []
	for c in range(first_lobe, tree.clusters.size()):
		lobes.append(c)
	tree.backdrops.append({"center": Vector2(0, -260), "radius": 11.0, "art": &"brain", "tint": BRAIN, "clusters": lobes})
	# Beside the brain: Chaos swirls high on the sides, the Tome and the Wand on the forehead.
	for side in [-1.0, 1.0]:
		_swirl(tree, &"chaos", Vector2(side * 14.2, -265.5), 1.0, deg_to_rad(-55.0 * side), side, highway)
	_tome(tree, Vector2(-6.2, -249.5), veins)
	_wand(tree, Vector2(6.8, -250.2), 1.0, veins)
	# The face.
	var nose := _nose(tree, hub)
	for side in [-1.0, 1.0]:
		var orbit := _orbit(tree, Vector2(side * 7.5, -241), 3.7, side, highway, face)
		_eye(tree, Vector2(side * 7.5, -241), 2.0, side, orbit)
		_spiral(tree, &"ear", Vector2(side * 23.3, -235), 2.8, 0.9, 1.4, deg_to_rad(-30.0 if side < 0 else 210.0), side, highway)
		_hexagon(tree, &"force_field", Vector2(side * 19.8, -239.8), 1.4, side, highway)
		_chain(tree, &"cheekbone", [Vector2(side * 5.4, -231.4), Vector2(side * 7.8, -230.4), Vector2(side * 10.2, -230.2),
				Vector2(side * 12.6, -230.9)], Vector2(side * 14.6, -232.4), side, face)
		_icicles(tree, Vector2(side * 9.8, -228.2), side, veins)
		_molars(tree, Vector2(side * 8.2, -220.2), 1.3, side, veins)
		_chain(tree, &"jawbone", [Vector2(side * 19.5, -226), Vector2(side * 18.5, -222), Vector2(side * 17, -218.5),
				Vector2(side * 15, -215)], Vector2(side * 13, -212), side, highway)
		var sinus_onto: Array[int] = [nose[0]]
		_web(tree, &"sinus", Vector2(side * 3.3, -229.3), 1.5, side, sinus_onto)
		_chain(tree, &"voice" if side < 0 else &"windpipe", [Vector2(side * 4.5, -201.5), Vector2(side * 6.6, -199.4),
				Vector2(side * 8.0, -196.8)], Vector2(side * 8.6, -193.6), side, highway)
	_mouth(tree, Vector2(0, -214.5), Vector2(6.5, 3.2), veins, nose[-1])
	# The neck: a drop of Mana and a heart of Life either side of the artery.
	_drop(tree, Vector2(-6, -183), 2.2, highway)
	_heart(tree, Vector2(6, -183.5), 2.8, highway)
	return crown


## A cluster kind's INFO row (the head's, or another body part's layout).
static func _info(kind: StringName) -> Array:
	for table in [INFO, ArmLayout.INFO, TorsoLayout.INFO, HandLayout.INFO, LegLayout.INFO, FootLayout.INFO]:
		if table.has(kind):
			return table[kind]
	return []


## A new cluster record (its nodes get the current `attribute` and `region`); returns its index.
static func _cluster(tree: PassiveTree, kind: StringName, center: Vector2, radius: float, side: float) -> int:
	var info := _info(kind)
	tree.clusters.append({"id": kind, "name": info[0], "center": center, "radius": radius, "art": info[1],
			"tint": info[2], "flip": side < 0.0, "nodes": [], "end": -1, "attribute": attribute, "region": region})
	return tree.clusters.size() - 1


## A node in cluster `c`: size 0 small, 2 big (the end).
static func _node(tree: PassiveTree, c: int, pos: Vector2, size: int = 0) -> int:
	var cluster: Dictionary = tree.clusters[c]
	var info := _info(cluster.id)
	var id := tree._add_node(pos, cluster.attribute, cluster.region)
	var node: Dictionary = tree.nodes[id]
	node.kind = "cluster"
	node.cluster = c
	node.size = size
	node.icon = info[6]
	node.value = 0
	if size == 2:
		node.name = info[4]
		node.stat = info[5]
		cluster.end = id
	else:
		node.name = info[0]
		node.stat = info[3]
	cluster.nodes.append(id)
	return id


## A link inside a cluster: a thin vessel, bent by `bend` (body units to the
## left of a->b, i.e. along (b - a).orthogonal(), at the middle) if not 0.
static func _tie(tree: PassiveTree, a: int, b: int, bend: float = 0.0) -> void:
	tree._link(a, b)
	var p: Vector2 = tree.nodes[a].pos
	var q: Vector2 = tree.nodes[b].pos
	var points := PackedVector2Array([p])
	if absf(bend) > 0.01:
		var mid := (p + q) * 0.5 + (q - p).orthogonal().normalized() * bend
		for i in range(1, 8):
			var t := i / 8.0
			points.append(p.lerp(mid, t).lerp(mid.lerp(q, t), t))
	points.append(q)
	tree.link_curves[Vector2i(mini(a, b), maxi(a, b))] = {"points": points, "width": CLUSTER_LINK_WIDTH, "sinew": true}


## Ties cluster node `id` to the nearest node in `onto`.
static func _enter(tree: PassiveTree, id: int, onto: Array) -> void:
	_tie(tree, _nearest(tree, onto, tree.nodes[id].pos), id)


## Ties whichever of `ids` is closest to `onto` to its nearest node there.
static func _enter_best(tree: PassiveTree, ids: Array, onto: Array) -> void:
	var best_id: int = ids[0]
	var best_onto := _nearest(tree, onto, tree.nodes[best_id].pos)
	for id in ids:
		var near := _nearest(tree, onto, tree.nodes[id].pos)
		if tree.nodes[near].pos.distance_to(tree.nodes[id].pos) < tree.nodes[best_onto].pos.distance_to(tree.nodes[best_id].pos):
			best_id = id
			best_onto = near
	_tie(tree, best_onto, best_id)


## The nearest of `ids` to `point`.
static func _nearest(tree: PassiveTree, ids: Array, point: Vector2) -> int:
	var best: int = ids[0]
	for id in ids:
		if tree.nodes[id].pos.distance_to(point) < tree.nodes[best].pos.distance_to(point):
			best = id
	return best


## The unit vector from the node in `onto` nearest `center` out to `center`.
static func _away(tree: PassiveTree, center: Vector2, onto: Array) -> Vector2:
	return (center - tree.nodes[_nearest(tree, onto, center)].pos).normalized()


## The cerebrum: one big spiral (PoE 2's spirals) with an arm per entry in
## `arms` ([start angle in degrees, nodes to enter from, notable name,
## notable stat, notable icon]). Every arm starts on the rim at radius `r_out`
## and curls the same way, `turns` of a turn, in to radius `r_in`; a notable
## (a medium big node) halfway along, and all arms meet at the keystone in the
## middle (the cluster's big node).
static func _brain_spiral(tree: PassiveTree, center: Vector2, r_out: float, r_in: float, turns: float, arms: Array) -> void:
	var c := _cluster(tree, &"cerebrum", center, r_out + 1.0, 1.0)
	var keystone := _node(tree, c, center, 2)
	for arm in arms:
		var a0 := deg_to_rad(arm[0])
		var path: Array[Vector2] = []
		var length := 0.0
		for i in 101:
			var t := i / 100.0
			path.append(center + Vector2.from_angle(a0 + t * turns * TAU) * lerpf(r_out, r_in, t))
			if i > 0:
				length += path[i].distance_to(path[i - 1])
		var count := maxi(4, roundi(length / 2.4))  # Spread out, so the arms read as lines.
		var points := _along(path, count)
		var ids: Array[int] = []
		for k in points.size():
			var notable := k == int(points.size() / 2.0)
			var id := _node(tree, c, points[k], 1 if notable else 0)
			if notable:
				tree.nodes[id].name = arm[2]
				tree.nodes[id].stat = arm[3]
				tree.nodes[id].icon = arm[4]
			if k > 0:
				var chord := points[k].distance_to(points[k - 1])
				var radius := (points[k] - center).length()
				_tie(tree, ids[-1], id, chord * chord / (8.0 * maxf(radius, 0.5)))  # Bowed round the middle.
			ids.append(id)
		_tie(tree, ids[-1], keystone)
		_enter(tree, ids[0], arm[1])


## A ring round the big node (PoE 2's notables): `count` small nodes bowed
## outward round it; you come in on the ring and the big node hangs off the far
## side of it, so you go round to reach it.
static func _ring(tree: PassiveTree, kind: StringName, center: Vector2, r: float, count: int, side: float,
		onto: Array) -> void:
	var c := _cluster(tree, kind, center, r + 1.0, side)
	var toward := -_away(tree, center, onto)
	var ids: Array[int] = []
	for i in count:
		ids.append(_node(tree, c, center + toward.rotated(TAU * i / count) * r))
	for i in count:
		_tie(tree, ids[i], ids[(i + 1) % count], r * 0.15)
	var end := _node(tree, c, center, 2)
	_tie(tree, ids[int(count / 2.0)], end)
	_enter(tree, ids[0], onto)


## A hub with spokes (PoE 2): a small hub tied in from `onto`, `spokes` short
## spokes round it, the one pointing away from `onto` running on to the big node.
static func _hub(tree: PassiveTree, kind: StringName, center: Vector2, r: float, spokes: int, side: float,
		onto: Array) -> void:
	var c := _cluster(tree, kind, center, r * 1.8 + 1.0, side)
	var away := _away(tree, center, onto)
	var hub := _node(tree, c, center)
	for i in spokes:
		var id := _node(tree, c, center + away.rotated(TAU * i / spokes) * r)
		_tie(tree, hub, id)
		if i == 0:
			_tie(tree, id, _node(tree, c, center + away * r * 2.0, 2))
	_enter(tree, hub, onto)


## A triangle web (PoE 2), pointing down: a row of three under `top_mid`, two
## below, and the big node at the point; each node tied to its neighbours.
static func _web(tree: PassiveTree, kind: StringName, top_mid: Vector2, s: float, side: float, onto: Array) -> void:
	var c := _cluster(tree, kind, top_mid + Vector2(0, s * 0.87), s * 1.5 + 0.6, side)
	var rows: Array = []
	for r in 3:
		var row: Array[int] = []
		for k in 3 - r:
			row.append(_node(tree, c, top_mid + Vector2((k - (2 - r) * 0.5) * s, r * s * 0.87), 2 if r == 2 else 0))
		rows.append(row)
	for r in 3:
		for k in rows[r].size():
			if k + 1 < rows[r].size():
				_tie(tree, rows[r][k], rows[r][k + 1])
			if r < 2:
				if k < rows[r + 1].size():
					_tie(tree, rows[r][k], rows[r + 1][k])
				if k > 0:
					_tie(tree, rows[r][k], rows[r + 1][k - 1])
	_enter_best(tree, rows[0], onto)


## `count` points spread evenly along `path` (first and last included).
static func _along(path: Array[Vector2], count: int) -> Array[Vector2]:
	var length := 0.0
	for i in range(1, path.size()):
		length += path[i].distance_to(path[i - 1])
	var out: Array[Vector2] = [path[0]]
	var walked := 0.0
	var next := length / (count - 1)
	for i in range(1, path.size()):
		walked += path[i].distance_to(path[i - 1])
		if walked >= next - 0.001 and out.size() < count - 1:
			out.append(path[i])
			next += length / (count - 1)
	out.append(path[-1])
	return out


## The Tome (an open book): a spine up the middle, entered at its foot, the big
## node at its head; each page's edge runs out from the foot, up the side and
## back in over the top to the head.
static func _tome(tree: PassiveTree, center: Vector2, onto: Array) -> void:
	var c := _cluster(tree, &"tome", center, 3.0, 1.0)
	var foot := _node(tree, c, center + Vector2(0, 1.2))
	var head := _node(tree, c, center + Vector2(0, -1.2), 2)
	_tie(tree, foot, head)
	for s in [-1.0, 1.0]:
		var edge: Array[int] = [foot]
		for p in [Vector2(1.1, 1.5), Vector2(2.2, 1.2), Vector2(2.2, -1.2), Vector2(1.1, -1.6)]:
			edge.append(_node(tree, c, center + Vector2(s * p.x, p.y)))
		edge.append(head)
		for i in range(1, edge.size()):
			_tie(tree, edge[i - 1], edge[i])
	_enter(tree, foot, onto)


## The Wand: a straight shaft of nodes pointing up and in, the big node at its
## tip with short sparkle points round it.
static func _wand(tree: PassiveTree, center: Vector2, side: float, onto: Array) -> void:
	var c := _cluster(tree, &"wand", center, 3.0, side)
	var dir := Vector2(-0.4 * side, -0.92).normalized()
	var prev := -1
	var base := -1
	for d in [-2.6, -1.3, 0.0]:
		var id := _node(tree, c, center + dir * d)
		if prev >= 0:
			_tie(tree, prev, id)
		else:
			base = id
		prev = id
	var tip := center + dir * 1.4
	var end := _node(tree, c, tip, 2)
	_tie(tree, prev, end)
	for turn in [-75.0, 0.0, 75.0]:
		_tie(tree, end, _node(tree, c, tip + dir.rotated(deg_to_rad(turn)) * 1.15))
	_enter(tree, base, onto)


## Chaos: an S of two curls (out round one, in round the other), a big node in
## the eye of each curl, entered at the middle. `rot` turns the S.
static func _swirl(tree: PassiveTree, kind: StringName, center: Vector2, rr: float, rot: float, side: float,
		onto: Array) -> void:
	var c := _cluster(tree, kind, center, rr * 2.2 + 0.8, side)
	var a := center + Vector2(-rr, 0).rotated(rot)
	var b := center + Vector2(rr, 0).rotated(rot)
	var path: Array[Vector2] = []
	for i in 41:
		var t := i / 40.0
		path.append(a + Vector2.from_angle(lerpf(0.5 * PI, 2.0 * PI, t) + rot) * lerpf(0.45, 1.0, t) * rr)
	for i in range(1, 41):
		var t := i / 40.0
		path.append(b + Vector2.from_angle(lerpf(PI, -0.5 * PI, t) + rot) * lerpf(1.0, 0.45, t) * rr)
	var ids: Array[int] = []
	for p in _along(path, 7):
		ids.append(_node(tree, c, p))
	for i in range(1, ids.size()):
		_tie(tree, ids[i - 1], ids[i], 0.12 * rr * (1.0 if i <= 3 else -1.0))
	_tie(tree, ids[0], _node(tree, c, a, 2))
	_tie(tree, ids[-1], _node(tree, c, b, 2))
	_enter(tree, ids[3], onto)


## Rime: icicles hanging from a root node, straight spikes of different
## lengths; the longest, in the middle, ends in the big node.
static func _icicles(tree: PassiveTree, root_pos: Vector2, side: float, onto: Array) -> void:
	var c := _cluster(tree, &"rime", root_pos + Vector2(0, 1.4), 2.4, side)
	var root := _node(tree, c, root_pos)
	for spike in [[-0.45, 2.0], [0.0, 3.2], [0.45, 1.6]]:
		var dir := Vector2.DOWN.rotated(spike[0] * side)
		var steps := roundi(spike[1] / 1.1)
		var prev := root
		for k in steps:
			var big := 2 if spike[0] == 0.0 and k == steps - 1 else 0
			var id := _node(tree, c, root_pos + dir * spike[1] * (k + 1) / steps, big)
			_tie(tree, prev, id)
			prev = id
	_enter(tree, root, onto)


## Molars: a block of teeth, two rows of three from `top` outward, the big
## node at the outer bottom corner.
static func _molars(tree: PassiveTree, top: Vector2, s: float, side: float, onto: Array) -> void:
	var c := _cluster(tree, &"molars", top + Vector2(side * s, s * 0.55), 2.2, side)
	var grid := {}
	for row in 2:
		for col in 3:
			grid[Vector2i(col, row)] = _node(tree, c, top + Vector2(side * col * s, row * s * 1.1),
					2 if col == 2 and row == 1 else 0)
	for row in 2:
		for col in 3:
			if col < 2:
				_tie(tree, grid[Vector2i(col, row)], grid[Vector2i(col + 1, row)])
			if row < 1:
				_tie(tree, grid[Vector2i(col, row)], grid[Vector2i(col, row + 1)])
	_enter_best(tree, grid.values(), onto)


## Mana: a drop, its point up, the big node inside.
static func _drop(tree: PassiveTree, center: Vector2, r: float, onto: Array) -> void:
	var c := _cluster(tree, &"mana", center + Vector2(0, -0.6 * r), r * 1.6 + 0.8, 1.0)
	var ring: Array[int] = [_node(tree, c, center + Vector2(0, -2.0 * r))]
	for deg in [-20.0, 35.0, 90.0, 145.0, 200.0]:
		ring.append(_node(tree, c, center + Vector2.from_angle(deg_to_rad(deg)) * r))
	for i in ring.size():
		_tie(tree, ring[i], ring[(i + 1) % ring.size()], r * 0.08)
	_tie(tree, ring[3], _node(tree, c, center, 2))
	_enter_best(tree, ring, onto)


## Life: a heart (the heart curve), the big node inside, hanging off the dip at the top.
static func _heart(tree: PassiveTree, center: Vector2, r: float, onto: Array) -> void:
	var c := _cluster(tree, &"life", center, r * 1.2 + 0.8, 1.0)
	var s := r / 16.0
	var path: Array[Vector2] = []
	for k in 201:
		var t := TAU * k / 200.0
		var x := 16.0 * pow(sin(t), 3.0)
		var y := -(13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t))
		path.append(center + Vector2(x, y - 2.5) * s)
	var ring: Array[int] = []
	var points := _along(path, 11)
	points.pop_back()  # The same as the first: the curve is closed.
	for p in points:
		ring.append(_node(tree, c, p))
	for i in ring.size():
		_tie(tree, ring[i], ring[(i + 1) % ring.size()])
	_tie(tree, ring[0], _node(tree, c, center, 2))
	_enter_best(tree, ring, onto)


## Force Field: a hexagon shell (straight sides) round the big node, which
## hangs off the side opposite where you come in.
static func _hexagon(tree: PassiveTree, kind: StringName, center: Vector2, r: float, side: float, onto: Array) -> void:
	var c := _cluster(tree, kind, center, r + 1.0, side)
	var toward := -_away(tree, center, onto)
	var ids: Array[int] = []
	for i in 6:
		ids.append(_node(tree, c, center + toward.rotated(TAU * i / 6.0) * r))
	for i in 6:
		_tie(tree, ids[i], ids[(i + 1) % 6])
	_tie(tree, ids[3], _node(tree, c, center, 2))
	_enter(tree, ids[0], onto)


## The third eye (Jacob: a triangle round it): a triangle pointing up, corners
## and the middles of its sides, each corner tied in to the big eye. Returns
## {top, bottom}: the top corner and the middle of the bottom side.
static func _third_eye(tree: PassiveTree, center: Vector2, r: float) -> Dictionary:
	var c := _cluster(tree, &"third_eye", center, r + 1.0, 1.0)
	var corners: Array[int] = []
	for i in 3:
		corners.append(_node(tree, c, center + Vector2.from_angle(-PI * 0.5 + TAU * i / 3.0) * r))
	var middles: Array[int] = []
	for i in 3:
		var a: Vector2 = tree.nodes[corners[i]].pos
		var b: Vector2 = tree.nodes[corners[(i + 1) % 3]].pos
		var m := _node(tree, c, (a + b) * 0.5)
		_tie(tree, corners[i], m)
		_tie(tree, m, corners[(i + 1) % 3])
		middles.append(m)
	var eye := _node(tree, c, center, 2)
	for corner in corners:
		_tie(tree, corner, eye)
	return {"top": corners[0], "bottom": middles[1]}


## The eye socket: a ring of bone round the eye (bowed outward, no art so the
## eye shows), its big node at the bottom. Tied to the diamond outside and to
## the face veins inside. Returns the ring.
static func _orbit(tree: PassiveTree, center: Vector2, r: float, side: float, highway: Array[int], face: Array[int]) -> Array[int]:
	var c := _cluster(tree, &"orbit", center, r + 0.8, side)
	var ids: Array[int] = []
	for i in 8:
		ids.append(_node(tree, c, center + Vector2.from_angle(TAU * i / 8.0) * r, 2 if i == 2 else 0))
	for i in 8:
		_tie(tree, ids[i], ids[(i + 1) % 8], r * 0.1)
	_enter(tree, ids[4] if side < 0.0 else ids[0], highway)  # Outside.
	_enter(tree, ids[0] if side < 0.0 else ids[4], face)  # Inside.
	return ids


## The eye: a ring round the pupil (the big node), bowed outward, with straight
## spokes from every other ring node in to it (PoE 2's eye cluster); tied into
## the socket at both sides.
static func _eye(tree: PassiveTree, center: Vector2, radius: float, side: float, orbit: Array[int]) -> void:
	var c := _cluster(tree, &"eye", center, radius + 1.0, side)
	var ids: Array[int] = []
	for i in 6:
		ids.append(_node(tree, c, center + Vector2.from_angle(TAU * i / 6.0) * radius))
	for i in 6:
		_tie(tree, ids[i], ids[(i + 1) % 6], radius * 0.15)
	var end := _node(tree, c, center, 2)
	for i in range(1, 6, 2):
		_tie(tree, ids[i], end)
	_tie(tree, ids[0], orbit[0])
	_tie(tree, ids[3], orbit[4])


## A spiral from radius `r0` in to `r1` over `turns`, starting at angle `a0`;
## its end is the big node in the middle (the ear's cochlea).
static func _spiral(tree: PassiveTree, kind: StringName, center: Vector2, r0: float, r1: float, turns: float, a0: float,
		side: float, highway: Array[int]) -> void:
	var c := _cluster(tree, kind, center, r0 + 1.0, side)
	var length := 0.0
	var prev := center + Vector2.from_angle(a0) * r0
	var path: Array[Vector2] = [prev]
	for i in range(1, 201):
		var t := i / 200.0
		var p := center + Vector2.from_angle(a0 + side * t * turns * TAU) * lerpf(r0, r1, t)
		length += p.distance_to(prev)
		path.append(p)
		prev = p
	var count := maxi(3, roundi(length / 2.0))
	var ids: Array[int] = []
	var walked := 0.0
	var next := 0.0
	for i in path.size():
		if i > 0:
			walked += path[i].distance_to(path[i - 1])
		if walked >= next - 0.001 and ids.size() < count:
			ids.append(_node(tree, c, path[i]))
			next += length / (count - 1)
	for i in range(1, ids.size()):
		_tie(tree, ids[i - 1], ids[i], 0.3 * side)
	var end := _node(tree, c, center, 2)
	_tie(tree, ids[-1], end)
	_enter(tree, ids[0], highway)


## A short chain (a bone, the throat): small nodes along `points`, the big node
## at `end_pos`; the first one tied in from `onto`.
static func _chain(tree: PassiveTree, kind: StringName, points: Array, end_pos: Vector2, side: float, onto: Array[int]) -> void:
	var center := end_pos
	for p in points:
		center += p
	center /= points.size() + 1
	var c := _cluster(tree, kind, center, 2.6 if points.size() > 2 else 1.8, side)
	var ids: Array[int] = []
	for p in points:
		ids.append(_node(tree, c, p))
	ids.append(_node(tree, c, end_pos, 2))
	for i in range(1, ids.size()):
		_tie(tree, ids[i - 1], ids[i], 0.25 * side)
	_enter(tree, ids[0], onto)


## The nose: a short chain down from the hub to its big node at the tip.
## Returns its nodes, top first.
static func _nose(tree: PassiveTree, hub: int) -> Array[int]:
	var c := _cluster(tree, &"nose", Vector2(0, -228.5), 3.8, 1.0)
	var ids: Array[int] = [_node(tree, c, Vector2(0, -231.5)), _node(tree, c, Vector2(0, -227.5)),
			_node(tree, c, Vector2(0, -223.5), 2)]
	_tie(tree, hub, ids[0])
	_tie(tree, ids[0], ids[1])
	_tie(tree, ids[1], ids[2])
	return ids


## The mouth: lips round the big node, with the tongue (a node each side) from
## the corners in to it; the top lip tied to the nose tip, the corners to the face.
static func _mouth(tree: PassiveTree, center: Vector2, radii: Vector2, veins: Array[int], nose_tip: int) -> void:
	var c := _cluster(tree, &"mouth", center, 4.4, 1.0)  # Art kept small: the lips icon is a whole jaw.
	var ids: Array[int] = []
	for i in 8:
		var angle := TAU * i / 8.0
		ids.append(_node(tree, c, center + Vector2(cos(angle) * radii.x, sin(angle) * radii.y)))
	for i in 8:
		_tie(tree, ids[i], ids[(i + 1) % 8], 0.4)
	var end := _node(tree, c, center, 2)
	for corner in [0, 4]:
		var tongue := _node(tree, c, center.lerp(tree.nodes[ids[corner]].pos, 0.5))
		tree.nodes[tongue].name = "Tongue"
		tree.nodes[tongue].stat = "+5% rune cast speed (spoken runes)"
		tree.nodes[tongue].icon = &"tongue"
		_tie(tree, ids[corner], tongue)
		_tie(tree, tongue, end)
		_enter(tree, ids[corner], veins)
	_tie(tree, ids[6], nose_tip)  # Top lip.
