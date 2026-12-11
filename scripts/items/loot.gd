class_name Loot
extends RefCounted
## Loot drops (Jacob, 2026-12-10): a killed monster sometimes drops an item
## (ItemGen.random at the area level). The loot filter hides drops below a
## rarity (simple for now: all / magic and up / rare and up; a full filter
## later); hidden drops are never made. The filter is saved in
## `user://settings.cfg` ([loot] filter).
## Debug: `-- --loot` makes every kill drop, with more rares and uniques.

const DROP_CHANCE := {Enemy.Kind.CRAWLER: 0.08, Enemy.Kind.BRUTE: 0.25}
const FILTER_NAMES := ["All", "Magic+", "Rare+"]
const SETTINGS_PATH := "user://settings.cfg"

## The lowest rarity that drops (ItemData.Rarity: 0 normal, 1 magic, 2 rare).
static var filter: int = 0
static var _loaded := false
static var _debug := false


## The item a kill of `kind` drops in an area of `area` level, or null.
static func roll(kind: Enemy.Kind, area: int) -> ItemData:
	_load()
	if randf() >= (1.0 if _debug else DROP_CHANCE.get(kind, 0.1)):
		return null
	var item: ItemData
	if _debug and randf() < 0.5:  # Debug: show off the beams.
		item = ItemGen.unique(randi() % ItemGen.UNIQUES.size(), area) if randf() < 0.4 \
				else ItemGen.make(ItemGen.LINES[randi() % ItemGen.LINES.size()], randi_range(0, ItemGen.max_version(area)), ItemData.Rarity.RARE, area)
	else:
		item = ItemGen.random(area)
	return item if item.rarity >= filter else null


## The filter (loaded from the settings on first use).
static func current_filter() -> int:
	_load()
	return filter


## Cycles the filter (All -> Magic+ -> Rare+) and saves it.
static func next_filter() -> void:
	_load()
	filter = (filter + 1) % FILTER_NAMES.size()
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	cfg.set_value("loot", "filter", filter)
	cfg.save(SETTINGS_PATH)


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		filter = clampi(int(cfg.get_value("loot", "filter", 0)), 0, FILTER_NAMES.size() - 1)
	_debug = OS.is_debug_build() and "--loot" in OS.get_cmdline_user_args()
