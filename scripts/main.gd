extends Node
## Root of the game. Wires the world (3D march) to the HUD (2D overlay).

@onready var world: World = $World
@onready var hud: Hud = $Hud


func _ready() -> void:
	world.distance_changed.connect(hud.set_distance)
	hud.set_distance(world.distance)
