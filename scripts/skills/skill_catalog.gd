class_name SkillCatalog
extends RefCounted
## Every skill, by play style. Each style's tree is a 3 x 5 grid; empty spots are
## future skills (shown as "?"). Stat lines come from the skills' own numbers,
## so they stay in step.

## Play styles, in the order the picker shows them: [id, name].
const STYLES := [[&"warrior", "Warrior"], [&"archer", "Archer"], [&"mage", "Mage"]]
const COLUMNS := 3
const ROWS := 5
## Player level that opens each row (row 0 = bottom). Placeholder numbers.
const ROW_LEVELS := [1, 5, 10, 20, 30]

static var _skills: Array[SkillData] = []


static func all() -> Array[SkillData]:
	if _skills.is_empty():
		_skills = [
			_make(&"cleave", "Cleave", &"warrior", 0, 1, SkillData.Weapon.MELEE,
				"A wide sweep that hits everything in an arc in front of you.",
				["Damage %d" % Cleave.DAMAGE, "Range %.1f m, %d° arc" % [Cleave.RANGE, Cleave.ARC_DEGREES]]),
			_make(&"multishot", "Multishot", &"archer", 0, 1, SkillData.Weapon.BOW,
				"Draw and loose a fan of arrows at the nearest enemy. Each arrow stops at the first enemy it hits.",
				["%d arrows, %d damage each" % [Multishot.ARROWS, Multishot.DAMAGE], "Range %d m" % Multishot.RANGE]),
			_make(&"fireball", "Fireball", &"mage", 0, 1, SkillData.Weapon.ANY,
				"Throw a ball of fire that bursts on the first enemy it hits, burning everything close by.",
				["Damage %d, %d splash within %.1f m" % [Fireball.DAMAGE, Fireball.SPLASH_DAMAGE, Fireball.SPLASH_RADIUS],
					"Range %d m" % Fireball.RANGE]),
		]
	return _skills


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
