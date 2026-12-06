class_name CharacterLook
extends Resource
## What the character looks like: one visual per body part, gear slot and
## cosmetic slot. Pure data; the PaperDoll reads it and redraws when it changes.
##
## For now every visual is a full-canvas layer texture (PaperDoll.CANVAS_SIZE),
## so all layers line up without offsets. Later they become sprite sheets that
## share one frame layout (walk, attack), so every layer animates in sync.

## Body parts are separate so a faction upgrade can replace one (a Cyber arm,
## an Alien leg) and an extra limb can add one.
const BODY_PARTS: Array[String] = ["head", "torso", "arm_left", "arm_right", "legs"]
## Gear slots that show on the character. Rings, amulet and belt don't.
const GEAR_SLOTS: Array[String] = ["helmet", "chest", "gloves", "boots", "main_hand", "off_hand"]
## Slots only cosmetics use (wings, capes).
const COSMETIC_ONLY_SLOTS: Array[String] = ["back"]

@export var body: Dictionary[String, Texture2D] = {}
@export var gear: Dictionary[String, Texture2D] = {}
## A cosmetic in a gear slot hides the gear there.
@export var cosmetics: Dictionary[String, Texture2D] = {}


## The visual drawn for a gear or cosmetic slot: a cosmetic wins over gear.
func slot_visual(slot: String) -> Texture2D:
	if cosmetics.has(slot):
		return cosmetics[slot]
	return gear.get(slot)


func set_body_part(part: String, visual: Texture2D) -> void:
	_store(body, part, visual)
	emit_changed()


## Sets several parts at once (part -> Texture2D) with a single redraw.
func set_body_parts(parts: Dictionary) -> void:
	for part in parts:
		_store(body, part, parts[part])
	emit_changed()


## Pass null to empty the slot.
func set_gear(slot: String, visual: Texture2D) -> void:
	_store(gear, slot, visual)
	emit_changed()


## Sets several slots at once (slot -> Texture2D) with a single redraw.
func set_gear_pieces(pieces: Dictionary) -> void:
	for slot in pieces:
		_store(gear, slot, pieces[slot])
	emit_changed()


func clear_gear() -> void:
	gear.clear()
	emit_changed()


## Pass null to remove the cosmetic (the gear underneath shows again).
func set_cosmetic(slot: String, visual: Texture2D) -> void:
	_store(cosmetics, slot, visual)
	emit_changed()


func _store(dict: Dictionary, key: String, visual: Texture2D) -> void:
	if visual == null:
		dict.erase(key)
	else:
		dict[key] = visual
