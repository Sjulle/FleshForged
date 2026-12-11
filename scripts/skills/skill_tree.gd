class_name SkillTree
extends RefCounted
## One skill's own tree (design doc: each skill has its own tree, like Last
## Epoch; Jacob: the tree is shaped like the skill). Nodes sit at positions in
## tree space (any units; the tree screen fits them to its frame) and link to
## their neighbours. You start on the start node; a node can take a point if it
## links to a node that has one. Small nodes take several points, each adding
## its `stats`; big nodes take one and switch on a `flag` (the skill reads it).
## Points come from the player's pool (`Player.tree_points_free`: levels, INT, debug extras).

enum Kind { START, SMALL, BIG }

## A node: id, name, kind, position, most points, stats per point
## (stat -> amount), flag (big nodes), description.
class TreeNode:
	var id: StringName
	var name: String
	var kind: Kind
	var pos: Vector2
	var max_points: int = 1
	var stats: Dictionary = {}
	var flag: StringName
	var text: String
	var links: Array[StringName] = []
	## Nodes sharing a group: only one of them can be taken (Life Flask's choices).
	var group: StringName

var skill: StringName
var nodes: Dictionary = {}  # id -> TreeNode
var start: StringName
var points: Dictionary = {}  # id -> points spent there
## How the tree screen words one point of a stat: stat -> "%d%% more damage".
var stat_text: Dictionary = {}
## The skill's shape drawn behind the nodes, in tree space: filled iron
## shapes (each outlined) and bands ([points, width]: open polylines drawn
## over them, like the fireball's ring or a bowstring).
var shapes: Array[PackedVector2Array] = []
var bands: Array = []

## Emitted when points change (the tree screen and the skill listen).
signal changed


func add(id: StringName, node_name: String, kind: Kind, pos: Vector2, max_points: int = 1,
		stats: Dictionary = {}, flag: StringName = &"", text: String = "") -> TreeNode:
	var node := TreeNode.new()
	node.id = id
	node.name = node_name
	node.kind = kind
	node.pos = pos
	node.max_points = max_points
	node.stats = stats
	node.flag = flag
	node.text = text
	nodes[id] = node
	if kind == Kind.START:
		start = id
	return node


func link(a: StringName, b: StringName) -> void:
	if not b in (nodes[a] as TreeNode).links:
		(nodes[a] as TreeNode).links.append(b)
		(nodes[b] as TreeNode).links.append(a)


func node(id: StringName) -> TreeNode:
	return nodes.get(id)


func points_in(id: StringName) -> int:
	return points.get(id, 0)


## Whether `id` counts as reached (the start, or any point in it).
func taken(id: StringName) -> bool:
	return id == start or points_in(id) > 0


func spent() -> int:
	var total := 0
	for id in points:
		total += points[id]
	return total


## Whether `id` can take one more point, with `free` points left in the pool.
func can_add(id: StringName, free: int) -> bool:
	var n := node(id)
	if n == null or n.kind == Kind.START or free <= 0 or points_in(id) >= n.max_points:
		return false
	if blocked(id):
		return false
	for other in n.links:
		if taken(other):
			return true
	return false


## Whether another node of `id`'s group is taken (only one per group).
func blocked(id: StringName) -> bool:
	var n := node(id)
	if n == null or n.group == &"":
		return false
	for other in nodes:
		if other != id and (nodes[other] as TreeNode).group == n.group and points_in(other) > 0:
			return true
	return false


func add_point(id: StringName) -> void:
	points[id] = points_in(id) + 1
	changed.emit()


## Takes every point back.
func reset() -> void:
	points.clear()
	changed.emit()


## The sum of a stat over every point spent (e.g. &"damage" 0.24 = +24%).
func stat(key: StringName) -> float:
	var total := 0.0
	for id in points:
		total += float((nodes[id] as TreeNode).stats.get(key, 0.0)) * points[id]
	return total


## What one point in a small node gives, for the tree screen.
func stat_line(n: TreeNode) -> String:
	var lines: Array[String] = []
	for key in n.stats:
		lines.append(stat_text.get(key, String(key) + " %d%%") % roundi(absf(float(n.stats[key])) * 100.0))
	return ", ".join(lines)


## Whether a big node's flag is on.
func has(flag: StringName) -> bool:
	for id in points:
		if (nodes[id] as TreeNode).flag == flag and points[id] > 0:
			return true
	return false
