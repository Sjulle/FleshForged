class_name Cleave
extends RefCounted
## Frontal cleave: a wide sword sweep that hits an arc in front of the character
## (up the screen). For now just the numbers in one place; it becomes a real
## skill gem in step 2.

## Seconds: crouch, sword pulled back to the right, torso twisted right.
const WINDUP := 0.22
## Seconds: the whip forward and across to the left (a ~200° arc seen from
## behind). The hit lands at 60%.
const STRIKE := 0.09
## Seconds: overshoot further left and slam down.
const FOLLOW := 0.08
## Seconds: ease back into the walk.
const RECOVER := 0.3
## Metres from the character to the outer edge of the arc.
const RANGE := 2.2
## Width of the arc, in degrees, centred straight ahead.
const ARC_DEGREES := 140.0
## Damage per hit. Test enemies: Crawler 15 HP (one hit), Brute 45 HP (three).
const DAMAGE := 20.0
