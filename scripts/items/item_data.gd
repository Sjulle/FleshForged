class_name ItemData
extends Resource
## An item or a body part: what slot it fits, how many backpack cells it
## covers, its rarity, and how it's drawn (a game-icons.net icon in its
## colour). Ported from ProjectWorldscar (+ rarity, + body part slot types:
## head, torso, arm, hands, legs; Jacob: one hands slot and one legs slot,
## matching the gear).
## Stats are lines of text (StatText reads them into Stats modifiers): magic
## items 2, rare 4 (design doc). Mock items only for now (MockItems).

enum SlotType { NONE, HELMET, AMULET, CHEST, BELT, RING, GLOVES, BOOTS, MAIN_HAND, OFF_HAND,
		HEAD_PART, TORSO_PART, ARM_PART, HAND_PART, LEG_PART }
enum Rarity { NORMAL, MAGIC, RARE, UNIQUE }

const SLOT_NAMES := {
	SlotType.NONE: "Item", SlotType.HELMET: "Helmet", SlotType.AMULET: "Amulet",
	SlotType.CHEST: "Body armour", SlotType.BELT: "Belt", SlotType.RING: "Ring",
	SlotType.GLOVES: "Gloves", SlotType.BOOTS: "Boots", SlotType.MAIN_HAND: "Main hand",
	SlotType.OFF_HAND: "Off hand", SlotType.HEAD_PART: "Head", SlotType.TORSO_PART: "Torso",
	SlotType.ARM_PART: "Arm", SlotType.HAND_PART: "Hands", SlotType.LEG_PART: "Legs"}
## The icon an empty slot of this type shows (dim).
const SLOT_ICONS := {
	SlotType.HELMET: &"visored-helm", SlotType.AMULET: &"gem-pendant", SlotType.CHEST: &"armor-vest",
	SlotType.BELT: &"belt-armor", SlotType.RING: &"ring", SlotType.GLOVES: &"gauntlet",
	SlotType.BOOTS: &"boot-stomp", SlotType.MAIN_HAND: &"broadsword", SlotType.OFF_HAND: &"checked-shield",
	SlotType.HEAD_PART: &"skull-crack", SlotType.TORSO_PART: &"ribcage", SlotType.ARM_PART: &"biceps",
	SlotType.HAND_PART: &"hand", SlotType.LEG_PART: &"leg"}
const RARITY_NAMES := ["Normal", "Magic", "Rare", "Unique"]
## ARPG colours: white, blue, yellow, orange.
const RARITY_COLORS := [Color(0.86, 0.82, 0.74), Color(0.5, 0.62, 1.0), Color(1.0, 0.86, 0.38),
		Color(0.92, 0.52, 0.22)]

@export var display_name := "Item"
@export_multiline var description := ""
@export var slot_type := SlotType.NONE
@export var rarity := Rarity.NORMAL
## Backpack cells covered (width x height).
@export var size := Vector2i.ONE
## A game-icons.net icon name (assets/icons/game_icons/<icon>.svg).
@export var icon: StringName = &"drop"
@export var color := Color(0.75, 0.72, 0.66)
## Stat lines ("+12% attack speed"); worn gear and body parts give them (Player._update_stats).
@export var stats := PackedStringArray()
## The base type ("Cleaver Axe"); the tooltip type line shows it. Empty on mock items.
@export var base_name := ""
## Item level (the area level it dropped in); scales its damage and stat rolls.
@export var item_level := 1
## Weapons: what it is (&"sword", &"axe", &"bow", &"wand"; empty = not a weapon).
@export var weapon: StringName = &""
## Attack weapons: damage range a hit (attack skills scale with its average).
@export var damage := Vector2.ZERO
## The base version (0..4, every 20 item levels; ItemGen.VERSION_LEVELS).
@export var version := 0
## Armour pieces: their defence line (&"armour", &"evasion", &"ff"; empty = none).
@export var defence: StringName = &""
## The base's own stat lines (armour / evasion / force field value, a wand's spell
## damage); worn, they count like `stats`.
@export var base_stats := PackedStringArray()
## Per line of `stats`: {prefix: bool, tier: int (1 best), range: Vector2i} (the
## Details view). Empty on mock items.
var affix_info: Array = []


static func get_slot_name(type: SlotType) -> String:
	return SLOT_NAMES.get(type, "Item")


func get_rarity_color() -> Color:
	return RARITY_COLORS[rarity]


## Gives these stat lines; returns itself (for building items in one line).
func with_stats(lines: Array) -> ItemData:
	stats = PackedStringArray(lines)
	return self


## Average weapon damage (0 if it has none).
func average_damage() -> float:
	return (damage.x + damage.y) * 0.5


func is_body_part() -> bool:
	return slot_type >= SlotType.HEAD_PART


static func make(p_name: String, type: SlotType, p_size: Vector2i, p_icon: StringName, p_color: Color,
		p_rarity := Rarity.NORMAL, p_description := "") -> ItemData:
	var item := ItemData.new()
	item.display_name = p_name
	item.slot_type = type
	item.size = p_size
	item.icon = p_icon
	item.color = p_color
	item.rarity = p_rarity
	item.description = p_description
	return item
