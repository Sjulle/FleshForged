class_name LifeFlaskTree
extends RefCounted
## Life Flask's tree (Jacob, 2026-12-11), shaped like the flask: you start at
## the cork; three generic small nodes run down the neck (flask effect, blood
## leech, quicker heal). In the body it splits two ways, each to a choice of
## four big nodes; only one per side can be taken (SkillTree groups), so with
## the points you can have one defensive and one offensive.
## Every choice but Life reads "Remove base flask effect" and adds its buff
## while drinking; Life is the only one that adds to the base (Jacob: Life
## alone heals 20 + 20; Life with a removing choice keeps Life's 20).
## Tree space: the body's middle at (0, BODY_Y), y down.

const BODY_Y := 0.7
const BODY_RADIUS := 2.5
const CHOICE_RADIUS := 2.05
const NECK_HALF := 0.5
const NECK_TOP := -3.7
const STAT_TEXT := {
	&"effect": "%d%% increased flask effect",
	&"fill": "%d%% increased blood leech (fill per kill)",
	&"quick": "The heal lands %d%% faster",
	&"duration": "%d%% longer flask buffs",
}
## Choices: [id, name, text, screen angle on the body (degrees, clockwise from
## the right, y down)]. Defensive left, offensive right.
const DEFENSIVE := [
	[&"flask_armour", "Iron Draught", "Remove base flask effect. While drinking: 40% increased armour."],
	[&"flask_evasion", "Shadow Draught", "Remove base flask effect. While drinking: 40% increased evasion."],
	[&"flask_ff", "Warding Draught", "Remove base flask effect. While drinking: +30 force field."],
	[&"flask_life", "Life", "Adds to the base flask effect: heals 20 more life. Its heal stays even if a choice on the other side removes the base effect."],
]
const OFFENSIVE := [
	[&"flask_projectile", "Splitting Draught", "Remove base flask effect. While drinking: +1 projectile."],
	[&"flask_area", "Swelling Draught", "Remove base flask effect. While drinking: 25% increased area of effect."],
	[&"flask_damage", "Rage Draught", "Remove base flask effect. While drinking: 30% increased damage."],
	[&"flask_mana", "Mana", "Remove base flask effect. It becomes a mana flask: restores 40% of maximum mana."],
]
const LEFT_ANGLES := [184.0, 158.0, 132.0, 106.0]
const RIGHT_ANGLES := [-4.0, 22.0, 48.0, 74.0]
const FLAGS := [&"flask_armour", &"flask_evasion", &"flask_ff", &"flask_life",
		&"flask_projectile", &"flask_area", &"flask_damage", &"flask_mana"]


static func build() -> SkillTree:
	var tree := SkillTree.new()
	tree.skill = &"life_flask"
	tree.add(&"start", "The Cork", SkillTree.Kind.START, Vector2(0, -3.35), 0, {}, &"",
			"Kills drain blood into the flask; when it's full and your life falls under half, you drink it. Heals 20 life.")
	# The neck: generic.
	tree.add(&"potency", "Potency", SkillTree.Kind.SMALL, Vector2(0, -2.7), 3, {&"effect": 0.1})
	tree.add(&"leech", "Blood Leech", SkillTree.Kind.SMALL, Vector2(0, -2.05), 3, {&"fill": 0.15})
	tree.add(&"quick", "Thin Blood", SkillTree.Kind.SMALL, Vector2(0, -1.4), 3, {&"quick": 0.25})
	tree.link(&"start", &"potency")
	tree.link(&"potency", &"leech")
	tree.link(&"leech", &"quick")
	# The two ways: two small nodes each into the body, then the choices.
	_side(tree, -1.0, [["Lingering Draught", &"duration", 0.15], ["Thick Blood", &"effect", 0.08]], DEFENSIVE, LEFT_ANGLES, &"defensive")
	_side(tree, 1.0, [["Potency", &"effect", 0.1], ["Blood Leech", &"fill", 0.1]], OFFENSIVE, RIGHT_ANGLES, &"offensive")
	tree.stat_text = STAT_TEXT
	_silhouette(tree)
	return tree


static func _side(tree: SkillTree, sign: float, smalls: Array, choices: Array, angles: Array, group: StringName) -> void:
	var prefix := "def" if sign < 0.0 else "off"
	var spots := [Vector2(0.75 * sign, -0.75), Vector2(0.95 * sign, 0.45)]
	var prev := &"quick"
	for k in 2:
		var id := StringName("%s_%d" % [prefix, k])
		var info: Array = smalls[k]
		tree.add(id, info[0], SkillTree.Kind.SMALL, spots[k], 3, {info[1]: info[2]})
		tree.link(prev, id)
		prev = id
	for k in choices.size():
		var choice: Array = choices[k]
		var a := deg_to_rad(angles[k])
		var node := tree.add(choice[0], choice[1], SkillTree.Kind.BIG,
				Vector2(cos(a), sin(a)) * CHOICE_RADIUS + Vector2(0, BODY_Y), 1, {}, choice[0], choice[2])
		node.group = group
		tree.link(prev, choice[0])


## Behind the nodes: the flask (a round body under a narrow neck), the cork
## band on top, the blood line across the body.
static func _silhouette(tree: SkillTree) -> void:
	var flask := PackedVector2Array()
	var join := asin(NECK_HALF / BODY_RADIUS)  # Where the neck meets the body.
	flask.append(Vector2(-NECK_HALF, NECK_TOP))
	flask.append(Vector2(NECK_HALF, NECK_TOP))
	var steps := 60
	for i in steps + 1:  # Round the body from the neck's right side, clockwise.
		var a := -PI * 0.5 + join + (TAU - 2.0 * join) * i / steps
		flask.append(Vector2(cos(a), sin(a)) * BODY_RADIUS + Vector2(0, BODY_Y))
	tree.shapes.append(flask)
	tree.bands.append([PackedVector2Array([Vector2(-NECK_HALF - 0.12, NECK_TOP + 0.15), Vector2(NECK_HALF + 0.12, NECK_TOP + 0.15)]), 26.0])
	var line := PackedVector2Array()
	for i in 17:
		var x := lerpf(-BODY_RADIUS * 0.93, BODY_RADIUS * 0.93, i / 16.0)
		line.append(Vector2(x, BODY_Y - 0.55 + 0.06 * sin(i * 1.3)))
	tree.bands.append([line, 6.0])


## Life Flask's numbers with the tree's points: effect (multiplier), fill (per
## kill, 0..1), heal (life), heal_time (s), duration (buff s), the choices'
## flags, and mods (Stats modifiers while drinking).
static func numbers(tree: SkillTree) -> Dictionary:
	var n := {
		"effect": 1.0,
		"fill": LifeFlask.FILL_PER_KILL,
		"heal": LifeFlask.HEAL,
		"heal_time": LifeFlask.HEAL_TIME,
		"duration": LifeFlask.BUFF_TIME,
		"mana": 0.0,
		"ff": 0.0,
		"mods": [],
	}
	for flag in FLAGS:
		n[String(flag)] = tree != null and tree.has(flag)
	if tree != null:
		n.effect += tree.stat(&"effect")
		n.fill *= 1.0 + tree.stat(&"fill")
		n.heal_time = maxf(LifeFlask.HEAL_TIME * (1.0 - tree.stat(&"quick")), 0.3)
		n.duration *= 1.0 + tree.stat(&"duration")
	var removed := false
	var mods: Array = []
	var e: float = n.effect
	if n.flask_armour:
		mods.append(Stats.mod(&"armour", Stats.Kind.INCREASED, 40.0 * e, "Iron Draught"))
	if n.flask_evasion:
		mods.append(Stats.mod(&"evasion", Stats.Kind.INCREASED, 40.0 * e, "Shadow Draught"))
	if n.flask_ff:
		n.ff = 30.0 * e
		mods.append(Stats.mod(&"max_ff", Stats.Kind.FLAT, n.ff, "Warding Draught"))
	if n.flask_projectile:
		mods.append(Stats.mod(&"projectiles", Stats.Kind.FLAT, 1.0, "Splitting Draught"))
	if n.flask_area:
		mods.append(Stats.mod(&"area_of_effect", Stats.Kind.INCREASED, 25.0 * e, "Swelling Draught"))
	if n.flask_damage:
		mods.append(Stats.mod(&"damage", Stats.Kind.INCREASED, 30.0 * e, "Rage Draught"))
	if n.flask_mana:
		n.mana = 0.4 * e
	for flag in [&"flask_armour", &"flask_evasion", &"flask_ff", &"flask_projectile", &"flask_area", &"flask_damage", &"flask_mana"]:
		removed = removed or n[String(flag)]
	n.heal = (0.0 if removed else LifeFlask.HEAL) + (LifeFlask.HEAL if n.flask_life else 0.0)
	n.heal *= e
	n.mods = mods
	return n
