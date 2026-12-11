class_name ShrineBuffs
extends RefCounted
## The buffs a shrine (ShrineProp) can sell: a name, an icon (drawn by
## `shaders/shrine_screen.gdshader`), a colour, a duration and the stat lines
## it gives while it lasts (Player.buffs -> Stats source "Shrine buffs").
## Mend gives force field regen, not life regen (no life regen, Jacob).

enum Id { RAGE, FRENZY, MEND }

const NAMES := ["Rage", "Frenzy", "Mend"]
## Stat lines (StatText); numbers are placeholders to tune.
const EFFECTS := ["20% more damage", "+25% attack speed; +25% cast speed", "+5 force field regenerated per second"]
const COLORS := [Color(0.9, 0.18, 0.12), Color(0.95, 0.75, 0.2), Color(0.45, 0.9, 0.35)]
## Seconds a buff lasts.
const DURATION := 60.0


static func random(rng: RandomNumberGenerator) -> Id:
	return rng.randi_range(0, NAMES.size() - 1) as Id


static func modifiers(id: Id) -> Array:
	return StatText.parse(EFFECTS[id])
