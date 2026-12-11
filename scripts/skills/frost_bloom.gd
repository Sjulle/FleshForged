class_name FrostBloom
extends RefCounted
## Frost Bloom (Archivist, INT, level 1; Jacob's sketch, 2026-12-11): the
## character draws a cold rune in the air, it flares, and an ice nova bursts
## round the character, split into sections (wedges); each erupts as icy
## spikes leaning outward with a cold mist at their feet. Cold damage.
## Its tree (FrostBloomTree) adds sections, layers (rings further out, a beat
## later), the shotgun (Fault Lines), Event Horizon, Unspent Verses, freezing
## (Absolute Zero) and Glacier Line (the sections in a row ahead). Here: the
## numbers and the geometry (which section an enemy is in, layer by layer).
## Numbers are placeholders.

## Seconds: the hand comes up and draws the rune in the air.
const GATHER := 0.34
## Seconds: the rune flares, the hand comes down; the burst at 60%.
const THROW := 0.08
## Seconds: overshoot.
const FOLLOW := 0.1
## Seconds: ease back into the walk.
const RECOVER := 0.3
## Wedges round the character; the first is centred on where it faces.
const SECTIONS := 4
## Metres: the nova's reach (to an enemy's edge). It casts when an enemy is this close.
const RADIUS := 3.5
## Cold damage to each enemy in the nova.
const DAMAGE := 18.0
## Layers (Second Verse): each a ring this much of the radius wide, just
## outside the last, bursting this many seconds later, at this share of the damage.
const LAYER_WIDTH := 0.55
const LAYER_DELAY := 0.15
const LAYER_DAMAGE := 0.6
## Glacier Line: metres per section along the line, the line's width, where it
## starts ahead of the character (all scale with the radius).
const SEG_LENGTH := 1.6
const LINE_WIDTH := 2.4
const LINE_START := 0.3
## Freezing: seconds frozen (no moving, no attacking). Chill: seconds slowed.
const FREEZE_TIME := 1.0
const CHILL_TIME := 2.0
## Absolute Zero: extra freeze chance; a frozen enemy hit takes this much more;
## shards hit the sections beside it for this share of the damage.
const ZERO_FREEZE := 0.1
const ZERO_BONUS := 0.5
const ZERO_SHARDS := 0.5
## Event Horizon: seconds the pull onto the borders takes (the burst waits).
const PULL_TIME := 0.12
## Cold, like the Echo Rune's glow.
const COLOR := Color(0.45, 0.85, 1.0)
const MIST := Color(0.72, 0.9, 1.0)


## Its numbers before the tree and the character's stats.
static func numbers() -> Dictionary:
	return {"sections": SECTIONS, "layers": 1, "radius": RADIUS, "damage": DAMAGE, "cast": 1.0,
			"freeze": 0.0, "chill": 0.0}


## Metres along the line per section (Glacier Line), and the line's width.
static func seg_length(n: Dictionary) -> float:
	return SEG_LENGTH * float(n.radius) / RADIUS


static func line_width(n: Dictionary) -> float:
	return LINE_WIDTH * float(n.radius) / RADIUS


## How far it reaches (the character's middle to an enemy's edge): it casts
## when an enemy is this close. `count` sections.
static func reach(n: Dictionary, count: int) -> float:
	if n.get("glacier_line", false):
		return LINE_START + seg_length(n) * count * int(n.layers)
	return ring(n, int(n.layers) - 1).y


## A round layer's inner and outer radius (layer 0 = the nova itself).
static func ring(n: Dictionary, layer: int) -> Vector2:
	var r: float = n.radius
	if layer == 0:
		return Vector2(0.0, r)
	var w := r * LAYER_WIDTH
	return Vector2(r + (layer - 1) * w, r + layer * w)


## Which sections of `layer` a circle (an enemy: `offset` flat from the centre,
## `radius`) touches, with `count` sections, facing `facing` (flat). Empty: not in it.
static func touched(offset: Vector3, radius: float, n: Dictionary, count: int, layer: int, facing: Vector3) -> Array[int]:
	if n.get("glacier_line", false):
		return _touched_line(offset, radius, n, count, layer, facing)
	var dist := Vector2(offset.x, offset.z).length()
	var bounds := ring(n, layer)
	if dist - radius > bounds.y or dist + radius < bounds.x:
		var none: Array[int] = []
		return none
	return sections_touched(offset, radius, count, facing)


## Which sections a circle touches round the middle (the first centred on `facing`).
static func sections_touched(offset: Vector3, radius: float, count: int, facing: Vector3) -> Array[int]:
	var out: Array[int] = []
	var dist := Vector2(offset.x, offset.z).length()
	var width := TAU / count
	if dist <= radius:  # Standing on the middle: in every section.
		for i in count:
			out.append(i)
		return out
	var a := angle_difference(atan2(facing.z, facing.x), atan2(offset.z, offset.x))
	var half := asin(clampf(radius / dist, 0.0, 1.0))
	for i in count:
		if absf(angle_difference(i * width, a)) <= width * 0.5 + half:
			out.append(i)
	return out


## Glacier Line: the sections are boxes in a row ahead; `layer` continues the
## line past the last one.
static func _touched_line(offset: Vector3, radius: float, n: Dictionary, count: int, layer: int, facing: Vector3) -> Array[int]:
	var out: Array[int] = []
	var side := facing.cross(Vector3.UP)
	var l := seg_length(n)
	var u := offset.dot(facing) - LINE_START - l * count * layer
	var v := offset.dot(side)
	if absf(v) > line_width(n) * 0.5 + radius:
		return out
	for i in range(maxi(0, floori((u - radius) / l)), mini(count - 1, floori((u + radius) / l)) + 1):
		out.append(i)
	return out


## Event Horizon: the nearest point (flat offset from the centre) on a border
## between two sections of `layer` to an enemy at `offset`.
static func border_point(offset: Vector3, n: Dictionary, count: int, layer: int, facing: Vector3) -> Vector3:
	if n.get("glacier_line", false):
		var side := facing.cross(Vector3.UP)
		var l := seg_length(n)
		var base := LINE_START + l * count * layer
		var k := clampi(roundi((offset.dot(facing) - base) / l), 1, maxi(1, count - 1))  # Borders inside the line.
		var v := clampf(offset.dot(side), -line_width(n) * 0.4, line_width(n) * 0.4)
		return facing * (base + k * l) + side * v
	var width := TAU / count
	var a := angle_difference(atan2(facing.z, facing.x), atan2(offset.z, offset.x))
	var border := (roundf(a / width - 0.5) + 0.5) * width  # Borders sit half a section off the middles.
	var ang := atan2(facing.z, facing.x) + border
	var dir := Vector3(cos(ang), 0, sin(ang))
	var bounds := ring(n, layer)
	return dir * clampf(offset.dot(dir), maxf(bounds.x, 0.3), bounds.y)
