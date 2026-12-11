class_name FireballTree
extends RefCounted
## Fireball's tree, shaped like the fireball (Jacob's sketch): you start at the
## tip of the tail (bottom right) and climb one of three strands into the ball;
## the ball is a rounded ring of nodes; spikes stand all round it, each with
## two base nodes (shared with the next spike) and a big node at its tip. The
## farther a spike is from where the strands come in, the stronger its tip.
## Tree space: the ball's centre at (0, 0), its ring about 1 out, y down.
## `numbers(tree)` turns the points spent into Fireball's numbers.

## Ring nodes, by angle (degrees, counter-clockwise from the right, as on a
## clock face seen normally): [angle, name, stat, per point].
const RING := [
	[0.0, "Wide Blast", &"radius", 0.08],
	[45.0, "Searing Panes", &"splash", 0.12],
	[90.0, "Hot Core", &"damage", 0.08],
	[135.0, "Slow Burn", &"burn", 0.15],
	[180.0, "Quick Ignition", &"cast", 0.06],
	[225.0, "Searing Panes", &"splash", 0.12],
	[270.0, "Hot Core", &"damage", 0.08],
	[315.0, "Velocity", &"speed", 0.10],
]
## Spike tips from the right round the top to the lower left (20..240 degrees):
## [id, name, text]. Ordered by angle; their strength follows their distance
## from the strands (the right and the lower left are near, the top left far).
const TIPS := [
	[&"jet", "Jet", "The fireball flies 40% faster and hits 15% harder."],
	[&"afterburn", "Afterburn", "Enemies it hurts keep burning: half the hit again as fire over 3 s."],
	[&"fragmentation", "Fragmentation", "The burst flings 4 glass pieces, each hitting an enemy close by for a quarter of the damage."],
	[&"split", "Split", "The burst throws 2 smaller fireballs onward, at half the damage."],
	[&"overcharge", "Overcharge", "A bigger, slower ball: double burst damage and a 30% wider blast."],
	[&"chain", "Chain", "Every enemy the burst kills throws a new fireball at the next enemy (up to 3 in a row)."],
	[&"implosion", "Implosion", "Just before the burst, enemies close by are pulled into it."],
	[&"burning_ground", "Burning Ground", "The fires left on the scorch burn enemies standing in them for 2 s."],
	[&"pierce", "Pierce", "The fireball burns through the first enemy and bursts on the next one."],
	[&"heat_trail", "Heat Trail", "The glass tail scorches enemies it passes, once each."],
]
## Spike base nodes, cycling: [name, stat, per point].
const VALLEYS := [
	["Ember", &"damage", 0.05],
	["Reach", &"radius", 0.05],
	["Smoulder", &"burn", 0.08],
	["Shard", &"splash", 0.08],
]
const TIP_FROM := 20.0
const TIP_TO := 240.0
const TIP_RADIUS := 2.35
const TIP_JITTER := [0.1, -0.12, 0.22, 0.0, -0.08, 0.25, -0.05, 0.15, 0.05, -0.1]  # Ragged, like flames.
const VALLEY_RADIUS := 1.5
## The tail: the start, and the ring nodes (by angle) its three strands come into.
const START := Vector2(2.3, 3.1)
const STRANDS := [
	[270.0, ["Hot Core", &"damage", 0.08], ["Quick Ignition", &"cast", 0.06]],
	[315.0, ["Hot Core", &"damage", 0.08], ["Velocity", &"speed", 0.10]],
	[0.0, ["Hot Core", &"damage", 0.08], ["Wide Blast", &"radius", 0.08]],
]
## Where the strand nodes sit (two per strand, from the start inward): spread
## so the three strands read apart.
const STRAND_POS := [
	[Vector2(1.25, 2.55), Vector2(0.55, 1.85)],
	[Vector2(1.75, 2.25), Vector2(1.25, 1.6)],
	[Vector2(2.15, 1.95), Vector2(1.75, 1.05)],
]
const STAT_TEXT := {
	&"damage": "%d%% more damage",
	&"splash": "%d%% more splash damage",
	&"radius": "%d%% wider blast",
	&"cast": "%d%% faster cast",
	&"speed": "%d%% faster fireball",
	&"burn": "%d%% more burning damage",
}


static func build() -> SkillTree:
	var tree := SkillTree.new()
	tree.skill = &"fireball"
	tree.add(&"start", "Ignition Cell", SkillTree.Kind.START, START, 0, {}, &"",
			"Where it starts: the cell in the palm. Climb the tail into the ball.")
	# The ring.
	for entry in RING:
		var angle: float = entry[0]
		_small(tree, _ring_id(angle), entry[1], _on_ring(angle), 3, entry[2], entry[3])
	for i in RING.size():
		tree.link(_ring_id(RING[i][0]), _ring_id(RING[(i + 1) % RING.size()][0]))
	# The strands.
	for s in STRANDS.size():
		var strand: Array = STRANDS[s]
		var prev := &"start"
		for k in 2:
			var id := StringName("strand_%d_%d" % [s, k])
			var info: Array = strand[k + 1]
			_small(tree, id, info[0], STRAND_POS[s][k], 3, info[1], info[2])
			tree.link(prev, id)
			prev = id
		tree.link(prev, _ring_id(strand[0]))
	# Spikes: base nodes between the tips (and one at each end), tips beyond.
	var step := (TIP_TO - TIP_FROM) / (TIPS.size() - 1)
	for v in TIPS.size() + 1:
		var angle := TIP_FROM + (v - 0.5) * step
		var info: Array = VALLEYS[v % VALLEYS.size()]
		var id := StringName("base_%d" % v)
		_small(tree, id, info[0], _polar(angle, VALLEY_RADIUS), 1, info[1], info[2])
		tree.link(id, _ring_id(_nearest_ring(angle)))
	for t in TIPS.size():
		var angle := TIP_FROM + t * step
		var tip: Array = TIPS[t]
		tree.add(tip[0], tip[1], SkillTree.Kind.BIG, _polar(angle, TIP_RADIUS + TIP_JITTER[t]), 1, {}, tip[0], tip[2])
		tree.link(tip[0], StringName("base_%d" % t))
		tree.link(tip[0], StringName("base_%d" % (t + 1)))
	tree.stat_text = STAT_TEXT
	_silhouette(tree)
	return tree


## The fireball's shape behind the nodes: spikes, the tail bending past the
## start, and the ball with its iron ring band.
static func _silhouette(tree: SkillTree) -> void:
	var step := (TIP_TO - TIP_FROM) / (TIPS.size() - 1)
	for t in TIPS.size():
		var a0 := TIP_FROM + (t - 0.5) * step
		var tip: Vector2 = tree.node(TIPS[t][0]).pos
		tree.shapes.append(PackedVector2Array([_on_ring(a0) * 0.9, tip + tip.normalized() * 0.35, _on_ring(a0 + step) * 0.9]))
	# The tail: from the ball's lower right to past the start, its edges
	# bowing out round the three strands.
	var tail := PackedVector2Array()
	var start := START + Vector2(0.35, 0.35)
	var a := _on_ring(262.0) * 1.15
	var b := _on_ring(8.0) * 1.15
	for i in 13:
		var t := i / 12.0
		tail.append(a.lerp(start, t) + Vector2(-0.3, 0.25) * sin(PI * t))
	for i in 13:
		var t := 1.0 - i / 12.0
		tail.append(b.lerp(start, t) + Vector2(0.45, -0.15) * sin(PI * t))
	tree.shapes.append(tail)
	var ball := PackedVector2Array()
	var ring := PackedVector2Array()
	for i in 64:
		ball.append(_on_ring(i * 360.0 / 64.0) * 1.22)
		ring.append(_on_ring(i * 360.0 / 64.0))
	ring.append(ring[0])
	tree.shapes.append(ball)
	tree.bands.append([ring, 22.0])


## Fireball's numbers with the tree's points: damage, splash_damage,
## splash_radius, speed, cast (speed multiplier), burn (multiplier), and the
## big nodes' flags (bools).
static func numbers(tree: SkillTree) -> Dictionary:
	var n := {
		"damage": Fireball.DAMAGE,
		"splash_damage": Fireball.SPLASH_DAMAGE,
		"splash_radius": Fireball.SPLASH_RADIUS,
		"speed": Fireball.SPEED,
		"cast": 1.0,
		"burn": 1.0,
	}
	if tree == null:
		return n
	var damage := 1.0 + tree.stat(&"damage")
	n.damage *= damage
	n.splash_damage *= damage * (1.0 + tree.stat(&"splash"))
	n.splash_radius *= 1.0 + tree.stat(&"radius")
	n.speed *= 1.0 + tree.stat(&"speed")
	n.cast = 1.0 + tree.stat(&"cast")
	n.burn = 1.0 + tree.stat(&"burn")
	for tip in TIPS:
		n[String(tip[0])] = tree.has(tip[0])
	if n.jet:
		n.speed *= 1.4
		n.damage *= 1.15
		n.splash_damage *= 1.15
	if n.overcharge:
		n.speed *= 0.7
		n.damage *= 2.0
		n.splash_damage *= 2.0
		n.splash_radius *= 1.3
	return n


static func _small(tree: SkillTree, id: StringName, node_name: String, pos: Vector2, max_points: int,
		stat: StringName, amount: float) -> void:
	tree.add(id, node_name, SkillTree.Kind.SMALL, pos, max_points, {stat: amount})


static func _ring_id(angle: float) -> StringName:
	return StringName("ring_%d" % roundi(angle))


## A point on the ring: a rounded square (Jacob's sketch), about 1 out.
static func _on_ring(angle: float) -> Vector2:
	var a := deg_to_rad(angle)
	var c := absf(cos(a))
	var s := absf(sin(a))
	var r := 1.0 / pow(pow(c, 4.0) + pow(s, 4.0), 0.25)
	return Vector2(cos(a), -sin(a)) * r


static func _polar(angle: float, radius: float) -> Vector2:
	var a := deg_to_rad(angle)
	return Vector2(cos(a), -sin(a)) * radius


static func _nearest_ring(angle: float) -> float:
	var best: float = RING[0][0]
	for entry in RING:
		if absf(angle_difference(deg_to_rad(angle), deg_to_rad(entry[0]))) < absf(angle_difference(deg_to_rad(angle), deg_to_rad(best))):
			best = entry[0]
	return best
