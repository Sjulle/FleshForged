class_name Multishot
extends RefCounted
## Multishot (bow): draw, then loose a fan of arrows at the nearest enemy ahead.
## For now just the numbers in one place. Arrow count and pierce are kept as
## plain numbers on purpose: the skill tree will raise them later.

## Seconds: raise the bow and pull the string to the cheek.
const DRAW := 0.3
## Seconds: hold at full draw (a small tremble). The arrows leave at its end.
const HOLD := 0.06
## Seconds: the string hand flicks back after the release.
const FLICK := 0.08
## Seconds: ease back into the walk.
const RECOVER := 0.25
## Metres: shoots at an enemy this far ahead (edge), within CONE_DEGREES.
const RANGE := 9.0
const CONE_DEGREES := 120.0
## Arrows per shot, fanned over SPREAD_DEGREES around the aim.
const ARROWS := 3
const SPREAD_DEGREES := 24.0
## Enemies an arrow passes through before it stops (0 = stops at the first).
const PIERCE := 0
## Damage per arrow. Crawler 15 HP (two arrows), Brute 45 HP (six).
const DAMAGE := 8.0
## Metres per second.
const ARROW_SPEED := 22.0
## Where the arrows leave, relative to the character's feet: where the raised
## bow shows on screen (up and to the left of the head, seen from behind). The
## character is a billboard leaning back with the camera, so its art sits higher
## on screen than its true height: the point is a bit ahead and up to match.
const LAUNCH_OFFSET := Vector3(-0.45, 1.8, -1.0)
