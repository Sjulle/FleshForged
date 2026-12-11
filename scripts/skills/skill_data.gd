class_name SkillData
extends Resource
## One skill in a play style's tree: who it belongs to, where it sits in the
## picker's grid, what it needs, and the words the picker shows. Pure data; the
## skill's numbers live in its own script (Cleave, Multishot, Fireball).

## What a skill needs in the hands.
enum Weapon { ANY, MELEE, BOW }

@export var id: StringName
@export var name: String
## Attribute tab: &"str", &"dex" or &"int" (SkillCatalog.STYLES).
@export var style: StringName
## Grid position (spots with no skill are future ones, shown as "?"): row 0 is the bottom row (open from the start); higher rows
## open with level (SkillCatalog.ROW_LEVELS). col 0..2.
@export var row: int = 0
@export var col: int = 0
@export_multiline var description: String
@export var weapon: Weapon = Weapon.ANY
## A support skill (Jacob: a second slot beside the main skill, one for now;
## support skills will spend support points).
@export var support: bool = false
## Mana paid when it starts (Jacob: every skill costs mana, spells about double;
## SkillCatalog.ATTACK_COST / SPELL_COST). Echoes and extra projectiles are free.
@export var mana_cost: float = 0.0
## Short stat lines (one-line summary).
@export var stats: PackedStringArray
## Every number, for the picker's Info overlay: [label, value] pairs.
@export var info: Array = []


func weapon_text() -> String:
	match weapon:
		Weapon.MELEE:
			return "Sword or axe"
		Weapon.BOW:
			return "Bow"
	return "Nothing"
