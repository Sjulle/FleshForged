class_name SkillCatalog
extends RefCounted
## Every skill, by attribute (the design doc: you start classless, skills go
## by STR, DEX, INT; fire is DEX). Each attribute's tree is a 3 x 5 grid; empty spots are
## future skills (shown as "?"). Stat lines come from the skills' own numbers,
## so they stay in step.

## Attributes, in order: [id, name]. The picker tabs carry the base class of
## each attribute (Jacob, 2026-12-11; the design doc's classes; were STR / DEX
## / INT, before that Warrior, Archer, Mage).
const STYLES := [[&"str", "Juggernaut"], [&"dex", "Predator"], [&"int", "Archivist"]]
const COLUMNS := 3
const ROWS := 5
## Player level that opens each row (row 0 = bottom). Placeholder numbers.
const ROW_LEVELS := [1, 5, 10, 20, 30]
## Mana per use (Jacob: every skill costs mana, spells about double). Placeholders.
## The Life Flask runs on blood (kills fill it), not mana.
const ATTACK_COST := 3.0
const SPELL_COST := 6.0

static var _skills: Array[SkillData] = []


static func all() -> Array[SkillData]:
	if _skills.is_empty():
		_skills = [
			_make(&"cleave", "Cleave", &"str", 0, 1, SkillData.Weapon.MELEE,
				"A wide sweep that hits everything in an arc in front of you.",
				["Damage %d" % Cleave.DAMAGE, "Range %.1f m, %d° arc" % [Cleave.RANGE, Cleave.ARC_DEGREES]]),
			_make(&"multishot", "Multishot", &"dex", 0, 1, SkillData.Weapon.BOW,
				"Draw and loose a fan of arrows at the nearest enemy. Each arrow stops at the first enemy it hits.",
				["%d arrows, %d damage each" % [Multishot.ARROWS, Multishot.DAMAGE], "Range %d m" % Multishot.RANGE]),
			_make(&"fireball", "Fireball", &"dex", 0, 2, SkillData.Weapon.ANY,
				"Throw a ball of fire that bursts on the first enemy it hits, burning everything close by.",
				["Damage %d, %d splash within %.1f m" % [Fireball.DAMAGE, Fireball.SPLASH_DAMAGE, Fireball.SPLASH_RADIUS],
					"Range %d m" % Fireball.RANGE]),
			_make(&"frost_bloom", "Frost Bloom", &"int", 0, 0, SkillData.Weapon.ANY,
				"Draw a cold rune in the air: ice bursts up all round you in %d sections, spikes and cold mist, hitting every enemy near." % FrostBloom.SECTIONS,
				["Cold damage %d" % FrostBloom.DAMAGE, "Radius %.1f m, %d sections" % [FrostBloom.RADIUS, FrostBloom.SECTIONS]]),
			_make(&"echo_rune", "Echo Rune", &"int", 0, 1, SkillData.Weapon.ANY,
				"Support. Carve a rune into the ground where the fight is. While it lasts, it echoes your main skill from where it lies.",
				["Echoes at %d%% damage" % roundi(EchoRune.DAMAGE_SHARE * 100.0),
					"%d s or %d echoes, range %d m" % [EchoRune.DURATION, EchoRune.ECHOES, EchoRune.RANGE]]),
			_make(&"life_flask", "Life Flask", &"dex", 0, 0, SkillData.Weapon.ANY,
				"Support. Kills drain their blood into the flask. When it is full and your life falls under half, you drink it.",
				["Heals %d life over %d s" % [LifeFlask.HEAL, LifeFlask.HEAL_TIME],
					"Fills %d%% per kill" % roundi(LifeFlask.FILL_PER_KILL * 100.0)]),
		]
		find(&"echo_rune").support = true
		find(&"life_flask").support = true
		for id in [&"cleave", &"multishot"]:
			find(id).mana_cost = ATTACK_COST
		for id in [&"fireball", &"frost_bloom", &"echo_rune"]:
			find(id).mana_cost = SPELL_COST
		find(&"life_flask").info = [
			["Heal", "%d life" % LifeFlask.HEAL],
			["Over", _secs(LifeFlask.HEAL_TIME)],
			["Fills per kill", "%d%%" % roundi(LifeFlask.FILL_PER_KILL * 100.0)],
			["Drinks under", "%d%% life" % roundi(LifeFlask.DRINK_BELOW * 100.0)],
			["Buffs last", _secs(LifeFlask.BUFF_TIME)],
		]
		find(&"echo_rune").info = [
			["Echo damage", "%d%%" % roundi(EchoRune.DAMAGE_SHARE * 100.0)],
			["Lasts", "%d s" % EchoRune.DURATION],
			["Echoes", "%d" % EchoRune.ECHOES],
			["Echo range", "%d m" % EchoRune.RANGE],
			["Carve", _secs(EchoRune.CARVE + EchoRune.RECOVER)],
		]
		find(&"cleave").info = [
			["Damage", "%d" % Cleave.DAMAGE],
			["Range", "%.1f m" % Cleave.RANGE],
			["Arc", "%d°" % Cleave.ARC_DEGREES],
			["Wind-up", _secs(Cleave.WINDUP)],
			["Swing", _secs(Cleave.STRIKE + Cleave.FOLLOW)],
			["Recovery", _secs(Cleave.RECOVER)],
			["Attack time", _secs(Cleave.WINDUP + Cleave.STRIKE + Cleave.FOLLOW + Cleave.RECOVER)],
		]
		find(&"multishot").info = [
			["Arrows", "%d" % Multishot.ARROWS],
			["Damage per arrow", "%d" % Multishot.DAMAGE],
			["Spread", "%d°" % Multishot.SPREAD_DEGREES],
			["Pierce", "%d" % Multishot.PIERCE],
			["Range", "%d m" % Multishot.RANGE],
			["Aim cone", "%d°" % Multishot.CONE_DEGREES],
			["Arrow speed", "%d m/s" % Multishot.ARROW_SPEED],
			["Draw", _secs(Multishot.DRAW + Multishot.HOLD)],
			["Recovery", _secs(Multishot.FLICK + Multishot.RECOVER)],
			["Attack time", _secs(Multishot.DRAW + Multishot.HOLD + Multishot.FLICK + Multishot.RECOVER)],
		]
		find(&"fireball").info = [
			["Damage", "%d" % Fireball.DAMAGE],
			["Splash damage", "%d" % Fireball.SPLASH_DAMAGE],
			["Splash radius", "%.1f m" % Fireball.SPLASH_RADIUS],
			["Range", "%d m" % Fireball.RANGE],
			["Aim cone", "%d°" % Fireball.CONE_DEGREES],
			["Speed", "%d m/s" % Fireball.SPEED],
			["Cast", _secs(Fireball.GATHER + Fireball.THROW)],
			["Recovery", _secs(Fireball.FOLLOW + Fireball.RECOVER)],
			["Cast time", _secs(Fireball.GATHER + Fireball.THROW + Fireball.FOLLOW + Fireball.RECOVER)],
		]
		for skill in _skills:  # The mana cost on the summary and the Info list.
			if skill.mana_cost > 0.0:
				skill.stats.append("Costs %d mana" % roundi(skill.mana_cost))
				skill.info.insert(0, ["Mana cost", "%d" % roundi(skill.mana_cost)])
	return _skills


static func _secs(t: float) -> String:
	return "%.2f s" % t


static func find(id: StringName) -> SkillData:
	for skill in all():
		if skill.id == id:
			return skill
	return null


## The skill at a grid spot, or null if that spot is still empty.
static func at(style: StringName, row: int, col: int) -> SkillData:
	for skill in all():
		if skill.style == style and skill.row == row and skill.col == col:
			return skill
	return null


static func style_name(style: StringName) -> String:
	for entry in STYLES:
		if entry[0] == style:
			return entry[1]
	return String(style)


static func _make(id: StringName, skill_name: String, style: StringName, row: int, col: int,
		weapon: SkillData.Weapon, description: String, stats: Array) -> SkillData:
	var skill := SkillData.new()
	skill.id = id
	skill.name = skill_name
	skill.style = style
	skill.row = row
	skill.col = col
	skill.weapon = weapon
	skill.description = description
	skill.stats = PackedStringArray(stats)
	return skill
