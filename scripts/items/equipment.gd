class_name Equipment
extends RefCounted
## A paper doll: a list of slots, each holding at most one item of its type.
## Ported from ProjectWorldscar; the slot list is a parameter so the same code
## holds the gear (GEAR_SLOTS) and the body parts (BODY_SLOTS). Slots are data
## (id, type, rect in InventoryView layout units: 620 wide, 60 a cell, the
## doll above y 575; every slot is whole cells, Diablo sizes, so an item looks
## the same worn or in the backpack) so mutations can add more later
## (`add_slot`: a 2nd head, a 3rd arm).

signal changed

## Gear (Diablo sizes: weapons and shields 2x4, chest 2x3, helmet, gloves and
## boots 2x2, belt 2x1, amulet and rings 1x1).
const GEAR_SLOTS := [
	{id = "helmet", type = ItemData.SlotType.HELMET, rect = Rect2(250, 45, 120, 120)},
	{id = "amulet", type = ItemData.SlotType.AMULET, rect = Rect2(390, 75, 60, 60)},
	{id = "main_hand", type = ItemData.SlotType.MAIN_HAND, rect = Rect2(40, 125, 120, 240)},
	{id = "chest", type = ItemData.SlotType.CHEST, rect = Rect2(250, 185, 120, 180)},
	{id = "off_hand", type = ItemData.SlotType.OFF_HAND, rect = Rect2(460, 125, 120, 240)},
	{id = "gloves", type = ItemData.SlotType.GLOVES, rect = Rect2(40, 405, 120, 120)},
	{id = "ring_left", type = ItemData.SlotType.RING, rect = Rect2(180, 405, 60, 60)},
	{id = "belt", type = ItemData.SlotType.BELT, rect = Rect2(250, 405, 120, 60)},
	{id = "ring_right", type = ItemData.SlotType.RING, rect = Rect2(380, 405, 60, 60)},
	{id = "boots", type = ItemData.SlotType.BOOTS, rect = Rect2(460, 405, 120, 120)},
]

## Body parts in the same spots as the gear they match (Jacob; the design
## doc's body inventory, 1 to 1): head = helmet, torso = chest, left / right
## arm = main / off hand, hands = gloves, legs (and feet) = boots. Amulet,
## rings and belt have no body part.
const BODY_SLOTS := [
	{id = "head", type = ItemData.SlotType.HEAD_PART, rect = Rect2(250, 45, 120, 120)},
	{id = "torso", type = ItemData.SlotType.TORSO_PART, rect = Rect2(250, 185, 120, 180)},
	{id = "arm_left", type = ItemData.SlotType.ARM_PART, rect = Rect2(40, 125, 120, 240)},
	{id = "arm_right", type = ItemData.SlotType.ARM_PART, rect = Rect2(460, 125, 120, 240)},
	{id = "hands", type = ItemData.SlotType.HAND_PART, rect = Rect2(40, 405, 120, 120)},
	{id = "legs", type = ItemData.SlotType.LEG_PART, rect = Rect2(460, 405, 120, 120)},
]

## Each: {id, type, rect}.
var slots: Array[Dictionary] = []
## Slot id -> ItemData.
var equipped := {}


func _init(base: Array = GEAR_SLOTS) -> void:
	for s in base:
		slots.append(s.duplicate())


func add_slot(id: String, type: ItemData.SlotType, rect: Rect2) -> void:
	slots.append({id = id, type = type, rect = rect})
	changed.emit()


func get_slot(id: String) -> Dictionary:
	for s in slots:
		if s.id == id:
			return s
	return {}


func fits(slot_id: String, item: ItemData) -> bool:
	var s := get_slot(slot_id)
	return not s.is_empty() and item != null and item.slot_type == s.type


## True if some slot here takes this item's type.
func takes(item: ItemData) -> bool:
	return item != null and slots.any(func(s: Dictionary) -> bool: return s.type == item.slot_type)


func get_item(slot_id: String) -> ItemData:
	return equipped.get(slot_id)


## Puts `item` in the slot and returns what was there (null if empty). Wrong type: no change, returns `item`.
func equip(slot_id: String, item: ItemData) -> ItemData:
	if not fits(slot_id, item):
		return item
	var old: ItemData = equipped.get(slot_id)
	equipped[slot_id] = item
	changed.emit()
	return old


func unequip(slot_id: String) -> ItemData:
	var old: ItemData = equipped.get(slot_id)
	equipped.erase(slot_id)
	if old:
		changed.emit()
	return old


## First slot of the item's type: an empty one if there is, else the first.
func find_slot_for(item: ItemData) -> String:
	var first := ""
	for s in slots:
		if s.type != item.slot_type:
			continue
		if not equipped.has(s.id):
			return s.id
		if first.is_empty():
			first = s.id
	return first
