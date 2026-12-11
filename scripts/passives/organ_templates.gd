class_name OrganTemplates
## The organs, muscles and bones inside each body part piece, in body units
## (see PassiveTree), at their normal size. Limb parts are drawn for the left
## side (the right socket mirrors the whole piece); in the head and torso,
## paired organs are drawn on the left and get a mirrored right twin. A piece
## (PuzzlePiece) sizes, shifts or leaves out each one, and PieceBuilder lays
## nodes out over them. Earlier organs in a list get first pick of the room.
## Every organ: {id, name, kind ("area": nodes round its outline and inside;
## "line": nodes along it), points (closed outline, or the line), center,
## color, bone (bool: rolls change its size less), width (line organs, body
## units), decor: Array of PackedVector2Array (only drawn: folds, coils, rings)}.

const BRAIN := Color(0.36, 0.25, 0.26)
const FLESH := Color(0.34, 0.1, 0.09)
const GUT := Color(0.32, 0.18, 0.12)
const BONE := Color(0.5, 0.46, 0.38)
const EYE := Color(0.42, 0.4, 0.34)
const GLAND := Color(0.4, 0.24, 0.14)


static func get_organs(type: PuzzlePiece.Type) -> Array[Dictionary]:
	var organs: Array[Dictionary] = []
	match type:
		PuzzlePiece.Type.HEAD:
			_paired(organs, _area("brain", "Brain", [Vector2(-1, -271), Vector2(-10, -273), Vector2(-18, -268), Vector2(-22, -258),
					Vector2(-21, -250), Vector2(-15, -247), Vector2(-6, -248), Vector2(-1, -253)], BRAIN,
					[[Vector2(-5, -266), Vector2(-10, -263), Vector2(-14, -265), Vector2(-18, -259)],
					[Vector2(-4, -257), Vector2(-9, -254), Vector2(-14, -256), Vector2(-19, -253)]]))
			organs.append(_area("brain_stem", "Brain Stem", [Vector2(-3.5, -246), Vector2(3.5, -246), Vector2(4, -236),
					Vector2(3, -228), Vector2(-3, -228), Vector2(-4, -236)], BRAIN.darkened(0.1)))
			_paired(organs, _area("eye", "Eye", _ellipse(Vector2(-15, -238), Vector2(3.3, 3.3)), EYE))
			_paired(organs, _area("ear", "Ear", [Vector2(-22.5, -243), Vector2(-25.5, -239), Vector2(-26, -232), Vector2(-25, -226),
					Vector2(-23, -223), Vector2(-22, -230)], FLESH.lightened(0.1)))
			organs.append(_area("nose", "Nose", [Vector2(-3, -233), Vector2(3, -233), Vector2(4.5, -224), Vector2(0, -222),
					Vector2(-4.5, -224)], FLESH.lightened(0.08)))
			organs.append(_area("mouth", "Mouth", _ellipse(Vector2(0, -210), Vector2(7, 2.4)), FLESH.lightened(0.05)))
			organs.append(_area("trachea", "Trachea", [Vector2(-4.5, -206), Vector2(4.5, -206), Vector2(4.5, -192), Vector2(-4.5, -192)],
					FLESH.lightened(0.15), [[Vector2(-4, -203), Vector2(4, -203)], [Vector2(-4, -199), Vector2(4, -199)],
					[Vector2(-4, -195), Vector2(4, -195)]]))
			_paired(organs, _area("thyroid", "Thyroid", _ellipse(Vector2(-9, -197), Vector2(3.6, 4.2)), GLAND))
		PuzzlePiece.Type.TORSO: # Laid out like the user's diagram: lungs, liver and stomach, intestines, bladder.
			_paired(organs, _area("lung", "Lung", [Vector2(-28, -180), Vector2(-40, -177), Vector2(-48, -167), Vector2(-53, -150),
					Vector2(-54, -130), Vector2(-52, -112), Vector2(-47, -100), Vector2(-36, -97), Vector2(-24, -100), Vector2(-15, -107),
					Vector2(-12, -118), Vector2(-14, -130), Vector2(-17, -150), Vector2(-21, -167)], FLESH,
					[[Vector2(-14, -150), Vector2(-26, -143), Vector2(-36, -150), Vector2(-42, -163)],
					[Vector2(-26, -143), Vector2(-34, -130), Vector2(-44, -125)], [Vector2(-34, -130), Vector2(-33, -112)]]))
			organs.append(_area("liver", "Liver", [Vector2(-44, -100), Vector2(-30, -105), Vector2(-14, -106), Vector2(0, -102),
					Vector2(2, -94), Vector2(-4, -86), Vector2(-14, -82), Vector2(-28, -84), Vector2(-40, -90)], FLESH.darkened(0.25)))
			organs.append(_area("stomach", "Stomach", [Vector2(6, -104), Vector2(16, -106), Vector2(26, -102), Vector2(32, -94),
					Vector2(30, -84), Vector2(22, -78), Vector2(12, -77), Vector2(6, -80), Vector2(10, -86), Vector2(18, -88),
					Vector2(20, -94), Vector2(12, -97), Vector2(6, -99)], GUT.lightened(0.1)))
			organs.append(_area("pancreas", "Pancreas", [Vector2(-6, -79), Vector2(6, -76), Vector2(18, -74.5), Vector2(29, -76),
					Vector2(29, -71.5), Vector2(18, -70), Vector2(6, -71.5), Vector2(-6, -74.5)], GLAND))
			organs.append(_line("large_intestine", "Large Intestine", [Vector2(-31, -26), Vector2(-33, -48), Vector2(-32, -68),
					Vector2(-16, -70), Vector2(0, -70), Vector2(16, -70), Vector2(32, -68), Vector2(33, -48), Vector2(31, -30),
					Vector2(20, -23), Vector2(8, -26)], 9.0, GUT.darkened(0.1), false))
			organs.append(_area("small_intestine", "Small Intestine", [Vector2(-25, -61), Vector2(-8, -63), Vector2(8, -63), Vector2(25, -61),
					Vector2(26, -46), Vector2(23, -34), Vector2(8, -30), Vector2(-8, -30), Vector2(-23, -34), Vector2(-26, -46)], GUT,
					[[Vector2(-21, -57), Vector2(-8, -59), Vector2(8, -57), Vector2(21, -58), Vector2(21, -50), Vector2(8, -49),
					Vector2(-8, -51), Vector2(-21, -49), Vector2(-21, -42), Vector2(-8, -41), Vector2(8, -43), Vector2(21, -41),
					Vector2(18, -35), Vector2(0, -34), Vector2(-18, -35)]]))
			_paired(organs, _area("kidney", "Kidney", [Vector2(-38, -65), Vector2(-43, -66), Vector2(-45.5, -60), Vector2(-45, -52),
					Vector2(-41, -50), Vector2(-38, -52), Vector2(-39, -58)], FLESH.darkened(0.1)))
			organs.append(_area("bladder", "Bladder", _ellipse(Vector2(0, -18), Vector2(7, 6)), GUT.lightened(0.2)))
		PuzzlePiece.Type.ARM:
			organs.append(_area("deltoid", "Deltoid", [Vector2(-60, -186), Vector2(-71, -185), Vector2(-79, -178), Vector2(-80, -165),
					Vector2(-76, -152), Vector2(-69, -148), Vector2(-64, -156), Vector2(-61, -170)], FLESH))
			organs.append(_area("biceps", "Biceps", [Vector2(-62, -148), Vector2(-68, -146), Vector2(-73, -132), Vector2(-74, -112),
					Vector2(-71, -96), Vector2(-66, -90), Vector2(-63, -98), Vector2(-62.5, -115), Vector2(-62, -132)], FLESH))
			organs.append(_area("triceps", "Triceps", [Vector2(-75, -150), Vector2(-79, -140), Vector2(-81, -120), Vector2(-80, -100),
					Vector2(-77, -88), Vector2(-75, -95), Vector2(-75.5, -115), Vector2(-75, -135)], FLESH.darkened(0.1)))
			organs.append(_area("brachialis", "Brachialis", [Vector2(-55, -148), Vector2(-57, -140), Vector2(-57.5, -115),
					Vector2(-58.5, -98), Vector2(-55, -96), Vector2(-52, -112), Vector2(-51, -130), Vector2(-52, -144)], FLESH.darkened(0.05)))
			organs.append(_area("elbow", "Elbow", _ellipse(Vector2(-66, -70), Vector2(8, 7)), BONE, [], true))
			organs.append(_area("extensor", "Forearm Extensor", [Vector2(-70, -60), Vector2(-76, -57), Vector2(-81, -45), Vector2(-81, -30),
					Vector2(-78, -15), Vector2(-75, -12), Vector2(-74, -25), Vector2(-73, -40), Vector2(-71, -52)], FLESH))
			organs.append(_area("flexor", "Forearm Flexor", [Vector2(-63, -60), Vector2(-66, -58), Vector2(-66, -45), Vector2(-67, -32),
					Vector2(-69, -20), Vector2(-68, -14), Vector2(-65, -22), Vector2(-62, -35), Vector2(-60, -48)], FLESH.darkened(0.05)))
		PuzzlePiece.Type.HAND: # In hand coordinates (PassiveTree.hand_point): u to the fingertips, v to the thumb.
			var finger_ids := [["thumb", "Thumb"], ["index", "Index Finger"], ["middle", "Middle Finger"], ["ring", "Ring Finger"],
					["little", "Little Finger"]]
			for i in 5:
				organs.append(_line(finger_ids[i][0], finger_ids[i][1], _digit_line(PassiveTree.FINGERS[i]).map(
						func(p: Vector2) -> Vector2: return PassiveTree.hand_point(p)), 1.6, BONE, true))
			organs.append(_area("wrist", "Wrist Bones", [Vector2(4, 12), Vector2(15, 13), Vector2(17, 5), Vector2(17, -6), Vector2(15, -13.5),
					Vector2(4, -13), Vector2(3, -5), Vector2(3, 5)].map(func(p: Vector2) -> Vector2: return PassiveTree.hand_point(p * 0.72)), BONE, [], true))
		PuzzlePiece.Type.LEG:
			organs.append(_area("quadriceps", "Quadriceps", [Vector2(-29, 14), Vector2(-40, 15), Vector2(-48, 36), Vector2(-50, 60),
					Vector2(-47, 86), Vector2(-41, 110), Vector2(-35, 120), Vector2(-32, 106), Vector2(-30, 84), Vector2(-28, 60),
					Vector2(-28, 36)], FLESH))
			organs.append(_area("adductor", "Adductor", [Vector2(-19, 16), Vector2(-12, 18), Vector2(-8, 34), Vector2(-9, 52),
					Vector2(-14, 72), Vector2(-19, 82), Vector2(-21, 64), Vector2(-20, 40)], FLESH.darkened(0.1)))
			organs.append(_area("knee", "Knee", _ellipse(Vector2(-33, 134), Vector2(10, 8.5)), BONE,
					[_ellipse(Vector2(-33, 133), Vector2(4, 4.5))], true))
			organs.append(_area("calf", "Calf", [Vector2(-34, 146), Vector2(-44, 152), Vector2(-50, 172), Vector2(-50, 194),
					Vector2(-45, 216), Vector2(-36, 224), Vector2(-27, 220), Vector2(-23, 198), Vector2(-20, 176), Vector2(-23, 156)], FLESH))
		PuzzlePiece.Type.FOOT: # In foot coordinates (PassiveTree.foot_local): a toward the toes, b across (+ = outer side).
			var toe_ids := [["little_toe", "Little Toe"], ["fourth_toe", "Fourth Toe"], ["third_toe", "Third Toe"],
					["second_toe", "Second Toe"], ["big_toe", "Big Toe"]]
			for i in 5:
				organs.append(_line(toe_ids[i][0], toe_ids[i][1], _digit_line(PassiveTree.TOES[i]).map(
						func(p: Vector2) -> Vector2: return PassiveTree.foot_point(p)), 1.6, BONE, true))
			var foot := func(points: Array) -> Array: return points.map(func(p: Vector2) -> Vector2: return PassiveTree.foot_point(p))
			organs.append(_area("heel", "Heel Bone", foot.call(_ellipse(Vector2(-1, -2), Vector2(6.5, 6))), BONE, [], true))
			organs.append(_area("talus", "Ankle Bone", foot.call(_ellipse(Vector2(9, 2), Vector2(4, 5))), BONE, [], true))
			organs.append(_area("midfoot", "Midfoot Bones", foot.call([Vector2(14, -12), Vector2(22, -14), Vector2(23, 12), Vector2(14, 10)]),
					BONE, [], true))
	return organs


static func _area(id: String, organ_name: String, points: Array, color: Color, decor := [], bone := false) -> Dictionary:
	var outline := PackedVector2Array(points)
	var center := Vector2.ZERO
	for p in outline:
		center += p
	var lines: Array[PackedVector2Array] = []
	for line in decor:
		lines.append(PackedVector2Array(line))
	return {"id": id, "name": organ_name, "kind": "area", "points": outline, "center": center / outline.size(),
			"color": color, "bone": bone, "width": 0.0, "decor": lines}


static func _line(id: String, organ_name: String, points: Array, width: float, color: Color, bone: bool) -> Dictionary:
	var line := PackedVector2Array(points)
	var decor: Array[PackedVector2Array] = []
	return {"id": id, "name": organ_name, "kind": "line", "points": line, "center": line[line.size() / 2],
			"color": color, "bone": bone, "width": width, "decor": decor}


static func _ellipse(center: Vector2, radius: Vector2) -> Array:
	return Array(PassiveTree._ellipse(center, radius, 14))


## Adds the left organ and its mirrored right twin.
static func _paired(organs: Array[Dictionary], left: Dictionary) -> void:
	var right := left.duplicate(true)
	left.id += "_left"
	left.name = "Left " + left.name
	right.id += "_right"
	right.name = "Right " + right.name
	right.points = _flip(right.points)
	right.center.x = -right.center.x
	for i in right.decor.size():
		right.decor[i] = _flip(right.decor[i])
	organs.append(left)
	organs.append(right)


static func _flip(points: PackedVector2Array) -> PackedVector2Array:
	var result := PackedVector2Array()
	for p in points:
		result.append(Vector2(-p.x, p.y))
	return result


## A digit (PassiveTree.FINGERS / TOES row) as a bone line: knuckle, middle, near the tip.
static func _digit_line(digit: Array) -> Array:
	var d := Vector2.from_angle(deg_to_rad(digit[1]))
	return [digit[0], digit[0] + d * digit[2] * 0.5, digit[0] + d * (digit[2] - digit[3])]
