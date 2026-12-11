class_name EchoRuneTree
extends RefCounted
## Echo Rune's tree (Jacob, 2026-12-10), shaped like the rune stone: you start
## where the rune's two strokes meet in the middle of the stone. The strokes
## are the core (echo damage, duration, more echoes). Three cracks run out to
## the rim, one path each, and they mix (points permitting):
## - melee: big area (the echo's sweep and blasts wider, Shatter Ring, Aftershock);
## - spell: projectiles (Twin Echo, Rune Volley);
## - ranged: attack speed (Quickening Glyph, Resonance).
## A long crack winds off the top of the rune to Bound Rune (the rune follows
## you), the farthest node from the start (Jacob: it doesn't have to end a
## path, but it must be the farthest away).
## The echo starts at half the main skill's damage (Jacob: 50% less from the
## start); Deeper Cut wins it back. Points: the support pool.
## Tree space: the stone's middle at (0, 0), its rim about 3.2 out, y down.

const RIM := 3.2
const STAT_TEXT := {
	&"share": "+%d%% echo damage (of the main skill's hit)",
	&"duration": "+%d s duration",
	&"echoes": "+%d echo",
	&"range": "%d%% longer echo range",
	&"area": "%d%% wider echo sweeps and shockwaves",
	&"melee": "%d%% more melee echo damage",
	&"spell": "%d%% more spell echo damage",
	&"proj_speed": "%d%% faster echo projectiles",
	&"near_speed": "%d%% attack speed while you stand by the rune",
	&"delay": "Echoes follow %d%% sooner",
}
## Paths: [crack angle (degrees, counter-clockwise from the right), the core
## node it leaves from, three small nodes [id, name, stat, per point], and two
## big nodes [id, name, text]].
## The rune (jera) as two chevrons, hand placed: the upper one "<", the lower
## one ">", their inner ends meeting round the start in the middle.
const UPPER := [Vector2(-0.2, -1.5), Vector2(-1.0, -0.7), Vector2(-0.2, 0.1)]
const LOWER := [Vector2(0.2, -0.1), Vector2(1.0, 0.7), Vector2(0.2, 1.5)]
## Paths: [crack angle (degrees, counter-clockwise from the right, y down), the
## core node it leaves from, three small nodes [id, name, stat, per point], and
## two big nodes [id, name, text]]. An X of cracks: melee up-left, spell
## down-right, ranged down-left; Bound Rune's crack takes the upper right.
const PATHS := [
	[125.0, &"cut_a", [
			[&"m1", "Wide Fracture", &"area", 0.15],
			[&"m2", "Heavy Echo", &"melee", 0.1],
			[&"m3", "Wide Fracture", &"area", 0.15]],
		[&"shatter_ring", "Shatter Ring", "A melee echo becomes a shockwave all round the rune, twice as wide."],
		[&"aftershock", "Aftershock", "Every echo sends a shockwave round the rune 0.4 s later, at half the echo's damage."]],
	[305.0, &"cut_b", [
			[&"s1", "Swift Glyph", &"proj_speed", 0.12],
			[&"s2", "Arcane Echo", &"spell", 0.1],
			[&"s3", "Swift Glyph", &"proj_speed", 0.12]],
		[&"twin_echo", "Twin Echo", "Echoes throw their projectiles twice, fanned apart."],
		[&"rune_volley", "Rune Volley", "The rune's last echo bursts into 6 projectiles flying out all round it."]],
	[215.0, &"echo_more", [
			[&"r1", "Quick Hands", &"near_speed", 0.05],
			[&"r2", "Short Delay", &"delay", 0.15],
			[&"r3", "Quick Hands", &"near_speed", 0.05]],
		[&"quickening", "Quickening Glyph", "20% more attack speed while you stand within 4 m of the rune."],
		[&"resonance", "Resonance", "Each echo gives you 5% attack speed for 4 s, stacking up to 5 times."]],
]
## How far along its crack each path node sits (from the core node) and how
## far it zig-zags off it (cracks are jagged).
const PATH_STEPS := [0.55, 1.05, 1.55, 2.15, 3.2]
const ZIG := [0.14, -0.12, 0.12, -0.05, 0.08]
## The long crack to Bound Rune: off the top of the rune, up and along the rim
## (small 1-point nodes), Bound Rune at its end, the farthest node of all.
const BOUND_CRACK := [
	[Vector2(0.1, -2.05), "Drifting Mark", &"range", 0.1],
	[Vector2(0.6, -2.45), "Lingering Light", &"duration", 0.01],
	[Vector2(1.15, -2.6), "Drifting Mark", &"range", 0.1],
	[Vector2(1.7, -2.5), "Lingering Light", &"duration", 0.01],
	[Vector2(2.2, -2.75), "Drifting Mark", &"range", 0.1],
]
const BOUND_POS := Vector2(2.75, -3.25)


static func build() -> SkillTree:
	var tree := SkillTree.new()
	tree.skill = &"echo_rune"
	tree.add(&"start", "The Cut", SkillTree.Kind.START, Vector2.ZERO, 0, {}, &"",
			"Where the rune's two strokes meet. The echo starts at half the main skill's damage; cut deeper to win it back.")
	# The core, on the rune's strokes.
	tree.add(&"cut_a", "Deeper Cut", SkillTree.Kind.SMALL, UPPER[1], 3, {&"share": 0.05})
	tree.add(&"lasting", "Lasting Mark", SkillTree.Kind.SMALL, UPPER[0], 3, {&"duration": 0.01})
	tree.add(&"cut_b", "Deeper Cut", SkillTree.Kind.SMALL, LOWER[1], 3, {&"share": 0.05})
	tree.add(&"echo_more", "Second Echo", SkillTree.Kind.SMALL, LOWER[2], 3, {&"echoes": 0.01})
	tree.link(&"start", &"cut_a")
	tree.link(&"cut_a", &"lasting")
	tree.link(&"start", &"cut_b")
	tree.link(&"cut_b", &"echo_more")
	# The three paths.
	for path in PATHS:
		var from: Vector2 = tree.node(path[1]).pos
		var dir := Vector2(cos(deg_to_rad(path[0])), -sin(deg_to_rad(path[0])))
		var side := Vector2(-dir.y, dir.x)
		var prev: StringName = path[1]
		for k in 5:
			var pos: Vector2 = from + dir * PATH_STEPS[k] + side * ZIG[k]
			var info: Array = path[2][k] if k < 3 else path[k]
			if k < 3:
				tree.add(info[0], info[1], SkillTree.Kind.SMALL, pos, 3, {info[2]: info[3]})
			else:
				tree.add(info[0], info[1], SkillTree.Kind.BIG, pos, 1, {}, info[0], info[2])
			tree.link(prev, info[0])
			prev = info[0]
	# The long crack to Bound Rune.
	var prev := &"lasting"
	for k in BOUND_CRACK.size():
		var info: Array = BOUND_CRACK[k]
		var id := StringName("bound_%d" % k)
		tree.add(id, info[1], SkillTree.Kind.SMALL, info[0], 1, {info[2]: info[3]})
		tree.link(prev, id)
		prev = id
	tree.add(&"bound_rune", "Bound Rune", SkillTree.Kind.BIG, BOUND_POS, 1, {}, &"bound_rune",
			"The rune comes with you: it slides along the ground at your side instead of staying where it was carved.")
	tree.link(prev, &"bound_rune")
	tree.stat_text = STAT_TEXT
	_silhouette(tree)
	return tree


## Behind the nodes: the stone (a chipped disc), the rune cut into it (wide
## bands) and the cracks (thin bands) along the paths.
static func _silhouette(tree: SkillTree) -> void:
	var stone := PackedVector2Array()
	for i in 72:
		var a := TAU * i / 72.0
		var chip := 1.0 + 0.035 * sin(a * 7.0 + 1.3) + 0.025 * sin(a * 13.0)
		stone.append(Vector2(cos(a), sin(a)) * RIM * chip)
	tree.shapes.append(stone)
	tree.bands.append([PackedVector2Array(UPPER), 30.0])
	tree.bands.append([PackedVector2Array(LOWER), 30.0])
	for path in PATHS:
		var crack := PackedVector2Array([tree.node(path[1]).pos])
		for k in 3:
			crack.append(tree.node(path[2][k][0]).pos)
		for k in 2:
			crack.append(tree.node(path[3 + k][0]).pos)
		tree.bands.append([crack, 8.0])
	var bound := PackedVector2Array([tree.node(&"lasting").pos])
	for k in BOUND_CRACK.size():
		bound.append(BOUND_CRACK[k][0])
	bound.append(BOUND_POS)
	tree.bands.append([bound, 6.0])
## Echo Rune's numbers with the tree's points: share (of the main skill's
## damage), duration (s), echoes, range (m), delay (s), area, melee, spell,
## proj_speed (multipliers), near_speed (attack speed by the rune), and the big
## nodes' flags.
static func numbers(tree: SkillTree) -> Dictionary:
	var n := {
		"share": EchoRune.DAMAGE_SHARE,
		"duration": EchoRune.DURATION,
		"echoes": EchoRune.ECHOES,
		"range": EchoRune.RANGE,
		"delay": EchoRune.ECHO_DELAY,
		"area": 1.0,
		"melee": 1.0,
		"spell": 1.0,
		"proj_speed": 1.0,
		"near_speed": 0.0,
	}
	for flag in [&"shatter_ring", &"aftershock", &"twin_echo", &"rune_volley", &"quickening", &"resonance", &"bound_rune"]:
		n[String(flag)] = tree != null and tree.has(flag)
	if tree == null:
		return n
	n.share += tree.stat(&"share")
	n.duration += roundf(tree.stat(&"duration") * 100.0)
	n.echoes += roundi(tree.stat(&"echoes") * 100.0)
	n.range *= 1.0 + tree.stat(&"range")
	n.delay *= maxf(1.0 - tree.stat(&"delay"), 0.2)
	n.area += tree.stat(&"area")
	n.melee += tree.stat(&"melee")
	n.spell += tree.stat(&"spell")
	n.proj_speed += tree.stat(&"proj_speed")
	n.near_speed = tree.stat(&"near_speed")
	return n

