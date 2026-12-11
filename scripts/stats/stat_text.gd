class_name StatText
extends RefCounted
## Reads stat lines ("+4% fire damage", "+10 Strength", "+3 force field
## regenerated per second"; several joined with ";") into Stats modifiers.
## "+N%" is increased, "+N" is flat, "N% more ..." is more.
## Conditional parts ("while ...", "after you dodge", "with bows", "for 4
## seconds") and other wording are skipped: `parse()` leaves them out and
## `unread()` lists them, so screens can say "not active yet".

## Wording -> stat id, where the plain words aren't the id.
const ALIASES := {
	"maximum life": &"max_life", "maximum mana": &"max_mana", "maximum force field": &"max_ff",
	"force field regenerated per second": &"ff_regen", "mana regenerated per second": &"mana_regen", "mana regeneration": &"mana_regen",
	"strength": &"strength",
	"dexterity": &"dexterity", "intelligence": &"intelligence", "damage": &"damage",
}
const CONDITIONS := [" while ", " after ", " with ", " for ", " when ", "(", " on ", " if "]

static var _regex: RegEx


static func parse(text: String) -> Array:
	var mods := []
	for part in text.split(";"):
		var m := parse_part(part)
		if not m.is_empty():
			mods.append(m)
	return mods


## The parts of `text` that give no modifier.
static func unread(text: String) -> PackedStringArray:
	var out := PackedStringArray()
	for part in text.split(";"):
		if part.strip_edges() != "" and parse_part(part).is_empty():
			out.append(part.strip_edges())
	return out


static func parse_part(part: String) -> Dictionary:
	if _regex == null:
		_regex = RegEx.create_from_string("^([+-]?\\d+(?:\\.\\d+)?)(%?)\\s+(more\\s+)?(?:to\\s+)?([a-z -]+)$")
	var text := part.strip_edges().to_lower()
	for word in CONDITIONS:
		if word in " " + text + " ":
			return {}
	var found := _regex.search(text)
	if found == null:
		return {}
	var value := float(found.get_string(1))
	var percent := found.get_string(2) == "%"
	var kind := Stats.Kind.FLAT
	if found.get_string(3) != "":
		if not percent:
			return {}
		kind = Stats.Kind.MORE
	elif percent:
		kind = Stats.Kind.INCREASED
	var words := found.get_string(4).strip_edges()
	var stat: StringName = ALIASES.get(words, StringName(words.replace("-", "_").replace(" ", "_")))
	return Stats.mod(stat, kind, value, part.strip_edges())
