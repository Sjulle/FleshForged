class_name ItemGen
extends RefCounted
## Makes real items (Jacob, 2026-12-10: loot with stats, then tiers).
## - **Base lines and versions** (Jacob: bases upgrade every 20 levels): each
##   line (a sword, an armour helmet ...) has 5 versions with their own names,
##   unlocked at item level 1 / 20 / 40 / 60 / 80; the base stats grow with the
##   version (VERSION_SCALE). Every unlocked version of every line has the same
##   chance to drop (Jacob: more bases at high level, so each is rarer).
## - **Armour pieces** (helmet, chest, gloves, boots, shield) come in an armour,
##   an evasion and a force field line (Jacob). Their base stat is a line of
##   that defence; weapons have a damage range; wands a spell damage line.
## - **Affix tiers** (Jacob: every 10 levels a tier): 10 tiers, T1 best. Item
##   level 90+ can roll T1, 80-89 up to T2 ... 1-9 only T10; a better tier is
##   TIER_ODDS as likely as the one below (Jacob: rarer). Each affix's values run
##   from its T10 low to its T1 high in 10 bands.
## - Prefixes (life, mana, force field, damage) and suffixes (attributes,
##   regen, speeds, area, light): magic 1 + 1, rare 2 + 2 (design doc: magic 2
##   lines, rare 4).
## - Uniques: dummies with no stats yet (Jacob).
## All numbers are placeholders to tune.

const IRON := Color(0.72, 0.7, 0.66)
const BLOOD := Color(0.78, 0.32, 0.28)
const BRASS := Color(0.86, 0.7, 0.42)
const FLESH := Color(0.88, 0.62, 0.55)
const BONE := Color(0.9, 0.84, 0.7)
const SICK := Color(0.62, 0.8, 0.5)
const COLD := Color(0.6, 0.8, 1.0)
const LEATHER := Color(0.7, 0.5, 0.36)

## The average weapon damage the attack skills were tuned for (Cleave 20): a
## weapon of this average leaves them as they are.
const WEAPON_REFERENCE := 20.0
## Item level each base version unlocks at.
const VERSION_LEVELS := [1, 20, 40, 60, 80]
## Base stats of each version vs the first (like monster life at its level:
## 1 + 12% a level, at 1 / 20 / 40 / 60 / 80).
const VERSION_SCALE := [1.0, 3.3, 5.7, 8.1, 10.5]
const TIERS := 10
## A tier is this likely compared with the one below it.
const TIER_ODDS := 0.7
## An affix's T1 high = its T10 high x this (x FLAT_TOP for movement speed / light radius).
const TIER_TOP := 4.6
const FLAT_TOP := 1.9
## Rarity chances (unique, then rare grows with the area level; magic; the rest normal).
const UNIQUE_CHANCE := 0.01
const RARE_CHANCE := 0.08
const RARE_PER_LEVEL := 0.001
const MAGIC_CHANCE := 0.3
## Prefixes and suffixes per rarity.
const SPLIT := {ItemData.Rarity.MAGIC: 1, ItemData.Rarity.RARE: 2}

## Base lines. names: the 5 versions. tags pick the affixes. Weapons: damage
## (version 1). Armour pieces: defence (&"armour", &"evasion", &"ff") and def
## (version 1 value). Wands: their spell damage line grows by version.
const LINES := [
	{"names": ["Notched Sword", "Butcher's Blade", "Flensing Sword", "Marrow Edge", "Ossuary Blade"],
			"slot": ItemData.SlotType.MAIN_HAND, "size": Vector2i(1, 3), "icon": &"broadsword", "color": IRON,
			"weapon": &"sword", "damage": Vector2(16, 24), "tags": ["sword", "attack", "melee"]},
	{"names": ["Bone Saw", "Rib Saw", "Gristle Saw", "Amputator", "Surgeon's Mercy"],
			"slot": ItemData.SlotType.MAIN_HAND, "size": Vector2i(1, 3), "icon": &"bone-knife", "color": BONE,
			"weapon": &"sword", "damage": Vector2(13, 27), "tags": ["sword", "attack", "melee"]},
	{"names": ["Cleaver Axe", "Hewing Axe", "Carcass Axe", "Spine Splitter", "Gravecutter"],
			"slot": ItemData.SlotType.MAIN_HAND, "size": Vector2i(2, 3), "icon": &"battered-axe", "color": IRON,
			"weapon": &"axe", "damage": Vector2(16, 34), "tags": ["axe", "attack", "melee"]},
	{"names": ["Butcher Axe", "Hook Axe", "Flesh Reaver", "Sinew Ripper", "Headsman's Hunger"],
			"slot": ItemData.SlotType.MAIN_HAND, "size": Vector2i(2, 3), "icon": &"battle-axe", "color": BLOOD,
			"weapon": &"axe", "damage": Vector2(19, 29), "tags": ["axe", "attack", "melee"]},
	{"names": ["Sinew Bow", "Tendon Bow", "Gut-Strung Bow", "Nerve Bow", "Veinsong Bow"],
			"slot": ItemData.SlotType.MAIN_HAND, "size": Vector2i(2, 3), "icon": &"pocket-bow", "color": FLESH,
			"weapon": &"bow", "damage": Vector2(14, 26), "tags": ["bow", "attack"]},
	{"names": ["Rib Recurve", "Spine Recurve", "Ossified Recurve", "Marrow Recurve", "Cathedral Recurve"],
			"slot": ItemData.SlotType.MAIN_HAND, "size": Vector2i(2, 3), "icon": &"bow-string", "color": BONE,
			"weapon": &"bow", "damage": Vector2(17, 23), "tags": ["bow", "attack"]},
	{"names": ["Crystal Wand", "Shard Wand", "Prism Wand", "Lattice Wand", "Singularity Wand"],
			"slot": ItemData.SlotType.MAIN_HAND, "size": Vector2i(1, 3), "icon": &"crystal-wand", "color": COLD,
			"weapon": &"wand", "tags": ["wand", "caster"]},
	{"names": ["Finger Wand", "Knuckle Wand", "Phalanx Wand", "Ossein Wand", "Saint's Finger"],
			"slot": ItemData.SlotType.MAIN_HAND, "size": Vector2i(1, 3), "icon": &"fairy-wand", "color": BONE,
			"weapon": &"wand", "tags": ["wand", "caster"]},
	# Shields.
	{"names": ["Riveted Shield", "Iron Tower", "Bone Bulwark", "Spine Wall", "Ossuary Gate"],
			"slot": ItemData.SlotType.OFF_HAND, "size": Vector2i(2, 2), "icon": &"checked-shield", "color": IRON,
			"defence": &"armour", "def": 25, "tags": ["shield", "armour"]},
	{"names": ["Rose Buckler", "Hide Buckler", "Skin Targe", "Sinew Targe", "Nightskin Buckler"],
			"slot": ItemData.SlotType.OFF_HAND, "size": Vector2i(2, 2), "icon": &"rosa-shield", "color": LEATHER,
			"defence": &"evasion", "def": 25, "tags": ["shield", "armour"]},
	{"names": ["Wire Ward", "Coil Ward", "Field Disc", "Lattice Ward", "Aegis Core"],
			"slot": ItemData.SlotType.OFF_HAND, "size": Vector2i(2, 2), "icon": &"shieldcomb", "color": COLD,
			"defence": &"ff", "def": 5, "tags": ["shield", "armour"]},
	# Helmets.
	{"names": ["Rusted Visor", "Iron Sallet", "Riveted Helm", "Bone-Plate Helm", "Ossuary Helm"],
			"slot": ItemData.SlotType.HELMET, "size": Vector2i(2, 2), "icon": &"visored-helm", "color": IRON,
			"defence": &"armour", "def": 15, "tags": ["helmet", "armour"]},
	{"names": ["Leather Hood", "Stitched Cowl", "Skin Mask", "Flayed Visage", "Shadow Hood"],
			"slot": ItemData.SlotType.HELMET, "size": Vector2i(2, 2), "icon": &"crested-helmet", "color": LEATHER,
			"defence": &"evasion", "def": 15, "tags": ["helmet", "armour"]},
	{"names": ["Wire Circlet", "Copper Halo", "Coil Crown", "Lattice Diadem", "Field Halo"],
			"slot": ItemData.SlotType.HELMET, "size": Vector2i(2, 2), "icon": &"third-eye", "color": COLD,
			"defence": &"ff", "def": 3, "tags": ["helmet", "armour"]},
	# Body armour.
	{"names": ["Plated Hide", "Iron Cuirass", "Spiked Hauberk", "Bone Carapace", "Cathedral Plate"],
			"slot": ItemData.SlotType.CHEST, "size": Vector2i(2, 3), "icon": &"spiked-armor", "color": IRON,
			"defence": &"armour", "def": 30, "tags": ["chest", "armour"]},
	{"names": ["Rib Vest", "Hide Jerkin", "Flayed Coat", "Sinew Wrap", "Nightskin Vest"],
			"slot": ItemData.SlotType.CHEST, "size": Vector2i(2, 3), "icon": &"armor-vest", "color": BLOOD,
			"defence": &"evasion", "def": 30, "tags": ["chest", "armour"]},
	{"names": ["Wired Vest", "Coil Harness", "Field Mantle", "Lattice Shell", "Aegis Frame"],
			"slot": ItemData.SlotType.CHEST, "size": Vector2i(2, 3), "icon": &"breastplate", "color": COLD,
			"defence": &"ff", "def": 6, "tags": ["chest", "armour"]},
	# Gloves.
	{"names": ["Iron Grips", "Riveted Gauntlets", "Knuckle Plates", "Bone Gauntlets", "Grave Fists"],
			"slot": ItemData.SlotType.GLOVES, "size": Vector2i(2, 2), "icon": &"gauntlet", "color": IRON,
			"defence": &"armour", "def": 10, "tags": ["gloves", "armour"]},
	{"names": ["Leather Wraps", "Stitched Gloves", "Skin Gloves", "Flayer's Gloves", "Shadow Grips"],
			"slot": ItemData.SlotType.GLOVES, "size": Vector2i(2, 2), "icon": &"fist", "color": LEATHER,
			"defence": &"evasion", "def": 10, "tags": ["gloves", "armour"]},
	{"names": ["Wire Gloves", "Coil Gloves", "Spark Grips", "Lattice Gloves", "Field Hands"],
			"slot": ItemData.SlotType.GLOVES, "size": Vector2i(2, 2), "icon": &"grab", "color": COLD,
			"defence": &"ff", "def": 2, "tags": ["gloves", "armour"]},
	# Boots.
	{"names": ["Grave Treads", "Iron Greaves", "Riveted Boots", "Bone Sabatons", "Ossuary Treads"],
			"slot": ItemData.SlotType.BOOTS, "size": Vector2i(2, 2), "icon": &"boot-stomp", "color": IRON,
			"defence": &"armour", "def": 10, "tags": ["boots", "armour"]},
	{"names": ["Leather Shoes", "Stitched Boots", "Skin Walkers", "Flayer Boots", "Shadowstep Boots"],
			"slot": ItemData.SlotType.BOOTS, "size": Vector2i(2, 2), "icon": &"leg-armor", "color": LEATHER,
			"defence": &"evasion", "def": 10, "tags": ["boots", "armour"]},
	{"names": ["Wire Boots", "Coil Boots", "Spark Striders", "Lattice Boots", "Field Walkers"],
			"slot": ItemData.SlotType.BOOTS, "size": Vector2i(2, 2), "icon": &"wingfoot", "color": COLD,
			"defence": &"ff", "def": 2, "tags": ["boots", "armour"]},
	# Jewellery (no base stat yet).
	{"names": ["Hook Belt", "Gut Belt", "Chain Belt", "Vertebra Belt", "Ossuary Girdle"],
			"slot": ItemData.SlotType.BELT, "size": Vector2i(2, 1), "icon": &"belt-armor", "color": BLOOD, "tags": ["belt"]},
	{"names": ["Brass Band", "Copper Coil", "Iron Loop", "Gold Band", "Saint's Ring"],
			"slot": ItemData.SlotType.RING, "size": Vector2i.ONE, "icon": &"ring", "color": BRASS, "tags": ["ring", "jewel"]},
	{"names": ["Bone Ring", "Knuckle Ring", "Tooth Ring", "Marrow Ring", "Ossuary Ring"],
			"slot": ItemData.SlotType.RING, "size": Vector2i.ONE, "icon": &"ring", "color": BONE, "tags": ["ring", "jewel"]},
	{"names": ["Eye Pendant", "Glass Eye", "Lens Pendant", "Watcher's Eye", "Third Eye Pendant"],
			"slot": ItemData.SlotType.AMULET, "size": Vector2i.ONE, "icon": &"gem-pendant", "color": SICK, "tags": ["amulet", "jewel"]},
	{"names": ["Tooth Necklace", "Fang Necklace", "Jaw Necklace", "Skull Chain", "Ossuary Chain"],
			"slot": ItemData.SlotType.AMULET, "size": Vector2i.ONE, "icon": &"gem-necklace", "color": BONE, "tags": ["amulet", "jewel"]},
]

const DEFENCE_TEXT := {&"armour": "+%d armour", &"evasion": "+%d evasion", &"ff": "+%d maximum force field"}
const DEFENCE_NAMES := {&"armour": "Armour", &"evasion": "Evasion", &"ff": "Force field"}

## Affixes: a stat line (%d = the rolled value), its T10 range, prefix or
## suffix, and the tags it can roll on. Only stats the game reads (stats.md).
## One of each per item.
const AFFIXES := [
	{"text": "+%d maximum life", "min": 8, "max": 16, "prefix": true, "on": ["armour", "belt", "jewel"]},
	{"text": "+%d maximum mana", "min": 6, "max": 12, "prefix": true, "on": ["helmet", "belt", "jewel", "caster"]},
	{"text": "+%d maximum force field", "min": 2, "max": 4, "prefix": true, "on": ["armour", "belt", "amulet"]},
	{"text": "+%d%% physical damage", "min": 8, "max": 16, "prefix": true, "on": ["attack", "gloves", "jewel"]},
	{"text": "+%d%% melee damage", "min": 8, "max": 16, "prefix": true, "on": ["melee", "gloves"]},
	{"text": "+%d%% bow damage", "min": 8, "max": 16, "prefix": true, "on": ["bow", "gloves"]},
	{"text": "+%d%% spell damage", "min": 8, "max": 16, "prefix": true, "on": ["caster", "helmet", "amulet"]},
	{"text": "+%d%% fire damage", "min": 8, "max": 16, "prefix": true, "on": ["caster", "bow", "jewel"]},
	{"text": "+%d force field regenerated per second", "min": 1, "max": 3, "prefix": false, "on": ["chest", "shield", "belt", "jewel"]},
	{"text": "+%d Strength", "min": 10, "max": 20, "prefix": false, "on": ["melee", "armour", "belt", "jewel"]},
	{"text": "+%d Dexterity", "min": 10, "max": 20, "prefix": false, "on": ["attack", "armour", "jewel"]},
	{"text": "+%d Intelligence", "min": 10, "max": 20, "prefix": false, "on": ["caster", "armour", "jewel"]},
	{"text": "+%d%% attack speed", "min": 4, "max": 8, "prefix": false, "on": ["attack", "gloves"]},
	{"text": "+%d%% cast speed", "min": 4, "max": 8, "prefix": false, "on": ["caster", "amulet", "helmet"]},
	{"text": "+%d%% movement speed", "min": 5, "max": 10, "prefix": false, "on": ["boots"], "flat": true},
	{"text": "+%d%% projectile speed", "min": 6, "max": 12, "prefix": false, "on": ["bow", "caster"]},
	{"text": "+%d%% area of effect", "min": 4, "max": 8, "prefix": false, "on": ["amulet", "helmet", "caster"]},
	{"text": "+%d%% light radius", "min": 5, "max": 10, "prefix": false, "on": ["helmet", "amulet"], "flat": true},
]

## Dummy uniques (Jacob: in this pass, no stats yet): their base line (by its
## first name) at the best version the item level allows.
const UNIQUES := [
	{"name": "Hollow Crown", "base": "Leather Hood", "text": "It sits on nothing. It still listens."},
	{"name": "The Weeping Seam", "base": "Rib Vest", "text": "The stitches never stop wet."},
	{"name": "Knucklebone Loop", "base": "Bone Ring", "text": "Someone's last fist, worn down to a band."},
	{"name": "Gutstring", "base": "Hook Belt", "text": "Still warm when you buckle it."},
	{"name": "Marrowspite", "base": "Rib Recurve", "text": "It draws itself when you aren't looking."},
]

const MAGIC_WORDS := ["Gnawed", "Weeping", "Sutured", "Festering", "Bloodied", "Hollow", "Twitching", "Rotten",
		"Splintered", "Stitched", "Sallow", "Grim"]
const RARE_FIRST := ["Gore", "Marrow", "Grave", "Rot", "Hollow", "Ash", "Sinew", "Bile", "Carrion", "Vein",
		"Wretch", "Dusk", "Gristle", "Scab"]
const RARE_SECOND := ["Bite", "Hook", "Grasp", "Shroud", "Coil", "Mark", "Spur", "Brand", "Knot", "Veil",
		"Song", "Fang", "Hunger", "Wail"]


## A random item for a drop in an area of `area` level (item level = area).
static func random(area: int, rng: RandomNumberGenerator = null) -> ItemData:
	var r := _rng(rng)
	var rarity := roll_rarity(area, r)
	if rarity == ItemData.Rarity.UNIQUE:
		return unique(r.randi_range(0, UNIQUES.size() - 1), area, r)
	var versions := max_version(area) + 1
	var pick := r.randi_range(0, LINES.size() * versions - 1)  # Every unlocked base equally likely.
	return make(LINES[pick / versions], pick % versions, rarity, area, r)


static func roll_rarity(area: int, r: RandomNumberGenerator) -> ItemData.Rarity:
	var x := r.randf()
	if x < UNIQUE_CHANCE:
		return ItemData.Rarity.UNIQUE
	x -= UNIQUE_CHANCE
	var rare := RARE_CHANCE + RARE_PER_LEVEL * (area - 1)
	if x < rare:
		return ItemData.Rarity.RARE
	if x < rare + MAGIC_CHANCE:
		return ItemData.Rarity.MAGIC
	return ItemData.Rarity.NORMAL


## The best base version item level `ilvl` can drop (0..4).
static func max_version(ilvl: int) -> int:
	var v := 0
	for i in VERSION_LEVELS.size():
		if ilvl >= VERSION_LEVELS[i]:
			v = i
	return v


## The best affix tier item level `ilvl` can roll (1 = best, 10 = worst).
static func best_tier(ilvl: int) -> int:
	return TIERS - mini(ilvl / 10, TIERS - 1)


## The line whose first version is called `first_name` (empty if none).
static func line(first_name: String) -> Dictionary:
	for l: Dictionary in LINES:
		if l.names[0] == first_name:
			return l
	return {}


## The first line of weapon kind `kind`, for the starting kit and debug.
static func weapon_line(kind: StringName) -> Dictionary:
	for l: Dictionary in LINES:
		if l.get("weapon", &"") == kind:
			return l
	return {}


## Affix `a`'s value range at `tier`: T10 starts at its min, T1 ends at its max x
## TIER_TOP; 10 bands between.
static func tier_range(a: Dictionary, tier: int) -> Vector2i:
	var low: float = a.min
	var high: float = a.max * (FLAT_TOP if a.get("flat", false) else TIER_TOP)
	var band := (high - low) / TIERS
	var i := TIERS - tier  # 0 for T10.
	return Vector2i(roundi(low + band * i), maxi(roundi(low + band * (i + 1)), roundi(low + band * i)))


## An item of line `l`, version `v`, at `rarity` and item level `ilvl`.
static func make(l: Dictionary, v: int, rarity: ItemData.Rarity, ilvl: int, rng: RandomNumberGenerator = null) -> ItemData:
	var r := _rng(rng)
	v = clampi(v, 0, VERSION_LEVELS.size() - 1)
	var base_name: String = l.names[v]
	var item := ItemData.make(base_name, l.slot, l.size, l.icon, l.color, rarity)
	item.base_name = base_name
	item.version = v
	item.item_level = ilvl
	item.weapon = l.get("weapon", &"")
	item.defence = l.get("defence", &"")
	var scale: float = VERSION_SCALE[v]
	if l.has("damage"):
		var lo := roundf(l.damage.x * scale * r.randf_range(0.95, 1.05))
		var hi := roundf(l.damage.y * scale * r.randf_range(0.95, 1.05))
		item.damage = Vector2(lo, maxf(hi, lo + 1.0))
	var base_lines := PackedStringArray()
	if item.defence != &"":
		base_lines.append(DEFENCE_TEXT[item.defence] % maxi(1, roundi(l.def * scale * r.randf_range(0.9, 1.1))))
	if item.weapon == &"wand":  # Wands raise spell damage.
		base_lines.append("+%d%% spell damage" % roundi(10.0 * scale * r.randf_range(0.9, 1.1)))
	item.base_stats = base_lines
	_roll_affixes(item, l, rarity, ilvl, r)
	match rarity:
		ItemData.Rarity.MAGIC:
			item.display_name = "%s %s" % [MAGIC_WORDS[r.randi_range(0, MAGIC_WORDS.size() - 1)], base_name]
		ItemData.Rarity.RARE:
			item.display_name = "%s %s" % [RARE_FIRST[r.randi_range(0, RARE_FIRST.size() - 1)],
					RARE_SECOND[r.randi_range(0, RARE_SECOND.size() - 1)]]
	return item


## Rolls the prefixes and suffixes: each a tier from the best `ilvl` allows
## down to T10 (better ones rarer), and a value in that tier's band.
static func _roll_affixes(item: ItemData, l: Dictionary, rarity: ItemData.Rarity, ilvl: int, r: RandomNumberGenerator) -> void:
	var lines := PackedStringArray()
	var info: Array = []
	var each: int = SPLIT.get(rarity, 0)
	for prefix: bool in [true, false]:
		var pool: Array = AFFIXES.filter(func(a: Dictionary) -> bool:
			if a.prefix != prefix:
				return false
			for tag in a.on:
				if tag in l.tags:
					return true
			return false)
		for i in each:
			if pool.is_empty():
				break
			var a: Dictionary = pool.pop_at(r.randi_range(0, pool.size() - 1))
			var tier := roll_tier(ilvl, r)
			var band := tier_range(a, tier)
			lines.append(a.text % r.randi_range(band.x, band.y))
			info.append({"prefix": prefix, "tier": tier, "range": band})
	item.stats = lines
	item.affix_info = info


## A tier for item level `ilvl`: T10 weight 1, each better tier TIER_ODDS of the one below.
static func roll_tier(ilvl: int, r: RandomNumberGenerator) -> int:
	var best := best_tier(ilvl)
	var total := 0.0
	for t in range(best, TIERS + 1):
		total += pow(TIER_ODDS, TIERS - t)
	var x := r.randf() * total
	for t in range(best, TIERS + 1):
		x -= pow(TIER_ODDS, TIERS - t)
		if x <= 0.0:
			return t
	return TIERS


## Dummy unique `index` (UNIQUES) at item level `ilvl`: its line at the best
## version the level allows, base stats, no affixes.
static func unique(index: int, ilvl: int, rng: RandomNumberGenerator = null) -> ItemData:
	var u: Dictionary = UNIQUES[index]
	var item := make(line(u.base), max_version(ilvl), ItemData.Rarity.NORMAL, ilvl, rng)
	item.rarity = ItemData.Rarity.UNIQUE
	item.display_name = u.name
	item.description = u.text + "\nUnique. Its powers aren't in yet."
	return item


static func _rng(rng: RandomNumberGenerator) -> RandomNumberGenerator:
	if rng != null:
		return rng
	var r := RandomNumberGenerator.new()
	r.randomize()
	return r
