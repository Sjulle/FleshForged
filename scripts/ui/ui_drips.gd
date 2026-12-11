class_name UiDrips
extends Control
## Now and then a slow drip of dark blood from a panel's top edge (Jacob:
## small moving things, subtle): a drop swells on the edge for a couple of
## seconds on a thin string, lets go, falls and fades. One at a time, every
## 7-16 s. Follows `target`'s rect; never catches taps.

const COLOR := Color(0.32, 0.02, 0.03)

var target: Control
var edge_inset := 18.0  ## Keep this far from the corners.
var edge_y := 6.0  ## Where the drops form, below the target's top.

var _wait := 3.0
var _drop := {}  # {x, t, y, v}


func _init(p_target: Control) -> void:
	target = p_target
	mouse_filter = MOUSE_FILTER_IGNORE
	_wait = randf_range(2.0, 8.0)


func _process(delta: float) -> void:
	if not is_instance_valid(target):
		return
	visible = target.is_visible_in_tree()
	if not visible:
		return
	var r := target.get_global_rect()
	global_position = r.position
	size = r.size
	if _drop.is_empty():
		_wait -= delta
		if _wait <= 0.0:
			_drop = {x = randf_range(edge_inset, size.x - edge_inset), t = 0.0, y = 0.0, v = 0.0}
			_wait = randf_range(7.0, 16.0)
	else:
		_drop.t += delta
		if _drop.t > 2.4:  # Let go.
			_drop.v += 520.0 * delta
			_drop.y += _drop.v * delta
			if _drop.y > minf(size.y * 0.5, 260.0):
				_drop = {}
	queue_redraw()


func _draw() -> void:
	if _drop.is_empty():
		return
	var swell := clampf(_drop.t / 2.4, 0.0, 1.0)
	var r := 1.0 + 2.2 * swell
	var at := Vector2(_drop.x, edge_y + r + 3.0 * swell + _drop.y)
	var fade := 1.0 - clampf(_drop.y / 260.0, 0.0, 1.0)
	if _drop.y <= 0.0:
		draw_line(Vector2(_drop.x, edge_y), at, Color(COLOR, 0.8), 1.2 + swell, true)  # The string.
	var stretch := 1.0 + minf(_drop.v / 400.0, 0.8)
	var pts := PackedVector2Array()
	for i in 14:
		var a := i * TAU / 14.0
		pts.append(at + Vector2(cos(a) * r, sin(a) * r * stretch))
	draw_colored_polygon(pts, Color(COLOR, fade))
	draw_circle(at + Vector2(-r * 0.35, -r * 0.3), r * 0.3, Color(1.0, 0.6, 0.55, 0.5 * fade))
