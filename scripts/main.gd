extends Node
## Root of the game. Wires the world (3D march) to the HUD (2D overlay).

@onready var world: World = $World
@onready var hud: Hud = $Hud


func _enter_tree() -> void:
	Quality.setup(get_tree())  # Before the world builds (it thins particles as they come).
	# The HUD's skill picker needs the player before the HUD is ready.
	($Hud as Hud).player = $World/Player


func _ready() -> void:
	world.distance_changed.connect(hud.set_distance)
	world.zone_started.connect(hud.set_zone)
	world.zone_finished.connect(hud.zone_finished)
	world.blood_drained.connect(hud.blood_stream)
	hud.item_dropped.connect(world.drop_item)
	hud.set_zone(world.zone_number)
	hud.set_distance(0.0, world.zone.length)
	if OS.is_debug_build():  # F3 / --perf / --bench (Phase 5).
		add_child(PerfOverlay.new())
		add_child(SoundBoard.new())  # F2 / --sounds: pick sounds by ear.
