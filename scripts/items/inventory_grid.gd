class_name InventoryGrid
extends RefCounted
## A backpack grid: items cover `item.size` cells from their top-left cell.
## Copied from ProjectWorldscar unchanged.

signal changed

var width := 10
var height := 4
## Each entry: {item: ItemData, pos: Vector2i (top-left cell)}.
var entries: Array[Dictionary] = []


func _init(p_width := 10, p_height := 4) -> void:
	width = p_width
	height = p_height


func get_rect(entry: Dictionary) -> Rect2i:
	return Rect2i(entry.pos, entry.item.size)


func in_bounds(item: ItemData, pos: Vector2i) -> bool:
	return pos.x >= 0 and pos.y >= 0 and pos.x + item.size.x <= width and pos.y + item.size.y <= height


## Entries that `item` placed at `pos` would cover.
func get_overlapping(item: ItemData, pos: Vector2i) -> Array[Dictionary]:
	var area := Rect2i(pos, item.size)
	var found: Array[Dictionary] = []
	for entry in entries:
		if get_rect(entry).intersects(area):
			found.append(entry)
	return found


func get_entry_at(cell: Vector2i) -> Dictionary:
	for entry in entries:
		if get_rect(entry).has_point(cell):
			return entry
	return {}


func can_place(item: ItemData, pos: Vector2i) -> bool:
	return in_bounds(item, pos) and get_overlapping(item, pos).is_empty()


func place(item: ItemData, pos: Vector2i) -> bool:
	if not can_place(item, pos):
		return false
	entries.append({item = item, pos = pos})
	changed.emit()
	return true


func remove(entry: Dictionary) -> void:
	entries.erase(entry)
	changed.emit()


## First free spot scanning columns left to right, top to bottom (D2-style); (-1, -1) if full.
func find_free(item: ItemData) -> Vector2i:
	for x in width - item.size.x + 1:
		for y in height - item.size.y + 1:
			if can_place(item, Vector2i(x, y)):
				return Vector2i(x, y)
	return Vector2i(-1, -1)


func add(item: ItemData) -> bool:
	var pos := find_free(item)
	return pos.x >= 0 and place(item, pos)
