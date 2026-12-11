class_name Quality
extends RefCounted
## Graphics quality and frame rate (Phase 5, phone performance). Three levels:
## High is the full look (PC default); Medium (phone default) and Low draw the
## 3D world at a lower resolution, the character with less anti-aliasing and
## fewer particles, and Low turns off the finest noise in the ground and prop
## shaders (`detail_level`). The UI always stays sharp.
## The choice is saved in `user://settings.cfg` (set from the settings cog, SettingsPanel);
## debug: F4 cycles it (PerfOverlay), `-- --quality=low|medium|high` sets it.
## Frame rate: phones cap at 60 FPS (or 30 with `battery_saver`); while the
## window is in the background it drops to a low rate only with
## `throttle_background` (settings switch; off on PC) or when minimized.
## Call `setup(tree)` once from Main's `_enter_tree`, before the world builds.

enum Level { LOW, MEDIUM, HIGH }

const NAMES := ["Low", "Medium", "High"]
const SETTINGS_PATH := "user://settings.cfg"
## Per level (Low, Medium, High): the 3D world's resolution scale, the share
## of particles kept, the character's picture size and anti-aliasing.
const RENDER_SCALE := [0.6, 0.8, 1.0]
const PARTICLES := [0.5, 0.75, 1.0]
const DOLL_RESOLUTION := [256, 320, 384]
const DOLL_MSAA := [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X]
## Frame caps: phones, the battery saver, and a window in the background.
const PHONE_FPS := 60
const SAVER_FPS := 30
const BACKGROUND_FPS := 15

static var level: Level = Level.HIGH
static var battery_saver := false
## Drop to BACKGROUND_FPS while the window isn't selected (Jacob: the game lagged
## when the window wasn't selected; an idle game is watched from the side). Off
## by default on PC, on for phones; a minimized window always drops.
static var throttle_background := false
static var _tree: SceneTree
static var _focused := true


static func setup(tree: SceneTree) -> void:
	_tree = tree
	level = Level.MEDIUM if OS.has_feature("mobile") else Level.HIGH
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		level = clampi(int(cfg.get_value("graphics", "quality", level)), 0, 2) as Level
		battery_saver = bool(cfg.get_value("graphics", "battery_saver", false))
		throttle_background = bool(cfg.get_value("graphics", "throttle_background", OS.has_feature("mobile")))
	else:
		throttle_background = OS.has_feature("mobile")
	if OS.is_debug_build():
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--quality="):
				var i := (NAMES as Array).map(func(n: String) -> String: return n.to_lower()).find(arg.trim_prefix("--quality="))
				if i >= 0:
					level = i as Level
	tree.node_added.connect(_on_node_added)
	tree.root.focus_entered.connect(func() -> void: _set_focus(true))
	tree.root.focus_exited.connect(func() -> void: _set_focus(false))
	apply()


## Sets and saves the level, and applies it everywhere.
static func set_level(value: Level) -> void:
	level = value
	_save()
	apply()


static func set_battery_saver(on: bool) -> void:
	battery_saver = on
	_save()
	apply()


static func set_throttle_background(on: bool) -> void:
	throttle_background = on
	_save()
	_apply_fps()


static func apply() -> void:
	if _tree == null:
		return
	var root := _tree.root
	root.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	root.scaling_3d_scale = RENDER_SCALE[level]
	RenderingServer.global_shader_parameter_set("detail_level", 0.0 if level == Level.LOW else 1.0)
	_apply_fps()
	_tree.call_group("quality", "apply_quality")  # Nodes with their own settings (the doll).


static func particle_scale() -> float:
	return PARTICLES[level]


static func doll_resolution() -> int:
	return DOLL_RESOLUTION[level]


static func doll_msaa() -> Viewport.MSAA:
	return DOLL_MSAA[level]


## Fewer particles on lower levels: every 3D particle system is thinned out as
## it enters the tree (once).
static func _on_node_added(node: Node) -> void:
	if level == Level.HIGH or not node is CPUParticles3D or node.has_meta(&"quality_scaled"):
		return
	var p := node as CPUParticles3D
	p.set_meta(&"quality_scaled", true)
	p.amount = maxi(1, roundi(p.amount * particle_scale()))


static func _set_focus(on: bool) -> void:
	_focused = on
	_apply_fps()
	if not on and _tree != null:  # Minimizing may land a moment after the focus goes.
		_tree.create_timer(0.3, true, false, true).timeout.connect(_apply_fps)


static func _minimized() -> bool:
	return DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_MINIMIZED


static func _apply_fps() -> void:
	if OS.is_debug_build() and "--bench=" in " ".join(OS.get_cmdline_user_args()):
		return  # The bench runs uncapped.
	if not _focused and (throttle_background or _minimized()):
		Engine.max_fps = BACKGROUND_FPS
	elif battery_saver:
		Engine.max_fps = SAVER_FPS
	elif OS.has_feature("mobile"):
		Engine.max_fps = PHONE_FPS
	else:
		Engine.max_fps = 0  # PC: vsync paces it.


static func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_PATH)
	cfg.set_value("graphics", "quality", int(level))
	cfg.set_value("graphics", "battery_saver", battery_saver)
	cfg.set_value("graphics", "throttle_background", throttle_background)
	cfg.save(SETTINGS_PATH)
