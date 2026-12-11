class_name PieceBuilder
extends RefCounted
## Lays a puzzle piece's nodes out over its organs (OrganTemplates sized and
## shifted by the piece): rings of nodes round each organ's outline and
## inside it, or a chain along a bone, so a bigger organ gets more nodes.
## Nodes stay inside the body part, clear of the arteries and of each other;
## links never cross an artery or another link. Each cluster of linked nodes
## ties into the nearest artery node it can reach (big ones twice). The node
## at an organ's core is its notable; the most swollen organ's is the major.
## Everything here is in tree units.

const SPACING := 5.0 * PassiveTree.BODY_SCALE ## Between nodes along an outline or bone.
const ARTERY_CLEAR := 2.6 * PassiveTree.BODY_SCALE ## Nodes keep this far from the arteries.
const MIN_GAP := 3.6 * PassiveTree.BODY_SCALE ## Between any two nodes.
const OUTER_RING := 0.88 ## Outline nodes sit just inside the organ's edge; inner rings step in from there.
const MAX_LINK := 2.4 * SPACING
const ENTRY_REACH := 30.0 * PassiveTree.BODY_SCALE ## Longest link from a cluster to an artery node.
const BIG_CLUSTER := 10 ## Clusters this big tie into the arteries twice.

var _region: PackedVector2Array
var _segments: Array[PackedVector2Array] ## Artery pieces near the body part, [a, b] each.
var _base: Array[Dictionary] ## Artery nodes: {id, pos}.
var _keep_out: Array ## [center, radius] circles nothing goes into (the heart).
var _nodes: Array[Dictionary] = [] ## {pos, organ}
var _links: Array[Vector2i] = []
var _entries: Array[Vector2i] = [] ## (node, base node id)


## `context`: {region, segments, base, keep_out} (see the vars above).
## Returns {nodes: Array of {pos, size, name}, links: Array[Vector2i],
## entries: Array[Vector2i] (node index, base node id), drawings: Array of
## {fill: PackedVector2Array or line: PackedVector2Array, width, color}}.
static func build(piece: PuzzlePiece, side: int, context: Dictionary) -> Dictionary:
	var builder := PieceBuilder.new()
	builder._region = context.region
	builder._segments = context.segments
	builder._base = context.base
	builder._keep_out = context.keep_out
	return builder._build(piece, side)


func _build(piece: PuzzlePiece, side: int) -> Dictionary:
	var settings := {}
	for organ in piece.organs:
		settings[organ.id] = organ
	var drawings: Array[Dictionary] = []
	var organs: Array[Dictionary] = [] # The ones in the piece: {name, scale, center, cores: Array[int]}.
	for template in OrganTemplates.get_organs(piece.type):
		if not settings.has(template.id):
			continue # Missing from this piece.
		var scale: float = settings[template.id].get("scale", 1.0)
		var offset: Vector2 = settings[template.id].get("offset", Vector2.ZERO)
		var to_tree := func(p: Vector2) -> Vector2:
			var q: Vector2 = (template.center + (p - template.center) * scale + offset) * PassiveTree.BODY_SCALE
			return Vector2(-q.x, q.y) if side > 0 else q
		var points := _map(template.points, to_tree)
		var center: Vector2 = to_tree.call(template.center)
		var organ := organs.size()
		organs.append({"name": template.name, "scale": scale, "center": center, "cores": []})
		if template.kind == "area":
			drawings.append({"fill": PassiveTree._chaikin(points, 2), "color": template.color})
			_lay_area(organ, points, center, organs[organ])
		else:
			var curve: Array[Vector2] = []
			curve.assign(Array(points))
			drawings.append({"line": PackedVector2Array(PassiveTree._catmull_rom(curve, 6)), "width": template.width * PassiveTree.BODY_SCALE,
					"color": template.color})
			_lay_line(organ, points, organs[organ])
		for decor in template.decor:
			var curve: Array[Vector2] = []
			curve.assign(Array(_map(decor, to_tree)))
			drawings.append({"line": PackedVector2Array(PassiveTree._catmull_rom(curve, 6)), "width": 0.45 * PassiveTree.BODY_SCALE,
					"color": template.color.lightened(0.15)})
	var kept := _tie_clusters()
	return _result(kept, organs, _clipped(drawings))


## Drawings cut to the body part, so a swollen organ never spills into the next one.
func _clipped(drawings: Array[Dictionary]) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for drawing in drawings:
		if drawing.has("fill"):
			for part in Geometry2D.intersect_polygons(drawing.fill, _region):
				result.append({"fill": part, "color": drawing.color})
		else:
			for part in Geometry2D.intersect_polyline_with_polygon(drawing.line, _region):
				result.append({"line": part, "width": drawing.width, "color": drawing.color})
	return result


## Rings of nodes round the outline and inside it (more rings the bigger it
## is, so nodes grow with its area), plus the core. The organ is first cut to
## the body part, so a swollen one fills what room there is.
func _lay_area(organ: int, outline: PackedVector2Array, center: Vector2, info: Dictionary) -> void:
	var largest := 0.0
	for part in Geometry2D.intersect_polygons(outline, _region):
		if _area(part) > largest:
			largest = _area(part)
			outline = part
	if largest <= 0.0:
		return
	if not Geometry2D.is_point_in_polygon(center, outline):
		center = Vector2.ZERO
		for p in outline:
			center += p
		center /= outline.size()
	var count := maxi(1, floori(sqrt(largest / PI) / SPACING + 0.3))
	var factors := []
	for k in count:
		factors.append(OUTER_RING * (count - k) / count)
	var rings: Array = []
	for factor in factors:
		var ring := _map(outline, func(p: Vector2) -> Vector2: return center + (p - center) * factor)
		var ids: Array[int] = []
		for p in _sample(ring, true):
			ids.append(_try_add(p, organ, outline))
		rings.append(ids)
	var core := _try_add(center, organ, outline)
	info.cores = [core] if core >= 0 else []
	for ids in rings: # Round each ring.
		for i in ids.size():
			_try_link(ids[i], ids[(i + 1) % ids.size()])
	for r in range(1, rings.size()): # Each inner node to the nearest outer one.
		for id in rings[r]:
			_try_link(id, _nearest(id, rings[r - 1]))
	if core >= 0: # The core to its two nearest.
		var around: Array[int] = rings[-1].duplicate()
		for _i in 2:
			var nearest := _nearest(core, around)
			_try_link(core, nearest)
			around.erase(nearest)


## A chain of nodes along a bone; its middle node is the core.
func _lay_line(organ: int, line: PackedVector2Array, info: Dictionary) -> void:
	var ids: Array[int] = []
	for p in _sample(line, false):
		ids.append(_try_add(p, organ, PackedVector2Array()))
	for i in range(1, ids.size()):
		_try_link(ids[i - 1], ids[i])
	var middle := ids.size() / 2
	var order := range(ids.size())
	order.sort_custom(func(a: int, b: int) -> bool: return absi(a - middle) < absi(b - middle))
	for i in order:
		if ids[i] >= 0:
			info.cores = [ids[i]]
			break


## Adds a node at `pos` if there's room for it; returns its index, or -1.
func _try_add(pos: Vector2, organ: int, outline: PackedVector2Array) -> int:
	if not Geometry2D.is_point_in_polygon(pos, _region):
		return -1
	if not outline.is_empty() and not Geometry2D.is_point_in_polygon(pos, outline):
		return -1
	for segment in _segments:
		if Geometry2D.get_closest_point_to_segment(pos, segment[0], segment[1]).distance_to(pos) < ARTERY_CLEAR:
			return -1
	for base in _base:
		if base.pos.distance_to(pos) < MIN_GAP:
			return -1
	for circle in _keep_out:
		if circle[0].distance_to(pos) < circle[1]:
			return -1
	for node in _nodes:
		if node.pos.distance_to(pos) < MIN_GAP:
			return -1
	_nodes.append({"pos": pos, "organ": organ})
	return _nodes.size() - 1


func _try_link(a: int, b: int) -> void:
	if a < 0 or b < 0 or a == b or _links.has(Vector2i(a, b)) or _links.has(Vector2i(b, a)):
		return
	if _nodes[a].pos.distance_to(_nodes[b].pos) <= MAX_LINK and _is_clear(_nodes[a].pos, _nodes[b].pos, [a, b], Vector2.INF):
		_links.append(Vector2i(a, b))


## A link from `from` to `to` crosses no artery or link and passes no other
## node. `skip` are the nodes at its ends; `base_end` an artery node it ends on.
func _is_clear(from: Vector2, to: Vector2, skip: Array, base_end: Vector2) -> bool:
	for segment in _segments:
		if base_end != Vector2.INF and (segment[0].is_equal_approx(base_end) or segment[1].is_equal_approx(base_end)):
			continue
		if Geometry2D.segment_intersects_segment(from, to, segment[0], segment[1]) != null:
			return false
	for base in _base:
		if base.pos != base_end and Geometry2D.get_closest_point_to_segment(base.pos, from, to).distance_to(base.pos) < ARTERY_CLEAR:
			return false
	var others: Array[PackedVector2Array] = [] # Every link and tie so far.
	for link in _links:
		others.append(PackedVector2Array([_nodes[link.x].pos, _nodes[link.y].pos]))
	for entry in _entries:
		others.append(PackedVector2Array([_nodes[entry.x].pos, _base_pos(entry.y)]))
	for other in others:
		if other[0] in [from, to] or other[1] in [from, to]:
			continue
		if Geometry2D.segment_intersects_segment(from, to, other[0], other[1]) != null:
			return false
	for i in _nodes.size():
		if not i in skip and Geometry2D.get_closest_point_to_segment(_nodes[i].pos, from, to).distance_to(_nodes[i].pos) < MIN_GAP * 0.5:
			return false
	return true


## Ties every cluster of linked nodes into the arteries; clusters that can't
## reach one are dropped. Returns which nodes are kept.
func _tie_clusters() -> Array[bool]:
	var cluster := range(_nodes.size())
	var find := func(i: int) -> int:
		while cluster[i] != i:
			i = cluster[i]
		return i
	for link in _links:
		cluster[find.call(link.x)] = find.call(link.y)
	var members := {}
	for i in _nodes.size():
		members.get_or_add(find.call(i), []).append(i)
	var kept: Array[bool] = []
	kept.resize(_nodes.size())
	for group in members.values():
		var pairs := [] # [distance, node, base] for every node and artery node in reach.
		for i in group:
			for base in _base:
				var distance: float = _nodes[i].pos.distance_to(base.pos)
				if distance <= ENTRY_REACH:
					pairs.append([distance, i, base])
		pairs.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
		var tied: Array[int] = []
		for pair in pairs:
			if tied.size() >= (2 if group.size() >= BIG_CLUSTER else 1):
				break
			if not tied.is_empty() and _nodes[pair[1]].pos.distance_to(_nodes[tied[0]].pos) < SPACING * 5.0:
				continue # A second tie from the far side of the cluster.
			if _is_clear(_nodes[pair[1]].pos, pair[2].pos, [pair[1]], pair[2].pos):
				_entries.append(Vector2i(pair[1], pair[2].id))
				tied.append(pair[1])
		for i in group:
			kept[i] = not tied.is_empty()
	return kept


func _result(kept: Array[bool], organs: Array[Dictionary], drawings: Array[Dictionary]) -> Dictionary:
	var index := {} # Old node index -> new.
	var nodes: Array[Dictionary] = []
	for i in _nodes.size():
		if kept[i]:
			index[i] = nodes.size()
			nodes.append({"pos": _nodes[i].pos, "size": 0, "name": ""})
	var major := -1
	for o in organs.size():
		var cores: Array = organs[o].cores.filter(func(i: int) -> bool: return kept[i])
		if cores.is_empty(): # The core was left out: the organ's kept node nearest its centre.
			for i in _nodes.size():
				if kept[i] and _nodes[i].organ == o and (cores.is_empty()
						or _nodes[i].pos.distance_to(organs[o].center) < _nodes[cores[0]].pos.distance_to(organs[o].center)):
					cores = [i]
		if cores.is_empty():
			continue
		var node: Dictionary = nodes[index[cores[0]]]
		node.size = 1
		node.name = _describe(organs[o].name, organs[o].scale)
		if major < 0 or organs[o].scale > organs[major].scale:
			major = o
		organs[o].core = index[cores[0]]
	if major >= 0:
		nodes[organs[major].core].size = 2
	var links: Array[Vector2i] = []
	for link in _links:
		if kept[link.x]:
			links.append(Vector2i(index[link.x], index[link.y]))
	var entries: Array[Vector2i] = []
	for entry in _entries:
		entries.append(Vector2i(index[entry.x], entry.y))
	return {"nodes": nodes, "links": links, "entries": entries, "drawings": drawings}


## e.g. "Swollen Liver", "Withered Left Eye", "Mouth".
static func _describe(organ_name: String, scale: float) -> String:
	if scale >= 1.3:
		return "Swollen " + organ_name
	if scale <= 0.8:
		return "Withered " + organ_name
	return organ_name


func _base_pos(id: int) -> Vector2:
	for base in _base:
		if base.id == id:
			return base.pos
	return Vector2.INF


func _nearest(id: int, candidates: Array) -> int:
	var best := -1
	if id < 0:
		return best
	for other in candidates:
		if other >= 0 and other != id and (best < 0
				or _nodes[other].pos.distance_to(_nodes[id].pos) < _nodes[best].pos.distance_to(_nodes[id].pos)):
			best = other
	return best


## Points about SPACING apart along `points` (round the closed outline, or
## end to end along an open line).
static func _sample(points: PackedVector2Array, closed: bool) -> PackedVector2Array:
	var path := PackedVector2Array(points)
	if closed:
		path.append(points[0])
	var length := _length(points, closed)
	var count := maxi(3 if closed else 2, roundi(length / SPACING) + (0 if closed else 1))
	var step := length / (count if closed else count - 1)
	var result := PackedVector2Array()
	var travelled := 0.0
	var i := 0
	for n in count:
		var target := n * step
		while i < path.size() - 2 and travelled + path[i].distance_to(path[i + 1]) < target:
			travelled += path[i].distance_to(path[i + 1])
			i += 1
		var span := path[i].distance_to(path[i + 1])
		result.append(path[i].lerp(path[i + 1], clampf((target - travelled) / maxf(span, 0.001), 0.0, 1.0)))
	return result


static func _area(polygon: PackedVector2Array) -> float:
	var twice := 0.0
	for i in polygon.size():
		twice += polygon[i].cross(polygon[(i + 1) % polygon.size()])
	return absf(twice) * 0.5


static func _length(points: PackedVector2Array, closed: bool) -> float:
	var length := 0.0
	for i in range(1, points.size()):
		length += points[i - 1].distance_to(points[i])
	if closed:
		length += points[-1].distance_to(points[0])
	return length


static func _map(points: PackedVector2Array, transform: Callable) -> PackedVector2Array:
	var result := PackedVector2Array()
	for p in points:
		result.append(transform.call(p))
	return result
