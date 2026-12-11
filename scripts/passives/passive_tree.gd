class_name PassiveTree
extends RefCounted
## The passive skill tree, shaped like a body: it starts at the heart and
## main veins (arteries) run out to the head, torso, arms, hands, legs and
## feet. Every travel node is +10 to an attribute (TRAVEL_VALUE, Jacob). This is the base net; puzzle
## pieces (PuzzlePiece) socketed into an organ, muscle or bones add a cluster
## of bigger nodes there (`sockets`, `set_piece()`). About 40 points reach
## the end of a limb.
## The layout is written in body units (x = 0 down the middle, y from about
## -275 at the top of the head to 275 at the soles) and scaled by BODY_SCALE
## into tree units, which node positions and the outline use.
## Taking a node needs a linked node already taken; the heart is always taken.

signal changed

enum Attribute { STRENGTH, DEXTERITY, INTELLIGENCE }

const HEART := 0 ## Id of the heart node.
const BODY_SCALE := 5.0 ## Tree units per body unit: room for a PoE-sized tree (~1,500 nodes) at the current node size.
const TRAVEL_VALUE := 10 ## Attribute given by a travel node (Jacob: was 1).
const PIECE_VALUES: Array[int] = [20, 50, 100] ## Attribute given by a piece's small node, notable, major notable (x10 with the travel nodes).
const PIECE_LINK_WIDTH := 0.8 ## How thick links inside a piece are drawn.
## The puzzle piece sockets, one per body part: [type, side (-1 left, 1 right, 0 middle)].
const SOCKETS := [[PuzzlePiece.Type.HEAD, 0], [PuzzlePiece.Type.TORSO, 0], [PuzzlePiece.Type.ARM, -1],
		[PuzzlePiece.Type.ARM, 1], [PuzzlePiece.Type.HAND, -1], [PuzzlePiece.Type.HAND, 1],
		[PuzzlePiece.Type.LEG, -1], [PuzzlePiece.Type.LEG, 1], [PuzzlePiece.Type.FOOT, -1], [PuzzlePiece.Type.FOOT, 1]]
const HEART_KEEP_OUT := 17.0 ## Body units round the heart node where pieces put no nodes (the heart drawing).

## Every node: {id, pos: Vector2, attribute: Attribute, value: int, region: String, heart: bool,
## size: int (0 small, 1 notable, 2 major), name: String, socket: int (-1 = base net)}.
var nodes: Array[Dictionary] = []
## Node id -> Array[int] of linked node ids (both ways).
var links: Dictionary = {}
## Node id -> true for every taken node, the heart included.
var allocated: Dictionary = {}
## Named node ids: the far end of each limb ("left_hand", "right_foot", "head", "pelvis"...).
var landmarks: Dictionary = {}
## Arteries are smooth curves: Vector2i(lower id, higher id) -> {points:
## PackedVector2Array along the curve between the two nodes, width: float
## (thicker near the heart)}. Links without one are drawn straight.
var link_curves: Dictionary = {}
## The head's hand-made clusters (HeadLayout): {id, name, center, radius (tree
## units), art (icon name, drawn faint behind it), tint, flip (mirrored art),
## nodes: Array[int], end: int (its big node)}.
var clusters: Array[Dictionary] = []
## Big art behind several clusters at once (the brain behind its lobes):
## {center, radius (tree units), art, tint, clusters: Array[int]}; lit as
## those clusters are taken.
var backdrops: Array[Dictionary] = []
## One per SOCKETS entry: {type, side, piece: PuzzlePiece or null, nodes:
## Array[int] (the piece's node ids, in build order), area:
## PackedVector2Array (the body part, tree units: where the piece's nodes go
## and where the mouse picks the socket), drawings (PieceBuilder: the
## organs to draw), context (what PieceBuilder needs: arteries nearby)}.
var sockets: Array[Dictionary] = []
var _base_count := 0 ## Nodes in the base net; piece nodes come after.


func _init() -> void:
	_build_base_net()
	for node in nodes:
		node.pos *= BODY_SCALE
	for curve in link_curves.values():
		curve.points = _scaled(curve.points)
	for cluster in clusters:
		cluster.center *= BODY_SCALE
		cluster.radius *= BODY_SCALE
	for backdrop in backdrops:
		backdrop.center *= BODY_SCALE
		backdrop.radius *= BODY_SCALE
	_base_count = nodes.size()
	allocated[HEART] = true
	var arteries: Array[PackedVector2Array] = [] # Every artery as short straight pieces.
	for a in range(_base_count):
		for b in links[a]:
			if b > a:
				var points: PackedVector2Array = link_curves.get(Vector2i(a, b), {}).get("points", PackedVector2Array([nodes[a].pos, nodes[b].pos]))
				for i in range(1, points.size()):
					arteries.append(PackedVector2Array([points[i - 1], points[i]]))
	for entry in SOCKETS:
		var area := _scaled(get_region(entry[0]))
		if entry[1] > 0:
			area = Transform2D.FLIP_X * area
		var bounds := Rect2(area[0], Vector2.ZERO)
		for p in area:
			bounds = bounds.expand(p)
		var near := bounds.grow(PieceBuilder.ENTRY_REACH)
		var segments: Array[PackedVector2Array] = []
		for segment in arteries:
			if near.intersects(Rect2(segment[0], Vector2.ZERO).expand(segment[1]), true):
				segments.append(segment)
		var base: Array[Dictionary] = [] # Artery nodes in the body part (or on its seams) the piece can tie into.
		var reach: PackedVector2Array = Geometry2D.offset_polygon(area, 3.0 * BODY_SCALE)[0]
		for id in range(1, _base_count):
			if Geometry2D.is_point_in_polygon(nodes[id].pos, reach):
				base.append({"id": id, "pos": nodes[id].pos})
		var context := {"region": area, "segments": segments, "base": base,
				"keep_out": [[nodes[HEART].pos, HEART_KEEP_OUT * BODY_SCALE]]}
		sockets.append({"type": entry[0], "side": entry[1], "piece": null, "nodes": [], "area": area, "drawings": [], "context": context})


## e.g. "Left arm", "Head".
func get_socket_name(socket: int) -> String:
	var type_name := PuzzlePiece.get_type_name(sockets[socket].type)
	match sockets[socket].side:
		-1:
			return "Left " + type_name.to_lower()
		1:
			return "Right " + type_name.to_lower()
	return type_name


## The socket `piece` is in, or -1.
func find_piece(piece: PuzzlePiece) -> int:
	for i in sockets.size():
		if sockets[i].piece == piece:
			return i
	return -1


## The piece fits the socket's body part and isn't in another socket.
func can_place(socket: int, piece: PuzzlePiece) -> bool:
	return piece.type == sockets[socket].type and find_piece(piece) in [-1, socket]


## Puts `piece` in the socket (null empties it). The old piece's nodes go and
## the points spent on them come back; other pieces keep their taken nodes.
func set_piece(socket: int, piece: PuzzlePiece) -> bool:
	if piece and not can_place(socket, piece):
		return false
	var kept := {} # Socket -> build order indices of its taken nodes.
	for s in sockets.size():
		if s != socket:
			kept[s] = range(sockets[s].nodes.size()).filter(func(i: int) -> bool: return allocated.has(sockets[s].nodes[i]))
	sockets[socket].piece = piece
	sockets[socket].layout = null
	_build_pieces()
	for s in kept:
		for i in kept[s]:
			allocated[sockets[s].nodes[i]] = true
	changed.emit()
	return true


## Drops every piece node, then adds the nodes of the socketed pieces again
## (each piece's layout is worked out once, when it's socketed).
func _build_pieces() -> void:
	nodes.resize(_base_count)
	for id in links.keys():
		if id >= _base_count:
			links.erase(id)
		else:
			links[id] = links[id].filter(func(other: int) -> bool: return other < _base_count)
	for id in allocated.keys():
		if id >= _base_count:
			allocated.erase(id)
	for key in link_curves.keys():
		if key.y >= _base_count:
			link_curves.erase(key)
	for s in sockets.size():
		var socket: Dictionary = sockets[s]
		socket.nodes = []
		var piece: PuzzlePiece = socket.piece
		if piece == null:
			socket.drawings = []
			continue
		if socket.get("layout") == null:
			socket.layout = PieceBuilder.build(piece, socket.side, socket.context)
		var layout: Dictionary = socket.layout
		socket.drawings = layout.drawings
		for node in layout.nodes:
			var id := _add_node(node.pos, piece.attribute, PuzzlePiece.get_type_name(piece.type).to_lower())
			nodes[id].size = node.size
			nodes[id].value = PIECE_VALUES[node.size]
			nodes[id].name = node.name
			nodes[id].socket = s
			socket.nodes.append(id)
		for link in layout.links:
			_piece_link(socket.nodes[link.x], socket.nodes[link.y])
		for entry in layout.entries:
			_piece_link(entry.y, socket.nodes[entry.x])


func _piece_link(a: int, b: int) -> void:
	_link(a, b)
	link_curves[Vector2i(mini(a, b), maxi(a, b))] = {"points": PackedVector2Array([nodes[a].pos, nodes[b].pos]), "width": PIECE_LINK_WIDTH}


## The body part a piece of `type` fills, cut along the seams (body units;
## limbs on the left side).
static func get_region(type: PuzzlePiece.Type) -> PackedVector2Array:
	var half := _left_half()
	var outer_arm := _limb_edge(ARM_AXIS, ARM_WIDTHS, 1.0)
	var inner_arm := _limb_edge(ARM_AXIS, ARM_WIDTHS, -1.0)
	var outer_leg := _limb_edge(LEG_AXIS, LEG_WIDTHS, 1.0)
	var inner_leg := _limb_edge(LEG_AXIS, LEG_WIDTHS, -1.0)
	var region: Array[Vector2] = []
	match type:
		PuzzlePiece.Type.HEAD: # Top of the head down to the neck seam, both sides.
			region.assign(half.slice(0, 17))
			for i in range(16, 0, -1):
				region.append(Vector2(-half[i].x, half[i].y))
		PuzzlePiece.Type.TORSO: # Neck seam, shoulder seams, down the sides to the hip seam.
			var left: Array[Vector2] = [Vector2(-20, -192), Vector2(-38, -188), Vector2(-54, -186), Vector2(-56, -186), Vector2(-58, -158),
					Vector2(-51, -125), Vector2(-49, -105), Vector2(-46, -80), Vector2(-45, -62), Vector2(-50, -35), Vector2(-55, -8),
					Vector2(-32, 0), Vector2(-2, 10)]
			region.assign(left)
			for i in range(left.size() - 1, -1, -1):
				region.append(Vector2(-left[i].x, left[i].y))
		PuzzlePiece.Type.ARM: # Shoulder seam, round the shoulder, down the outside to the wrist, up the inside.
			region.assign([Vector2(-56, -186), Vector2(-66, -186), Vector2(-74, -183), Vector2(-79, -178)])
			region.append_array(outer_arm)
			for i in range(inner_arm.size() - 1, 0, -1):
				region.append(inner_arm[i])
			region.append_array([Vector2(-51, -125), Vector2(-58, -158)])
		PuzzlePiece.Type.HAND:
			region.append(outer_arm[-1])
			region.append_array(_hand())
			region.append(inner_arm[-1])
		PuzzlePiece.Type.LEG: # Hip seam, down the inside to the ankle, up the outside.
			region.assign([Vector2(-55, -8), Vector2(-32, 0), Vector2(-2, 10)])
			for i in range(1, inner_leg.size()):
				region.append(inner_leg[i])
			for i in range(outer_leg.size() - 1, -1, -1):
				region.append(outer_leg[i])
		PuzzlePiece.Type.FOOT:
			region.append(outer_leg[-1])
			region.append_array(_foot(LEG_AXIS[-1]))
			region.append(inner_leg[-1])
	return PackedVector2Array(region)

static func get_attribute_name(attribute: Attribute) -> String:
	return ["Strength", "Dexterity", "Intelligence"][attribute]


## What the attribute does (Stats.PER_TEN, Stats.POINT_EVERY).
static func get_attribute_effect(attribute: Attribute) -> String:
	return ["every 10: +1 maximum force field; every 100: +1 support skill point",
			"every 10: +4 maximum life; every 100: +1 passive point",
			"every 10: +2 maximum mana; every 100: +1 active skill point"][attribute]


## Stat id of an attribute (Stats).
static func get_attribute_stat(attribute: Attribute) -> StringName:
	return [&"strength", &"dexterity", &"intelligence"][attribute]


## Every modifier the taken nodes give (Stats): attributes from travel and
## piece nodes, the stat text of cluster nodes (what StatText can read).
func get_modifiers() -> Array:
	var mods := []
	for attribute in [Attribute.STRENGTH, Attribute.DEXTERITY, Attribute.INTELLIGENCE]:
		var value := get_attribute(attribute)
		if value != 0:
			mods.append(Stats.mod(get_attribute_stat(attribute), Stats.Kind.FLAT, value))
	for id in allocated:
		var node: Dictionary = nodes[id]
		if node.kind != "travel" and node.stat != "":
			mods.append_array(StatText.parse(node.stat))
	return mods


static func get_attribute_color(attribute: Attribute) -> Color:
	return [Color(0.85, 0.22, 0.18), Color(0.3, 0.78, 0.35), Color(0.3, 0.5, 0.95)][attribute]


## Points spent: taken nodes, not counting the heart.
func get_spent() -> int:
	return allocated.size() - 1


## Sum of `attribute` over the taken nodes.
func get_attribute(attribute: Attribute) -> int:
	var total := 0
	for id in allocated:
		var node: Dictionary = nodes[id]
		if not node.heart and node.attribute == attribute:
			total += node.value
	return total


## Not taken yet, but linked to a taken node.
func can_allocate(id: int) -> bool:
	if allocated.has(id):
		return false
	for other in links[id]:
		if allocated.has(other):
			return true
	return false


## Taken, not the heart, and every other taken node still reaches the heart without it.
func can_refund(id: int) -> bool:
	if not allocated.has(id) or id == HEART:
		return false
	var reached := {HEART: true}
	var open: Array[int] = [HEART]
	while not open.is_empty():
		for other in links[open.pop_back()]:
			if other != id and allocated.has(other) and not reached.has(other):
				reached[other] = true
				open.append(other)
	return reached.size() == allocated.size() - 1


func allocate(id: int) -> bool:
	if not can_allocate(id):
		return false
	allocated[id] = true
	changed.emit()
	return true


func refund(id: int) -> bool:
	if not can_refund(id):
		return false
	allocated.erase(id)
	changed.emit()
	return true


## Arm and leg centre lines (left side, body units, shoulder/hip first) and
## half widths at each point: a broad, muscular build.
## Proportions follow a 9-head figure (a head is about 59 body units): chin
## at 1, shoulders at 1 1/3, elbows and waist at 3 1/2, groin and wrists at
## 4 2/3, knees at 7, ankles at 9. The arms hang down beside the body.
const ARM_AXIS: Array[Vector2] = [Vector2(-62, -172), Vector2(-66, -125), Vector2(-70, -66), Vector2(-72, -35), Vector2(-74, 3)]
const ARM_WIDTHS: Array[float] = [18.0, 15.0, 11.0, 12.0, 8.0]
const LEG_AXIS: Array[Vector2] = [Vector2(-28, 10), Vector2(-30, 70), Vector2(-33, 140), Vector2(-34, 172), Vector2(-35, 225), Vector2(-35, 250)]
const LEG_WIDTHS: Array[float] = [27.0, 23.0, 15.0, 17.0, 11.0, 8.0]
## Fingers, thumb first, in hand coordinates (hand_point): [knuckle, angle in
## degrees toward the thumb, length, half width]. Long and spread so a
## cluster can run along each (Jacob).
const FINGERS := [[Vector2(11, 9), 50.0, 19.0, 2.6], [Vector2(25, 6.8), 12.0, 21.0, 2.2],
		[Vector2(26, 2.3), 3.0, 23.0, 2.3], [Vector2(25.5, -2.3), -6.0, 21.0, 2.2], [Vector2(24, -6.6), -15.0, 17.0, 1.9]]
## Toes, little toe first, in foot coordinates (foot_local), as FINGERS.
const TOES := [[Vector2(33, 11), 10.0, 7.0, 1.9], [Vector2(36.5, 6.7), 5.0, 8.0, 2.0], [Vector2(38.5, 2.4), 0.0, 8.5, 2.0],
		[Vector2(39.5, -2.0), -3.0, 9.0, 2.1], [Vector2(38, -9.2), -5.0, 10.5, 3.4]]
const FOOT_SCALE := 0.75 ## The foot shape is drawn big; this sizes it to the body.
const FOOT_TURN := 0.52 ## Radians the feet turn outward (about 30 degrees), showing the heel.


## The body silhouette (tree units) as one closed shape: drawn from the left
## half, mirrored, then smoothed.
static func get_body_outline() -> Array[PackedVector2Array]:
	var half := _left_half()
	var shape := PackedVector2Array(half)
	for i in range(half.size() - 1, -1, -1):
		if half[i].x < -0.01: # The centre points (top of the head, crotch) only once.
			shape.append(Vector2(-half[i].x, half[i].y))
	return [_scaled(_chaikin(shape, 2))]


## Lines drawn on the body (tree units): faint muscle lines ({points}) and
## dashed seams between body regions ({points, seam: true}), hinting at the
## pieces the body is made of.
static func get_body_details() -> Array[Dictionary]:
	var wrist: Vector2 = ARM_AXIS[-1]
	var hand_dir: Vector2 = (ARM_AXIS[-1] - ARM_AXIS[-2]).normalized()
	var hand_side := Vector2(-hand_dir.y, hand_dir.x) * ARM_WIDTHS[-1]
	var ankle: Vector2 = LEG_AXIS[-1]
	var mirrored := [ # Left side; each also drawn mirrored.
		{"points": [Vector2(-4, -186), Vector2(-20, -189), Vector2(-38, -187), Vector2(-54, -184)]}, # Collarbone.
		{"points": [Vector2(-3, -150), Vector2(-18, -140), Vector2(-36, -142), Vector2(-50, -154)]}, # Chest.
		{"points": [Vector2(-3, -122), Vector2(-17, -124)]}, # Abs.
		{"points": [Vector2(-3, -104), Vector2(-18, -105)]},
		{"points": [Vector2(-3, -86), Vector2(-16, -86)]},
		{"points": [Vector2(-42, -50), Vector2(-30, -20), Vector2(-12, 2)]}, # Hip line.
		{"points": [Vector2(-40, 132), Vector2(-36, 126), Vector2(-29, 126), Vector2(-26, 132)]}, # Kneecap.
		{"points": [Vector2(-39, 150), Vector2(-33, 154), Vector2(-27, 150)]},
		{"points": [Vector2(-56, -186), Vector2(-58, -158), Vector2(-51, -125)], "seam": true}, # Shoulder.
		{"points": [wrist + hand_side, wrist - hand_side], "seam": true}, # Wrist.
		{"points": [Vector2(-55, -8), Vector2(-32, 0), Vector2(-2, 10)], "seam": true}, # Hip.
		{"points": [ankle + Vector2(-8, 0), ankle + Vector2(8, 0)], "seam": true}, # Ankle.
		{"points": [Vector2(-3, -247), Vector2(-8, -249), Vector2(-15, -247)]}, # Brow.
		{"points": [Vector2(-17, -236), Vector2(-12, -231)]}, # Cheekbone.
		{"points": [Vector2(-19, -217), Vector2(-12, -210), Vector2(-5, -207), Vector2(0, -206)]}, # Jawline.
		{"points": [Vector2(-11, -207), Vector2(-4, -192)]}, # Neck muscle.
	]
	var details: Array[Dictionary] = [
		{"points": [Vector2(0, -186), Vector2(0, -78)]}, # Sternum and the line down the abs.
		{"points": _ellipse(Vector2(0, -70), Vector2(2.2, 3), 10), "closed": true}, # Navel.
		{"points": [Vector2(-20, -192), Vector2(20, -192)], "seam": true}, # Neck.
	]
	for detail in mirrored:
		details.append(detail)
		var flipped: Dictionary = detail.duplicate()
		flipped.points = detail.points.map(func(p: Vector2) -> Vector2: return Vector2(-p.x, p.y))
		details.append(flipped)
	for detail in details:
		detail.points = _scaled(PackedVector2Array(detail.points))
	return details


## Left half of the silhouette, top of the head down the outside to the crotch.
static func _left_half() -> Array[Vector2]:
	var points: Array[Vector2] = [
		Vector2(0, -273), Vector2(-11, -271), Vector2(-18, -265), Vector2(-22, -256), Vector2(-23, -247), # Skull.
		Vector2(-22.5, -242), # Temple.
		Vector2(-24.5, -243), Vector2(-26, -238), Vector2(-26, -231), Vector2(-25, -226), Vector2(-23, -223), # Ear.
		Vector2(-21.5, -221), Vector2(-20, -216), Vector2(-16, -211), # Jaw angle.
		Vector2(-14, -206), Vector2(-15, -199), Vector2(-20, -192), # Neck.
		Vector2(-38, -188), Vector2(-54, -186), Vector2(-66, -186), Vector2(-74, -183), Vector2(-79, -178), # Trapezius, round of the shoulder.
	]
	points.append_array(_limb_edge(ARM_AXIS, ARM_WIDTHS, 1.0)) # Outside of the arm, shoulder to wrist.
	points.append_array(_hand())
	var inner_arm := _limb_edge(ARM_AXIS, ARM_WIDTHS, -1.0)
	for i in range(inner_arm.size() - 1, 0, -1): # Inside of the arm, wrist up to where it meets the chest.
		points.append(inner_arm[i])
	points.append_array([Vector2(-49, -105), Vector2(-46, -80), Vector2(-45, -62), Vector2(-50, -35),
			Vector2(-55, -8)]) # Side of the torso below the arm: waist, hip.
	points.append_array(_limb_edge(LEG_AXIS, LEG_WIDTHS, 1.0)) # Outside of the leg.
	points.append_array(_foot(LEG_AXIS[-1]))
	var inner_leg := _limb_edge(LEG_AXIS, LEG_WIDTHS, -1.0)
	for i in range(inner_leg.size() - 1, -1, -1):
		points.append(inner_leg[i])
	points.append(Vector2(0, 14)) # Crotch.
	return points


## One edge of a limb: `side` 1 = outside (away from the body), -1 = inside.
static func _limb_edge(axis: Array[Vector2], widths: Array[float], side: float) -> Array[Vector2]:
	var edge: Array[Vector2] = []
	for i in axis.size():
		var tangent := (axis[mini(i + 1, axis.size() - 1)] - axis[maxi(i - 1, 0)]).normalized()
		edge.append(axis[i] + Vector2(-tangent.y, tangent.x) * widths[i] * side)
	return edge


## The left hand, palm forward, from the outside of the wrist round the thumb
## and four fingers to the inside (body units). Fingers long and spread
## (FINGERS), so clusters can run along them.
static func _hand() -> Array[Vector2]:
	var local: Array[Vector2] = [Vector2(1, 8.6), Vector2(5, 9.8)]
	local.append_array(_digits(FINGERS))
	local.append_array([Vector2(17, -10), Vector2(9, -10), Vector2(2, -8.6)])
	var points: Array[Vector2] = []
	for p in local:
		points.append(hand_point(p))
	return points


## Hand coordinates (u from the wrist toward the fingertips, v toward the
## thumb, body units) to body units, left hand.
static func hand_point(p: Vector2) -> Vector2:
	var wrist: Vector2 = ARM_AXIS[-1]
	var direction: Vector2 = (ARM_AXIS[-1] - ARM_AXIS[-2]).normalized()
	return wrist + direction * p.x + Vector2(-direction.y, direction.x) * p.y


## Foot coordinates (foot_local) to body units, left foot.
static func foot_point(p: Vector2) -> Vector2:
	var local := foot_local(p)
	return LEG_AXIS[-1] + Vector2(-local.x, local.y) * FOOT_SCALE


## The outline round a row of digits ([root, angle in degrees toward +y,
## length, half width], in order from +y to -y): up one side of each, round
## its tip, down the other, a web between neighbours.
static func _digits(digits: Array) -> Array[Vector2]:
	var points: Array[Vector2] = []
	var last_dir := Vector2.ZERO
	for digit in digits:
		var root: Vector2 = digit[0]
		var a := deg_to_rad(digit[1])
		var length: float = digit[2]
		var hw: float = digit[3]
		var d := Vector2(cos(a), sin(a))
		var p := Vector2(-d.y, d.x)
		if last_dir != Vector2.ZERO:
			points.append((points[-1] + root + p * hw) * 0.5 + (d + last_dir).normalized() * 0.8)
		points.append(root + p * hw)
		var tip_mid := root + d * (length - hw)
		for k in 7:
			var t := PI * k / 6.0
			points.append(tip_mid + (p * cos(t) + d * sin(t)) * hw)
		points.append(root - p * hw)
		last_dir = d
	return points


## The left foot, turned out so the heel and the length of the foot show:
## from the outer ankle down the outside, round the toes (TOES, little toe
## outside, big toe lowest) and back up the arch to the heel. In foot
## coordinates (see foot_local()).
static func _foot(ankle: Vector2) -> Array[Vector2]:
	var frame: Array[Vector2] = [Vector2(2, 8.5), Vector2(14, 10.5), Vector2(24, 12.5), Vector2(30, 13.5)] # Outer edge.
	frame.append_array(_digits(TOES))
	frame.append_array([Vector2(30, -14), Vector2(20, -11.5), Vector2(10, -10), Vector2(3, -10), # Arch.
		Vector2(-3, -9), Vector2(-7, -5.5), Vector2(-8.5, -1), Vector2(-7, 3)]) # Heel.
	var points: Array[Vector2] = []
	for p in frame:
		var local := foot_local(p)
		points.append(ankle + Vector2(-local.x, local.y) * FOOT_SCALE)
	return points


## Foot coordinates (a along the foot from the ankle toward the toes, b
## across it, + = outer side) to the foot's local ones (x outward, y down from
## the ankle). The foot is turned out by FOOT_TURN.
static func foot_local(p: Vector2) -> Vector2:
	var along := Vector2(sin(FOOT_TURN), cos(FOOT_TURN))
	var across := Vector2(along.y, -along.x)
	return Vector2(0, 6) + along * p.x + across * p.y


## Chaikin corner cutting on a closed shape: rounds the corners, never overshoots.
static func _chaikin(shape: PackedVector2Array, iterations: int) -> PackedVector2Array:
	for _i in iterations:
		var smooth := PackedVector2Array()
		for i in shape.size():
			var a := shape[i]
			var b := shape[(i + 1) % shape.size()]
			smooth.append(a.lerp(b, 0.25))
			smooth.append(a.lerp(b, 0.75))
		shape = smooth
	return shape


static func _scaled(shape: PackedVector2Array) -> PackedVector2Array:
	return Transform2D.IDENTITY.scaled(Vector2.ONE * BODY_SCALE) * shape


## Built in body units; _init scales it. The arteries follow the real ones.
func _build_base_net() -> void:
	var str_ := Attribute.STRENGTH
	var dex := Attribute.DEXTERITY
	var int_ := Attribute.INTELLIGENCE
	_add_node(Vector2(4, -140), str_, "heart", true) # Just left of centre, like a real heart.

	# Head (INT): hand-made (HeadLayout, Jacob's sketch): a highway diamond round
	# the face, clusters shaped like the organs.
	landmarks["head"] = HeadLayout.build(self)

	# Torso (STR): hand-made (TorsoLayout). Below the heart the spine is the
	# way down to the intestine coil round the navel; the leg arteries start
	# from the pelvis node under the coil.
	var pelvis := _add_node(Vector2(0, -40), str_, "torso")
	landmarks["pelvis"] = pelvis
	var thoracic := {}
	for side in [-1.0, 1.0]:
		var name := "left" if side < 0.0 else "right"
		# Arm: the subclavian over the collarbone (STR), then the hand-made arm
		# (ArmLayout: STR to the elbow, DEX to the wrist), then the palm (DEX).
		var subclavian := _artery(HEART, [Vector2(side * 10, -166), Vector2(side * 30, -180), Vector2(side * 50, -180),
				Vector2(side * 60, -168)], 20.0, str_, "arm", 1.3)
		var wrist := ArmLayout.build(self, side, subclavian[-1])
		landmarks[name + "_hand"] = HandLayout.build(self, side, wrist)

		# Leg (DEX): common iliac from the pelvis down across the groin, then the
		# hand-made leg (LegLayout: down the inner thigh, behind the knee, down the
		# shin) and the hand-made foot (FootLayout).
		var iliac := _artery(pelvis, [Vector2(side * 12, -28), Vector2(side * 22, 0)], 18.0, dex, "leg", 1.4)
		var foot := LegLayout.build(self, side, iliac[-1])
		landmarks[name + "_foot"] = FootLayout.build(self, side, foot)

		# Torso (STR): the internal thoracic artery, from the subclavian down
		# beside the sternum to join the iliac, a loop of its own; the torso's
		# highway (the chest and flank clusters hang off it).
		thoracic[side] = _artery(subclavian[1], [Vector2(side * 24, -150), Vector2(side * 26, -100), Vector2(side * 20, -60)],
				14.0, str_, "torso", 0.8, iliac[1])
	TorsoLayout.build(self, pelvis, thoracic)


## A main vein from node `from` through `points`, smoothed into a curve, with
## nodes about `spacing` apart along it. With `to`, it ends by joining that
## existing node. `width` is how thick it's drawn. Returns its node ids in
## order, from `from` to its last node (or `to`).
func _artery(from: int, points: Array, spacing: float, attribute: Attribute, region: String, width := 1.0, to := -1) -> Array[int]:
	var control: Array[Vector2] = [nodes[from].pos]
	for point in points:
		control.append(point)
	if to >= 0:
		control.append(nodes[to].pos)
	var curve := _catmull_rom(control, 8)
	var distances: Array[float] = [0.0] # Along the curve, at each of its points.
	for i in range(1, curve.size()):
		distances.append(distances[-1] + curve[i - 1].distance_to(curve[i]))
	var length: float = distances[-1]
	var count := maxi(1, roundi(length / spacing))
	var ids: Array[int] = [from]
	for n in range(1, count + 1):
		var id := to
		if n < count or to < 0:
			id = _add_node(_along(curve, distances, length * n / count), attribute, region)
		_link(ids[-1], id)
		link_curves[Vector2i(mini(ids[-1], id), maxi(ids[-1], id))] = {
			"points": _curve_part(curve, distances, length * (n - 1) / count, length * n / count), "width": width}
		ids.append(id)
	return ids


## A smooth curve through `points` (Catmull-Rom), `steps` points per span.
static func _catmull_rom(points: Array[Vector2], steps: int) -> Array[Vector2]:
	var curve: Array[Vector2] = [points[0]]
	for i in points.size() - 1:
		var p0 := points[maxi(i - 1, 0)]
		var p1 := points[i]
		var p2 := points[i + 1]
		var p3 := points[mini(i + 2, points.size() - 1)]
		for s in range(1, steps + 1):
			var t := float(s) / steps
			curve.append(0.5 * ((2.0 * p1) + (p2 - p0) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t * t
					+ (3.0 * p1 - p0 - 3.0 * p2 + p3) * t * t * t))
	return curve


## Point `distance` along `curve` (`distances` from _artery).
static func _along(curve: Array[Vector2], distances: Array[float], distance: float) -> Vector2:
	for i in range(1, curve.size()):
		if distance <= distances[i]:
			var span := distances[i] - distances[i - 1]
			return curve[i - 1].lerp(curve[i], (distance - distances[i - 1]) / maxf(span, 0.001))
	return curve[-1]


## The stretch of `curve` from distance `start` to `end`.
static func _curve_part(curve: Array[Vector2], distances: Array[float], start: float, end: float) -> PackedVector2Array:
	var part := PackedVector2Array([_along(curve, distances, start)])
	for i in curve.size():
		if distances[i] > start and distances[i] < end:
			part.append(curve[i])
	part.append(_along(curve, distances, end))
	return part


## A chain of +1 nodes at `points`, linked one after another starting from
## node `from`. Returns the last node's id.
func _vein(from: int, points: Array, attribute: Attribute, region: String) -> int:
	var previous := from
	for point in points:
		var id := _add_node(point, attribute, region)
		_link(previous, id)
		previous = id
	return previous


func _add_node(pos: Vector2, attribute: Attribute, region: String, heart := false) -> int:
	var id := nodes.size()
	nodes.append({"id": id, "pos": pos, "attribute": attribute, "value": TRAVEL_VALUE, "region": region, "heart": heart,
			"size": 0, "name": "", "socket": -1, "kind": "travel", "cluster": -1, "icon": "", "stat": ""})
	links[id] = []
	return id


func _link(a: int, b: int) -> void:
	links[a].append(b)
	links[b].append(a)


static func _ellipse(center: Vector2, radius: Vector2, points := 24) -> PackedVector2Array:
	var shape := PackedVector2Array()
	for i in points:
		var angle := TAU * i / points
		shape.append(center + Vector2(cos(angle) * radius.x, sin(angle) * radius.y))
	return shape


## Takes every point back (the heart stays).
func reset() -> void:
	allocated = {HEART: true}
	changed.emit()
