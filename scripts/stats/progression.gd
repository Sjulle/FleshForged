class_name Progression
extends RefCounted
## Levels and XP (Jacob, 2026-12-08: kills give XP; each level needs about
## 20% more; act 6 done you are about level 70 on an average build).
## - Zones count from the start of the run (dying starts again at zone 1). An
##   act is ZONES_PER_ACT zones (a placeholder until acts are designed); the
##   area level climbs evenly from 1 in the first zone to AREA_LEVEL_ACT6 in
##   the last zone of act 6.
## - XP to the next level grows by XP_RAMP a level (level 2 at XP_FIRST).
## - A monster's XP grows by the same ramp with its area level, so a level takes
##   about the same number of kills all game; outlevelling the area cuts it
##   (over by more than OVER_FREE levels: OVER_CUT less a level, down to a
##   trickle). So the character stays near the area level: ~70 after act 6.
## All placeholders to tune.

const MAX_LEVEL := 100
const XP_FIRST := 50.0
const XP_RAMP := 1.2
const ZONES_PER_ACT := 10
const AREA_LEVEL_ACT6 := 70
const OVER_FREE := 1
const OVER_CUT := 0.45
const MIN_SHARE := 0.02
## XP a monster gives at area level 1.
const KILL_XP := {Enemy.Kind.CRAWLER: 5.0, Enemy.Kind.BRUTE: 15.0}


## XP needed to go from `level` to the next.
static func xp_to_next(level: int) -> float:
	return roundf(XP_FIRST * pow(XP_RAMP, level - 1))


## The area level of zone `zone_number` (1 = the first zone of the run).
static func area_level(zone_number: int) -> int:
	var last := ZONES_PER_ACT * 6
	return clampi(1 + roundi((zone_number - 1) * float(AREA_LEVEL_ACT6 - 1) / float(last - 1)), 1, MAX_LEVEL)


## Act and zone in the act (for the zone line), from the run's zone number.
static func act_and_zone(zone_number: int) -> Vector2i:
	var n := maxi(zone_number, 1) - 1
	return Vector2i(n / ZONES_PER_ACT + 1, n % ZONES_PER_ACT + 1)


## XP for killing a monster of `kind` in an area of `area` level, for a
## character of `level`.
static func kill_xp(kind: Enemy.Kind, area: int, level: int) -> float:
	var xp: float = KILL_XP.get(kind, 5.0) * pow(XP_RAMP, area - 1)
	var over := level - area - OVER_FREE
	if over > 0:
		xp *= maxf(MIN_SHARE, 1.0 - OVER_CUT * over)
	return xp


## Monster life and damage by area level (Jacob, 2026-12-08: "try those"):
## +12% life and +8% damage a level, added up (not compounding while the
## character's own damage doesn't grow with level; revisit with item stats).
const MONSTER_LIFE_PER_LEVEL := 0.12
const MONSTER_DAMAGE_PER_LEVEL := 0.08
## Overall monster strength (Jacob, 2026-12-10: tune the difficulty down about 20%):
## multiplies monster life and damage at every level.
const MONSTER_STRENGTH := 0.8


static func monster_life(area: int) -> float:
	return MONSTER_STRENGTH * (1.0 + MONSTER_LIFE_PER_LEVEL * (area - 1))


static func monster_damage(area: int) -> float:
	return MONSTER_STRENGTH * (1.0 + MONSTER_DAMAGE_PER_LEVEL * (area - 1))


## Skill levels (Jacob, 2026-12-11; the design doc's gem level bonus): each
## skill levels up to SKILL_MAX_LEVEL on its share of the character's XP (every
## kill's XP split evenly over the equipped skills, supports too); each level
## gives that skill one extra point for its own tree. XP to the next skill
## level: SKILL_XP_FIRST, then SKILL_XP_RAMP times more a level (level 10
## around character level 35 with two skills equipped; Jacob: the pace is good).
const SKILL_MAX_LEVEL := 10
const SKILL_XP_FIRST := 100.0
const SKILL_XP_RAMP := 2.0


static func skill_xp_to_next(level: int) -> float:
	return roundf(SKILL_XP_FIRST * pow(SKILL_XP_RAMP, level - 1))


## Points by level (Jacob, 2026-12-10; no free points): one passive point per
## level after the first; skill points alternate, an active (main) skill tree
## point on even levels (2, 4, 6 ...) and a support point on odd ones (3, 5 ...).
static func passive_points(level: int) -> int:
	return maxi(level - 1, 0)


static func active_points(level: int) -> int:
	return maxi(level, 0) / 2


static func support_points(level: int) -> int:
	return maxi(level - 1, 0) / 2
