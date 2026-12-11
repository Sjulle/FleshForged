class_name FrostBloomTree
extends RefCounted
## Frost Bloom's tree, shaped like the skill (Jacob's drawing, 2026-12-11): a
## round centre with the start in the middle, and four ice wedges round it with
## seams between. A hub node on the centre's edge leads into each wedge; small
## nodes sit in the wedge, big nodes at its spiky outer edge.
## - Sections (top left): Fracture (more sections), then Fault Lines (the
##   shotgun), then Event Horizon (pull onto the borders).
## - Waves (top right): Second Verse (more layers), then Unspent Verses (missed
##   sections carry over to the next cast).
## - Frost (bottom right): Rime (freeze chance), Bite (damage), then Absolute Zero.
## - Reach (bottom left): Spread (radius), Chill (slow), then Glacier Line (cone).
## Tree space: the centre at (0, 0), y down. `numbers(tree)` turns the points
## spent into Frost Bloom's numbers.

## Wedge directions (degrees, counter-clockwise from the right).
const SECTIONS_AT := 135.0
const WAVES_AT := 45.0
const FROST_AT := 315.0
const REACH_AT := 225.0
const HUB_RADIUS := 0.72
const SMALL_RADIUS := 1.5
const BIG_RADIUS := 2.3
const CENTRE_RADIUS := 1.0
## Degrees: the seam left free either side of a wedge.
const SEAM := 7.0
## Per point. `sections` and `layers` count whole ones: stored as 0.01 so the
## tree screen's "%d" (x100) reads "+1".
const STAT_TEXT := {
	&"damage": "%d%% more damage",
	&"cast": "%d%% faster cast",
	&"sections": "+%d section",
	&"layers": "+%d wave further out",
	&"freeze": "%d%% chance to freeze",
	&"radius": "%d%% wider",
	&"chill": "Enemies hit are %d%% slower for 2 s",
}
const BIGS := [&"fault_lines", &"event_horizon", &"unspent_verses", &"absolute_zero", &"glacier_line"]


static func build() -> SkillTree:
	var tree := SkillTree.new()
	tree.skill = &"frost_bloom"
	tree.add(&"start", "Cold Script", SkillTree.Kind.START, Vector2.ZERO, 0, {}, &"",
			"Where it starts: the rune at the heart of the bloom. Grow into a wedge.")
	# Hubs on the centre's edge, one into each wedge.
	_small(tree, &"hub_sections", "Cold Core", _polar(SECTIONS_AT, HUB_RADIUS), 3, &"damage", 0.08)
	_small(tree, &"hub_waves", "Quick Script", _polar(WAVES_AT, HUB_RADIUS), 3, &"cast", 0.06)
	_small(tree, &"hub_frost", "Cold Core", _polar(FROST_AT, HUB_RADIUS), 3, &"damage", 0.08)
	_small(tree, &"hub_reach", "Quick Script", _polar(REACH_AT, HUB_RADIUS), 3, &"cast", 0.06)
	for hub: StringName in [&"hub_sections", &"hub_waves", &"hub_frost", &"hub_reach"]:
		tree.link(&"start", hub)
	# Sections: a straight line out.
	_small(tree, &"fracture", "Fracture", _polar(SECTIONS_AT, SMALL_RADIUS), 4, &"sections", 0.01)
	_big(tree, &"fault_lines", "Fault Lines", _polar(SECTIONS_AT, BIG_RADIUS),
			"The shotgun: an enemy across a border is hit by every section it touches.")
	_big(tree, &"event_horizon", "Event Horizon", _polar(SECTIONS_AT, BIG_RADIUS + 0.75),
			"Just before the burst, enemies are pulled onto the nearest border between sections.")
	tree.link(&"hub_sections", &"fracture")
	tree.link(&"fracture", &"fault_lines")
	tree.link(&"fault_lines", &"event_horizon")
	# Waves.
	_small(tree, &"second_verse", "Second Verse", _polar(WAVES_AT, SMALL_RADIUS), 2, &"layers", 0.01)
	_big(tree, &"unspent_verses", "Unspent Verses", _polar(WAVES_AT, BIG_RADIUS),
			"Every section that hit nothing comes back as an extra section on the next cast. That cast's own misses don't carry over.")
	tree.link(&"hub_waves", &"second_verse")
	tree.link(&"second_verse", &"unspent_verses")
	# Frost: two small nodes side by side.
	_small(tree, &"rime", "Rime", _polar(FROST_AT + 14.0, SMALL_RADIUS), 3, &"freeze", 0.05)
	_small(tree, &"bite", "Bite", _polar(FROST_AT - 14.0, SMALL_RADIUS), 3, &"damage", 0.08)
	_big(tree, &"absolute_zero", "Absolute Zero", _polar(FROST_AT, BIG_RADIUS),
			"+10% chance to freeze. A frozen enemy that is hit shatters: it takes 50% more, and ice shards hit every enemy in the two sections beside it for half the damage.")
	for id: StringName in [&"rime", &"bite"]:
		tree.link(&"hub_frost", id)
		tree.link(id, &"absolute_zero")
	# Reach.
	_small(tree, &"spread", "Spread", _polar(REACH_AT - 14.0, SMALL_RADIUS), 3, &"radius", 0.08)
	_small(tree, &"chill", "Chill", _polar(REACH_AT + 14.0, SMALL_RADIUS), 3, &"chill", 0.1)
	_big(tree, &"glacier_line", "Glacier Line", _polar(REACH_AT, BIG_RADIUS),
			"The sections are laid in a row ahead of you instead of round you: a long line of bursting ice. More sections, a longer line.")
	for id: StringName in [&"spread", &"chill"]:
		tree.link(&"hub_reach", id)
		tree.link(id, &"glacier_line")
	tree.stat_text = STAT_TEXT
	_silhouette(tree)
	return tree


## The bloom behind the nodes: the round centre (an iron ring band at its
## edge) and four wedges with seams between, their outer edges spiky like the
## ice. The Sections wedge reaches farther (Event Horizon sits out there).
static func _silhouette(tree: SkillTree) -> void:
	var disc := PackedVector2Array()
	var ring := PackedVector2Array()
	for i in 48:
		disc.append(_polar(i * 7.5, CENTRE_RADIUS * 1.1))
		ring.append(_polar(i * 7.5, CENTRE_RADIUS))
	ring.append(ring[0])
	for at: float in [SECTIONS_AT, WAVES_AT, FROST_AT, REACH_AT]:
		var outer := BIG_RADIUS + (0.95 if at == SECTIONS_AT else 0.4)
		var wedge := PackedVector2Array()
		var a0 := at - 45.0 + SEAM
		var a1 := at + 45.0 - SEAM
		var steps := 9
		for i in steps + 1:  # The spiky outer edge: points and notches.
			var a := lerpf(a0, a1, float(i) / steps)
			var spike := 0.0 if i % 2 == 0 else 0.45
			wedge.append(_polar(a, outer - 0.45 + spike - pow(absf(i - steps * 0.5) / (steps * 0.5), 2.0) * 0.8))  # Rounded ends, like the drawing.
		for i in steps + 1:  # The inner edge, round the centre.
			wedge.append(_polar(lerpf(a1, a0, float(i) / steps), CENTRE_RADIUS * 1.18))
		tree.shapes.append(wedge)
	tree.shapes.append(disc)
	tree.bands.append([ring, 18.0])


## Frost Bloom's numbers with the tree's points: sections, layers, radius,
## damage, cast (speed multiplier), freeze (chance), chill (slow), and the big
## nodes' flags (bools). With no tree, the base numbers.
static func numbers(tree: SkillTree) -> Dictionary:
	var n := FrostBloom.numbers()
	for big: StringName in BIGS:
		n[String(big)] = false
	if tree == null:
		return n
	n.sections += roundi(tree.stat(&"sections") * 100.0)
	n.layers += roundi(tree.stat(&"layers") * 100.0)
	n.damage *= 1.0 + tree.stat(&"damage")
	n.cast = 1.0 + tree.stat(&"cast")
	n.radius *= 1.0 + tree.stat(&"radius")
	n.freeze = tree.stat(&"freeze")
	n.chill = tree.stat(&"chill")
	for big: StringName in BIGS:
		n[String(big)] = tree.has(big)
	if n.absolute_zero:
		n.freeze += FrostBloom.ZERO_FREEZE
	return n


static func _small(tree: SkillTree, id: StringName, node_name: String, pos: Vector2, max_points: int,
		stat: StringName, amount: float) -> void:
	tree.add(id, node_name, SkillTree.Kind.SMALL, pos, max_points, {stat: amount})


static func _big(tree: SkillTree, id: StringName, node_name: String, pos: Vector2, text: String) -> void:
	tree.add(id, node_name, SkillTree.Kind.BIG, pos, 1, {}, id, text)


static func _polar(angle: float, radius: float) -> Vector2:
	var a := deg_to_rad(angle)
	return Vector2(cos(a), -sin(a)) * radius
