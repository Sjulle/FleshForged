class_name Fireball
extends RefCounted
## Fireball (bare hands): a ball of fire grows in the right palm, gets thrown at
## the nearest enemy ahead and bursts on the first one it hits, scorching
## everything close by. For now just the numbers in one place; the skill tree
## will change them later (more fireballs, bigger blasts, ...).

## Seconds: the right hand comes up beside the shoulder, the fireball grows.
const GATHER := 0.32
## Seconds: the throw. The fireball leaves at 60%.
const THROW := 0.08
## Seconds: overshoot and a small slam.
const FOLLOW := 0.1
## Seconds: ease back into the walk.
const RECOVER := 0.3
## Metres: casts at an enemy this far ahead (edge), within CONE_DEGREES.
const RANGE := 10.0
const CONE_DEGREES := 120.0
## Metres per second: slower than arrows, so it can be watched.
const SPEED := 12.0
## Damage to the enemy it hits, and to every enemy within SPLASH_RADIUS of the
## burst (edge to edge). Crawler 15 HP: a direct hit kills; Brute 45 HP.
const DAMAGE := 20.0
const SPLASH_DAMAGE := 10.0
const SPLASH_RADIUS := 1.2
## Where it leaves, relative to the character's feet: where the right hand shows
## on screen mid-throw (up and to the right of the head, seen from behind; see
## Multishot.LAUNCH_OFFSET about the billboard).
const LAUNCH_OFFSET := Vector3(0.4, 1.8, -1.0)
