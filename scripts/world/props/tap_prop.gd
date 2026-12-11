class_name TapProp
extends PropBase
## Base for things beside the road the player can tap (ShrineProp, TechChest):
## tapped, the character steps out of the road to it (World adds a detour) and
## back; when it gets there World calls its arrival (the shrine strikes, the
## chest opens). Each kind says where to tap it and how close to stand.

## +1 = right of the road, -1 = left.
var side: float = 1.0
## The player tapped it (the character is on its way).
var tapped: bool = false
## Done (struck / opened).
var used: bool = false


## The point to aim taps at (global): the screen, the press panel.
func tap_point() -> Vector3:
	return global_position + Vector3(0, 1.0, 0)


## Metres between it and where the character stands to use it.
func stand_off() -> float:
	return 1.6


## World calls it when the thing reaches this z (scenery) while tapped.
func arrive_z() -> float:
	return -1.0


## Show that it can be tapped now (blinking).
func set_hint(_on: bool) -> void:
	pass
