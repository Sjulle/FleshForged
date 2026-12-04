class_name Hud
extends CanvasLayer
## 2D overlay: zone/distance at the top, placeholder panel at the bottom
## (where skills, inventory and menus will go, within thumb reach).

var act: int = 1
var zone: int = 1

@onready var _zone_label: Label = $TopBar/ZoneLabel


func set_distance(meters: float) -> void:
	_zone_label.text = "Act %d · Zone %d   %d m" % [act, zone, int(meters)]
