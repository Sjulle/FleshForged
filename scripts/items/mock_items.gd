class_name MockItems
extends RefCounted
## Placeholder items and body parts so the inventory screen has something to
## move round, with stat lines by rarity (magic 2, rare 4; body parts none yet:
## their upgrades come with the factions). Some
## worn, some in the item backpack, spare body parts in the limb backpack.

const IRON := Color(0.72, 0.7, 0.66)
const BLOOD := Color(0.78, 0.32, 0.28)
const BRASS := Color(0.86, 0.7, 0.42)
const FLESH := Color(0.88, 0.62, 0.55)
const BONE := Color(0.9, 0.84, 0.7)
const SICK := Color(0.62, 0.8, 0.5)
const COLD := Color(0.6, 0.8, 1.0)


## The starting kit (rolled by ItemGen since loot, 2026-12-10): a plain weapon
## of `start_weapon` (&"sword", &"axe", &"bow", or empty = bare hands) worn, and a
## few rolled items in the backpack to try: one of each weapon kind, some magic
## and rare pieces, a dummy unique. Body parts stay mock (no stats yet).
static func fill(inventory: InventoryGrid, limbs: InventoryGrid, gear: Equipment, body: Equipment,
		start_weapon: StringName = &"sword") -> void:
	if start_weapon != &"":
		gear.equip("main_hand", ItemGen.make(ItemGen.weapon_line(start_weapon), 0, ItemData.Rarity.NORMAL, 1))
	gear.equip("chest", ItemGen.make(ItemGen.line("Rib Vest"), 0, ItemData.Rarity.MAGIC, 1))
	gear.equip("boots", ItemGen.make(ItemGen.line("Grave Treads"), 0, ItemData.Rarity.MAGIC, 1))
	for kind: StringName in [&"sword", &"axe", &"bow", &"wand"]:
		if kind != start_weapon:
			inventory.add(ItemGen.make(ItemGen.weapon_line(kind), 0, ItemData.Rarity.NORMAL, 1))
	inventory.add(ItemGen.make(ItemGen.line("Iron Grips"), 0, ItemData.Rarity.RARE, 1))
	inventory.add(ItemGen.make(ItemGen.line("Eye Pendant"), 0, ItemData.Rarity.MAGIC, 1))
	inventory.add(ItemGen.unique(0, 1))
	# Limb backpack (spare body parts).
	for part in [
		ItemData.make("Jarred Skull", ItemData.SlotType.HEAD_PART, Vector2i(2, 2), &"skull-in-jar", SICK, ItemData.Rarity.RARE,
				"A head kept in brine. Body parts do nothing yet."),
		ItemData.make("Stitched Arm", ItemData.SlotType.ARM_PART, Vector2i(1, 3), &"biceps", BLOOD, ItemData.Rarity.MAGIC,
				"Sewn from two arms that did not agree. Body parts do nothing yet."),
		ItemData.make("Iron Legs", ItemData.SlotType.LEG_PART, Vector2i(2, 2), &"leg-armor", IRON, ItemData.Rarity.MAGIC,
				"Sawn off at the knees, bolted back on, feet and all. Body parts do nothing yet."),
		ItemData.make("Rune-Cut Hands", ItemData.SlotType.HAND_PART, Vector2i(2, 2), &"hand", COLD, ItemData.Rarity.RARE,
				"Cold runes carved into both palms. Body parts do nothing yet."),
	]:
		limbs.add(part)
	# The body you were born with.
	var own := "Your own, for now. Body parts do nothing yet."
	body.equip("head", ItemData.make("Head", ItemData.SlotType.HEAD_PART, Vector2i(2, 2), &"skull-crack", FLESH, ItemData.Rarity.NORMAL, own))
	body.equip("torso", ItemData.make("Torso", ItemData.SlotType.TORSO_PART, Vector2i(2, 3), &"ribcage", FLESH, ItemData.Rarity.NORMAL, own))
	for side in ["left", "right"]:
		var label: String = side.capitalize()
		body.equip("arm_" + side, ItemData.make(label + " Arm", ItemData.SlotType.ARM_PART, Vector2i(1, 3), &"biceps", FLESH, ItemData.Rarity.NORMAL, own))
	body.equip("hands", ItemData.make("Hands", ItemData.SlotType.HAND_PART, Vector2i(2, 2), &"hand", FLESH, ItemData.Rarity.NORMAL, own))
	body.equip("legs", ItemData.make("Legs", ItemData.SlotType.LEG_PART, Vector2i(2, 2), &"leg", FLESH, ItemData.Rarity.NORMAL, own))
