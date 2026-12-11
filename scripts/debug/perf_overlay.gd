class_name PerfOverlay
extends CanvasLayer
## Performance readout and bench (Phase 5, phone performance).
## F3 (or `-- --perf`) shows FPS, frame time, the quality level (F4 cycles it,
## see Quality), draw calls, objects, triangles, enemies, nodes and live
## particle systems in the top-left corner. On a phone (debug build) it shows
## from the start and a tap on it cycles the quality level.
## `-- --bench=<seconds>` plays as normal with vsync and the frame cap off,
## logs one line per second (to find dips), then writes a summary (average FPS,
## the worst 1 % of frames, the worst frame) to `--bench-out=<file>` (default
## `user://bench.txt`), prints it and quits. Use the same `--seed=` each time
## so runs compare.

var _label: Label
var _shown := false
var _bench_for := 0.0
var _bench_out := "user://bench.txt"
var _time := 0.0
var _frames: PackedFloat32Array = []  # Every frame's time (ms) in the bench.
var _second_frames: PackedFloat32Array = []
var _log: PackedStringArray = []
var _next_log := 1.0
var _refresh := 0.0
var _particles := 0


func _ready() -> void:
	layer = 100
	process_mode = PROCESS_MODE_ALWAYS
	_label = Label.new()
	_label.position = Vector2(8, 8)
	_label.add_theme_font_size_override("font_size", 20)
	_label.add_theme_color_override("font_color", Color(0.7, 1.0, 0.6))
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 6)
	# A phone has no F4: tapping the readout cycles the quality level.
	_label.mouse_filter = Control.MOUSE_FILTER_STOP
	_label.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			_cycle_quality())
	add_child(_label)
	_shown = OS.has_feature("mobile")  # Debug builds on a phone show it from the start.
	for arg in OS.get_cmdline_user_args():
		if arg == "--perf":
			_shown = true
		elif arg.begins_with("--bench="):
			_bench_for = float(arg.trim_prefix("--bench="))
			_shown = true
		elif arg.begins_with("--bench-out="):
			_bench_out = arg.trim_prefix("--bench-out=")
	if _bench_for > 0.0:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		Engine.max_fps = 0
	_label.visible = _shown


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F3:
		_shown = not _shown
		_label.visible = _shown
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F4:
		_cycle_quality()


## High, Medium, Low, High...
func _cycle_quality() -> void:
	Quality.set_level(((Quality.level + 2) % 3) as Quality.Level)
	_refresh = 0.0


func _process(delta: float) -> void:
	var ms := delta * 1000.0
	if _bench_for > 0.0:
		_bench(delta, ms)
	if not _shown:
		return
	_refresh -= delta
	if _refresh > 0.0:
		return
	_refresh = 0.25
	_particles = _count_particles(get_tree().root)
	_label.text = "%d FPS  %.1f ms  (%s, F4)\ndraw %d  obj %d  tris %dk\nenemies %d  nodes %d  particles %d%s" % [
		Engine.get_frames_per_second(), ms, Quality.NAMES[Quality.level],
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0),
		get_tree().get_node_count_in_group("enemies"),
		Performance.get_monitor(Performance.OBJECT_NODE_COUNT), _particles, _zone_line()]


func _bench(delta: float, ms: float) -> void:
	_time += delta
	if _time < 1.0:
		return  # Skip the first second (loading, first paints).
	_frames.append(ms)
	_second_frames.append(ms)
	if _time >= _next_log:
		_next_log += 1.0
		var worst := 0.0
		var sum := 0.0
		for f in _second_frames:
			worst = maxf(worst, f)
			sum += f
		_log.append("%3ds  %4d fps  worst %5.1f ms  draw %4d  obj %4d  tris %4dk  enemies %2d  particles %3d" % [
			int(_time), roundi(_second_frames.size() * 1000.0 / maxf(sum, 0.001)), worst,
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
			int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000.0),
			get_tree().get_node_count_in_group("enemies"), _count_particles(get_tree().root)])
		_second_frames.clear()
		if int(_time) % 10 == 0:
			_log.append("      " + _tally())
	if _time >= _bench_for + 1.0:
		_finish()


func _finish() -> void:
	var sorted := _frames.duplicate()
	sorted.sort()
	var sum := 0.0
	for f in sorted:
		sum += f
	var n := sorted.size()
	var low := 0.0  # Average of the worst 1 % of frames.
	var k := maxi(1, n / 100)
	for i in k:
		low += sorted[n - 1 - i]
	low /= k
	var summary := "Bench %ds (%s), %d frames: average %.0f FPS (%.2f ms), 1%% low %.0f FPS (%.1f ms), worst frame %.1f ms" % [
		int(_bench_for), Quality.NAMES[Quality.level], n, n * 1000.0 / sum, sum / n, 1000.0 / low, low, sorted[n - 1]]
	print(summary)
	var file := FileAccess.open(_bench_out, FileAccess.WRITE)
	if file != null:
		file.store_string(summary + "\n\n" + "\n".join(_log) + "\n")
		print("Bench written to ", ProjectSettings.globalize_path(_bench_out))
	get_tree().quit()


## Particle systems emitting right now (a debug count, walks the tree).
func _count_particles(node: Node) -> int:
	var count := 0
	if (node is CPUParticles3D or node is CPUParticles2D or node is GPUParticles3D or node is GPUParticles2D) and node.emitting:
		count = 1
	for child in node.get_children():
		count += _count_particles(child)
	return count


## What the 3D objects in the scene belong to: visible meshes, multimeshes,
## sprites and particle systems counted per owner (an enemy, a prop's script,
## the player, effects), biggest first.
func _tally() -> String:
	var counts := {}
	_tally_node(get_tree().root, "other", counts)
	var keys := counts.keys()
	keys.sort_custom(func(a, b) -> bool: return counts[a] > counts[b])
	var parts := PackedStringArray()
	for key in keys:
		parts.append("%s %d" % [key, counts[key]])
	return "  ".join(parts)


func _tally_node(node: Node, owner_name: String, counts: Dictionary) -> void:
	var script := node.get_script() as Script
	if script != null and script.get_global_name() != &"":
		owner_name = script.get_global_name()
	if node is VisualInstance3D and (node as Node3D).is_visible_in_tree():
		var key := owner_name + ("/fx" if node is CPUParticles3D or node is GPUParticles3D else "")
		counts[key] = counts.get(key, 0) + 1
	for child in node.get_children():
		_tally_node(child, owner_name, counts)


## Pacing check (Jacob: a zone ~6 min, an act ~1 hour): time in the zone.
func _zone_line() -> String:
	var world := get_tree().current_scene.get_node_or_null("World") as World
	if world == null:
		return ""
	var t := int(world.zone_time)
	return "\nzone %d  area lv %d  %d:%02d" % [world.zone_number, world.area_level, t / 60, t % 60]
