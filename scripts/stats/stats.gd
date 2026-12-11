class_name Stats
extends RefCounted
## The character's stats, PoE style (docs/systems/stats.md). Every source
## (passive tree, gear, shrine buffs, later body parts) hands in a list of
## modifiers with `set_source()`; a stat's total is
## (base + flat) x (1 + sum of increased) x (product of more).
## Increased and more values are in percent (20 = 20%).
## Attributes give resources every 10 points and tree points every 100
## (Jacob): see the constants below.
## Stats that are only multipliers (damage, speeds, area) have no base: read
## them with `scale()`, not `total()`.

signal changed

enum Kind { FLAT, INCREASED, MORE }

## Before any modifier. Placeholders to tune (no enemy hits back yet).
const BASE := {&"max_life": 50.0, &"max_mana": 40.0, &"max_ff": 0.0, &"ff_regen": 0.0, &"mana_regen": 2.0}
## Every 10 points of an attribute: STR +1 max FF, DEX +4 max life, INT +2 max mana (Jacob).
const PER_TEN := {&"strength": [&"max_ff", 1.0], &"dexterity": [&"max_life", 4.0],
		&"intelligence": [&"max_mana", 2.0]}
## Every 100 points of an attribute: +1 point of a tree (Jacob).
const POINT_EVERY := 100

## Names on the stats sheet, in its order; stats not listed show their id in words.
const NAMES := {
	&"strength": "Strength", &"dexterity": "Dexterity", &"intelligence": "Intelligence",
	&"max_life": "Maximum life", &"max_mana": "Maximum mana", &"max_ff": "Maximum force field",
	&"ff_regen": "Force field regenerated per second",
	&"mana_regen": "Mana regenerated per second",
	&"damage": "Damage", &"melee_damage": "Melee damage", &"ranged_damage": "Ranged damage",
	&"spell_damage": "Spell damage", &"projectile_damage": "Projectile damage",
	&"bow_damage": "Bow damage", &"arrow_damage": "Arrow damage",
	&"physical_damage": "Physical damage", &"fire_damage": "Fire damage", &"cold_damage": "Cold damage",
	&"lightning_damage": "Lightning damage", &"corruption_damage": "Corruption damage",
	&"attack_speed": "Attack speed", &"cast_speed": "Cast speed", &"action_speed": "Action speed",
	&"movement_speed": "Movement speed", &"projectile_speed": "Projectile speed",
	&"area_of_effect": "Area of effect", &"light_radius": "Light radius", &"projectiles": "Additional projectiles",
}
## Stats the game reads so far; the sheet marks the others "not active yet".
const USED := [&"strength", &"dexterity", &"intelligence", &"max_life", &"max_mana", &"max_ff",
		&"ff_regen", &"mana_regen", &"damage", &"melee_damage", &"ranged_damage", &"spell_damage", &"projectile_damage",
		&"bow_damage", &"arrow_damage", &"physical_damage", &"fire_damage", &"cold_damage",
		&"lightning_damage", &"corruption_damage", &"attack_speed", &"cast_speed", &"action_speed",
		&"movement_speed", &"projectile_speed", &"area_of_effect", &"light_radius", &"armour", &"evasion", &"projectiles"]

## Source name -> Array of modifiers ({"stat", "kind", "value", "text"}).
var _sources: Dictionary = {}
var _cache: Dictionary = {}


## Replaces everything `source` gives (an empty list takes it away).
func set_source(source: String, mods: Array) -> void:
	if mods.is_empty():
		_sources.erase(source)
	else:
		_sources[source] = mods
	_cache.clear()
	changed.emit()


static func mod(stat: StringName, kind: Kind, value: float, text := "") -> Dictionary:
	return {"stat": stat, "kind": kind, "value": value, "text": text}


## The final value of a stat with a base (resources, attributes).
func total(stat: StringName) -> float:
	if _cache.has(stat):
		return _cache[stat]
	var flat: float = BASE.get(stat, 0.0) + sum(stat, Kind.FLAT) + from_attributes(stat)
	var value := flat * (1.0 + sum(stat, Kind.INCREASED) / 100.0) * more(stat)
	_cache[stat] = value
	return value


## A multiplier from stats with no base: (1 + their increased summed) x their
## more multiplied. `scale([&"damage", &"spell_damage", &"fire_damage"])` for a fire spell.
func scale(stats: Array) -> float:
	var increased := 0.0
	var product := 1.0
	for stat in stats:
		increased += sum(stat, Kind.INCREASED)
		product *= more(stat)
	return maxf(0.1, 1.0 + increased / 100.0) * product


## A speed multiplier: the stat with action speed (which speeds up everything).
func speed(stat: StringName) -> float:
	return scale([stat, &"action_speed"])


## Added up over every source.
func sum(stat: StringName, kind: Kind) -> float:
	var total_value := 0.0
	for source in _sources:
		for m in _sources[source]:
			if m.stat == stat and m.kind == kind:
				total_value += m.value
	return total_value


func more(stat: StringName) -> float:
	var product := 1.0
	for source in _sources:
		for m in _sources[source]:
			if m.stat == stat and m.kind == Kind.MORE:
				product *= 1.0 + m.value / 100.0
	return product


## What the attributes add to a resource (every 10 points).
func from_attributes(stat: StringName) -> float:
	for attribute in PER_TEN:
		if PER_TEN[attribute][0] == stat:
			return floorf(total(attribute) / 10.0) * PER_TEN[attribute][1]
	return 0.0


## Tree points from an attribute (every 100 points).
func points_from(attribute: StringName) -> int:
	return int(total(attribute) / POINT_EVERY)


## Every stat some source touches, the known ones first in NAMES order.
func stat_ids() -> Array[StringName]:
	var seen := {}
	for source in _sources:
		for m in _sources[source]:
			seen[m.stat] = true
	var ids: Array[StringName] = []
	for stat in NAMES:
		if seen.has(stat) or BASE.has(stat) or PER_TEN.has(stat):
			ids.append(stat)
			seen.erase(stat)
	for stat in seen:
		ids.append(stat)
	return ids


## Where a stat comes from: [[source, modifier], ...].
func sources_of(stat: StringName) -> Array:
	var out := []
	for source in _sources:
		for m in _sources[source]:
			if m.stat == stat:
				out.append([source, m])
	return out


static func stat_name(stat: StringName) -> String:
	return NAMES.get(stat, String(stat).replace("_", " ").capitalize())


static func is_used(stat: StringName) -> bool:
	return stat in USED


## "+12%", "+4", "20% more" for a modifier.
static func describe(m: Dictionary) -> String:
	var v: float = m.value
	var number := ("%d" % v) if is_equal_approx(v, roundf(v)) else ("%.1f" % v)
	match m.kind:
		Kind.FLAT:
			return ("+" if v >= 0.0 else "") + number
		Kind.INCREASED:
			return ("+" if v >= 0.0 else "") + number + "%"
		_:
			return number + "% more"
