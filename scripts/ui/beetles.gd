class_name Beetles
extends Control
## Small beetles crawling over a UI surface (Jacob: small moving parts that
## make the UI feel alive, like beetles crawling on the sacrificial table;
## subtle, not distracting). A few at a time, tiny and dark with an oily
## sheen: they walk slowly on six legs (a tripod gait), stop, turn, clean
## their antennae, now and then walk off an edge and another comes in later.
## A tap near one sends it scurrying away. They keep out of `avoid` (rects in
## this control's pixels, from `avoid_rects`) when picking where to go.
## Fill the surface's rect; never catches taps.

## Most beetles about at once, and seconds between one leaving and another coming.
var max_count := 2
var respawn := Vector2(6.0, 16.0)
var scale_px := 1.6  ## Size multiplier.
## Rects (this control's pixels) to keep out of, e.g. the slot you are using.
var avoid_rects: Callable

var _bugs: Array[Dictionary] = []
var _wait := 1.5
var _time := 0.0


func _init() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	if not is_visible_in_tree() or size.x < 40.0:
		return
	_time += delta
	_wait -= delta
	if _wait <= 0.0 and _bugs.size() < max_count:
		_spawn()
		_wait = randf_range(respawn.x, respawn.y)
	for bug in _bugs:
		_step(bug, delta)
	_bugs = _bugs.filter(func(b: Dictionary) -> bool: return not b.gone)
	queue_redraw()


## A tap near a beetle sends it scurrying off the nearest edge.
func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	var pressed: bool = (event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed)
	if not pressed:
		return
	var at: Vector2 = get_global_transform().affine_inverse() * (event.position as Vector2)
	for bug in _bugs:
		if (bug.pos as Vector2).distance_to(at) < 80.0 * scale_px:
			var away: Vector2 = (bug.pos - at).normalized()
			bug.state = "flee"
			bug.target = bug.pos + away * 2000.0
			bug.speed = randf_range(95.0, 130.0) * scale_px


func _spawn() -> void:
	# In from an edge, heading somewhere inside.
	var side := randi() % 4
	var p := Vector2(randf() * size.x, randf() * size.y)
	match side:
		0: p.y = -10.0
		1: p.y = size.y + 10.0
		2: p.x = -10.0
		3: p.x = size.x + 10.0
	var bug := {pos = p, heading = 0.0, state = "walk", target = _somewhere(), speed = 0.0, legs = randf() * TAU,
			pause = 0.0, groom = 0.0, trips = randi_range(2, 5), gone = false, tone = randf_range(0.0, 1.0),
			size = randf_range(0.85, 1.15) * scale_px}
	bug.heading = ((bug.target as Vector2) - p).angle()
	_bugs.append(bug)


## A point inside, out of the avoided rects if it can.
func _somewhere() -> Vector2:
	var avoid: Array = avoid_rects.call() if avoid_rects.is_valid() else []
	for i in 12:
		var p := Vector2(randf_range(20.0, size.x - 20.0), randf_range(20.0, size.y - 20.0))
		var ok := true
		for r: Rect2 in avoid:
			if r.grow(20.0).has_point(p):
				ok = false
				break
		if ok:
			return p
	return Vector2(randf_range(20.0, size.x - 20.0), randf_range(20.0, size.y - 20.0))


func _step(bug: Dictionary, delta: float) -> void:
	var to: Vector2 = bug.target - bug.pos
	if bug.state == "pause":
		bug.pause -= delta
		bug.groom += delta
		bug.speed = 0.0
		if bug.pause <= 0.0:
			bug.trips -= 1
			bug.state = "walk"
			if bug.trips <= 0:  # Done here: off the nearest edge.
				bug.state = "leave"
				var p: Vector2 = bug.pos
				var exits := [Vector2(p.x, -40.0), Vector2(p.x, size.y + 40.0), Vector2(-40.0, p.y), Vector2(size.x + 40.0, p.y)]
				exits.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.distance_to(p) < b.distance_to(p))
				bug.target = exits[0]
			else:
				bug.target = _somewhere()
		return
	var want: float = 14.0 * bug.size if bug.state != "flee" else bug.speed
	bug.speed = lerpf(bug.speed, want, minf(delta * 4.0, 1.0))
	# Turn toward the target with a wander, a little at a time.
	var aim := to.angle() + sin(_time * 1.7 + bug.tone * 9.0) * 0.5
	bug.heading = lerp_angle(bug.heading, aim, minf(delta * (2.5 if bug.state != "flee" else 8.0), 1.0))
	var step: float = bug.speed * delta
	bug.pos += Vector2.from_angle(bug.heading) * step
	bug.legs += step * 0.55 / bug.size
	var out: bool = bug.pos.x < -30.0 or bug.pos.y < -30.0 or bug.pos.x > size.x + 30.0 or bug.pos.y > size.y + 30.0
	if bug.state in ["flee", "leave"] and out:
		bug.gone = true
	elif bug.state == "walk" and to.length() < 6.0:
		bug.state = "pause"
		bug.pause = randf_range(0.8, 3.5)
		bug.groom = 0.0


func _draw() -> void:
	for bug in _bugs:
		_draw_bug(bug)


## One beetle, drawn facing +x and turned: a shadow, legs, a domed shell
## split down the middle with an oily sheen, the thorax, a small head,
## antennae (cleaned now and then while it stands).
func _draw_bug(bug: Dictionary) -> void:
	var k: float = bug.size
	draw_set_transform(bug.pos, bug.heading, Vector2(k, k))
	var shell := Color(0.05, 0.04, 0.035).lerp(Color(0.08, 0.04, 0.03), bug.tone)
	var leg := Color(0.04, 0.03, 0.025)
	_ellipse(Vector2(-0.5, 2.5), Vector2(7.5, 5.0), Color(0, 0, 0, 0.35))  # Shadow.
	# Legs: three pairs, alternate tripods swing (moving only when walking).
	var walking: bool = bug.speed > 1.0
	for i in 3:
		var base := Vector2(1.5 - i * 2.6, 0.0)
		for sgn: float in [-1.0, 1.0]:
			var tripod := (i + (0 if sgn > 0 else 1)) % 2
			var swing := sin(bug.legs + tripod * PI) * 1.8 if walking else 0.0
			var knee := base + Vector2(0.8 - i * 1.4 + swing * 0.5, sgn * 4.0)
			var foot := knee + Vector2(1.6 - i * 1.6 + swing, sgn * 2.6)
			draw_line(base + Vector2(0, sgn * 1.8), knee, leg, 0.9, true)
			draw_line(knee, foot, leg, 0.7, true)
	# Antennae (groomed: swept back and forth while it stands).
	var groom := sin(bug.groom * 9.0) * 0.5 if bug.state == "pause" and fposmod(bug.groom, 3.0) < 1.2 else 0.0
	for sgn: float in [-1.0, 1.0]:
		var a := sgn * (0.55 + groom * sgn) + sin(_time * 3.0 + bug.tone * 5.0) * 0.08
		var mid := Vector2(6.8, sgn * 1.0) + Vector2.from_angle(a) * 2.6
		draw_line(Vector2(6.2, sgn * 0.8), mid, leg, 0.6, true)
		draw_line(mid, mid + Vector2.from_angle(a * 0.5) * 2.8, leg, 0.5, true)
	# Body.
	_ellipse(Vector2(-1.2, 0), Vector2(4.8, 3.4), shell)  # Shell.
	_ellipse(Vector2(3.4, 0), Vector2(1.8, 2.4), shell.darkened(0.2))  # Thorax.
	_ellipse(Vector2(5.4, 0), Vector2(1.1, 1.3), leg)  # Head.
	draw_line(Vector2(-5.5, 0), Vector2(2.0, 0), Color(0, 0, 0, 0.7), 0.5, true)  # The split down the shell.
	# Oily sheen: a faint green-violet highlight that shifts as it turns.
	var hue := fposmod(bug.heading / TAU + bug.tone, 1.0)
	var sheen := Color.from_hsv(0.35 + 0.4 * hue, 0.5, 0.55, 0.45)
	_ellipse(Vector2(-1.8, -1.3), Vector2(2.4, 0.8), sheen)
	_ellipse(Vector2(-2.2, -1.5), Vector2(0.9, 0.35), Color(1, 1, 1, 0.35))
	draw_set_transform(Vector2.ZERO)


func _ellipse(c: Vector2, r: Vector2, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in 14:
		var a := i * TAU / 14.0
		pts.append(c + Vector2(cos(a) * r.x, sin(a) * r.y))
	draw_colored_polygon(pts, color)
