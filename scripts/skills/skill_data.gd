class_name SkillData
extends Resource
## One skill in a play style's tree: who it belongs to, where it sits in the
## picker's grid, what it needs, and the words the picker shows. Pure data; the
## skill's numbers live in its own script (Cleave, Multishot, Fireball).

## What a skill needs in the hands.
enum Weapon { ANY, MELEE, BOW }

@export var id: StringName
@export var name: String
## Play style: &"warrior", &"archer" or &"mage" (SkillCatalog.STYLES).
@export var style: StringName
## Grid position (spots with no skill are future ones, shown as "?"): row 0 is the bottom row (open from the start); higher rows
## open with level (SkillCatalog.ROW_LEVELS). col 0..2.
@export var row: int = 0
@export var col: int = 0
@export_multiline var description: String
@export var weapon: Weapon = Weapon.ANY
## Short stat lines for the details box.
@export var stats: PackedStringArray


func weapon_text() -> String:
	match weapon:
		Weapon.MELEE:
			return "Sword or axe"
		Weapon.BOW:
			return "Bow"
	return "Nothing"
