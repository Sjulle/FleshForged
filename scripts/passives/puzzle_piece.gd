class_name PuzzlePiece
extends Resource
## A piece of the passive tree found in play: a whole body part (head,
## torso, arm, hand, leg or foot, split along the body's seams) holding its
## organs, muscles or bones. Socketed, its nodes are laid out over those
## (PieceBuilder) and tied into the arteries, which never change. Pieces
## differ in what's inside: each organ can be bigger or smaller, shifted, or
## missing, and bigger organs carry more nodes. Most pieces are rolled at
## random (roll()); unique ones are made by hand as .tres files.
## Every node costs a point and gives the body part's attribute: small nodes
## a little, notables more, majors most (PassiveTree.PIECE_VALUES).

enum Type { HEAD, TORSO, ARM, HAND, LEG, FOOT }

## Attribute each body part gives (PassiveTree.Attribute): head INT, torso and arm STR, the rest DEX.
const ATTRIBUTES: Array[int] = [2, 0, 0, 1, 1, 1]
const MISSING_CHANCE := 0.05 ## Per organ, when rolled.
const SOFT_SIZES := Vector2(0.6, 1.6) ## Size range rolled for organs and muscles.
const BONE_SIZES := Vector2(0.85, 1.2) ## And for bones.
const SHIFT := 1.5 ## Body units an organ can be rolled off its normal spot.

@export var display_name := "Piece"
@export_multiline var description := ""
@export var type := Type.HEAD
@export var attribute := PassiveTree.Attribute.STRENGTH
@export var unique := false ## Hand made, not rolled.
## The organs in it (ids from OrganTemplates): {id, scale (1 = normal size),
## offset: Vector2 (body units)}. Organs not listed are missing.
@export var organs: Array[Dictionary] = []


static func get_type_name(piece_type: Type) -> String:
	return ["Head", "Torso", "Arm", "Hand", "Leg", "Foot"][piece_type]


## A random piece of `piece_type`, named after its most unusual organ, e.g.
## "Torso of the Swollen Liver".
static func roll(piece_type: Type, rng: RandomNumberGenerator = null) -> PuzzlePiece:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var piece := PuzzlePiece.new()
	piece.type = piece_type
	piece.attribute = ATTRIBUTES[piece_type] as PassiveTree.Attribute
	var swollen: Array[String] = []
	var withered: Array[String] = []
	var missing: Array[String] = []
	var standout := "" # The organ furthest from normal size.
	var standout_amount := 0.0
	for organ in OrganTemplates.get_organs(piece_type):
		if rng.randf() < MISSING_CHANCE:
			missing.append(organ.name)
			continue
		var sizes := BONE_SIZES if organ.bone else SOFT_SIZES
		var scale := snappedf(rng.randf_range(sizes.x, sizes.y), 0.01)
		var offset := Vector2.ZERO if organ.bone else Vector2(rng.randf_range(-SHIFT, SHIFT), rng.randf_range(-SHIFT, SHIFT)).snapped(Vector2(0.1, 0.1))
		piece.organs.append({"id": organ.id, "scale": scale, "offset": offset})
		if scale >= 1.3:
			swollen.append("%s %d%%" % [organ.name, roundi(scale * 100.0)])
		elif scale <= 0.8:
			withered.append("%s %d%%" % [organ.name, roundi(scale * 100.0)])
		if absf(log(scale)) > standout_amount:
			standout_amount = absf(log(scale))
			standout = PieceBuilder._describe(organ.name, scale)
	var part := get_type_name(piece_type)
	if standout_amount >= log(1.3):
		piece.display_name = "%s of the %s" % [part, standout]
	elif not missing.is_empty():
		piece.display_name = "%s of the Missing %s" % [part, missing[0]]
	else:
		piece.display_name = "Plain " + part
	var lines: Array[String] = []
	if not swollen.is_empty():
		lines.append("Swollen: " + ", ".join(swollen))
	if not withered.is_empty():
		lines.append("Withered: " + ", ".join(withered))
	if not missing.is_empty():
		lines.append("Missing: " + ", ".join(missing))
	lines.append("Gives %s." % PassiveTree.get_attribute_name(piece.attribute))
	piece.description = "\n".join(lines)
	return piece
