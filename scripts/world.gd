class_name World
extends Node3D
## One zone at a time (`ZoneLayout`): an open area the character crosses on its
## own, ARPG style (Jacob: an open plane like D2 / PoE; the camera looks 60°
## down with forward up the screen). The character follows the zone's snaking
## main path and leaves it to go after packs close by; monsters that notice it
## charge in and swarm it. At the end of the path the next zone is made.
## The world stands still: scenery is built in 16 m cells round the character
## and freed once far away; packs are spawned when the character comes near.
## Also runs AutoCombat. (The old road version is in scripts/_old/.)

## How far along the zone's path the character is, and the path's length (the zone line).
signal distance_changed(meters: float, zone_length: float)
## A zone began (`number` counts from the start of the run; dying starts again at 1).
signal zone_started(number: int)
## Zone `number` was walked to its end (the HUD's time log).
signal zone_finished(number: int)
## Life Flask: a kill's blood leaves the corpse at this screen point (the HUD
## flies it to its flask, which fills when it arrives).
signal blood_drained(at: Vector2)

## Walking speed in metres per second.
@export var march_speed: float = 2.5
## The camera: degrees down, metres from the character, horizontal field of view,
## how quickly it eases after the character (per second; higher = tighter), and
## how far it looks ahead of the character in its walking direction.
@export var camera_pitch: float = 50.0
@export var camera_distance: float = 25.0
@export var camera_fov: float = 30.0
@export var camera_ease: float = 6.0
@export var camera_lead: float = 2.5
## A pack this close (metres) pulls the character off the path to fight it.
@export var detour_range: float = 13.0
## Gives up on a detour after this many seconds (it walks on; they may still chase).
@export var detour_time: float = 15.0
## Chance that a monster is a Brute instead of a Crawler.
@export var brute_chance: float = 0.3
## How much flesh covers the ground (0..1). Strongest next to the tree: Act 1
## Zone 1 is 1.0, later zones get less.
@export_range(0.0, 1.0) var corruption: float = 1.0:
	set(value):
		corruption = value
		if _ground_material != null:
			_ground_material.set_shader_parameter("corruption", corruption)

## Metres walked in total (shown in the HUD for now).
var distance: float = 0.0
## Set by AutoCombat while a monster is touching the character.
var blocked: bool = false
## Debug key 4.
var debug_stopped: bool = false
## The character is down (marching and fighting stop until the run starts again).
var dying: bool = false
var marching: bool:
	get:
		return not blocked and not debug_stopped and not dying
var zone: ZoneLayout
var zone_number: int = 0
## The current zone's area level (Progression): its monsters' XP.
var area_level: int = 1
## Seconds in the current zone (pacing check, F3 overlay; Jacob: a zone ~6 min).
var zone_time: float = 0.0
var _shake := 0.0  # Camera shake from hits on the character (metres).

## Scenery cell size (metres), and how far from the character cells are built / freed.
const CELL := 16.0
const LOAD_RADIUS := 46.0
const UNLOAD_RADIUS := 62.0
## Packs are spawned this close and removed (if not fighting) this far away.
const PACK_SPAWN := 42.0
const PACK_DESPAWN := 60.0
## The character follows the path toward a point this far ahead of where it is.
const PATH_LOOKAHEAD := 5.0

var _ground_material: ShaderMaterial
var _mood_filter: ShaderMaterial
var _ash: AshField
var _light_map: LightMap
var _rng := RandomNumberGenerator.new()
## How far along the main path the character has got (metres).
var _progress: float = 0.0
## The pack the character has left the path for (empty = none), and time left on it.
var _detour: Dictionary = {}
var _detour_left: float = 0.0
## Walking direction (flat x, z).
var _facing := Vector2(0, -1)
var _moving: bool = false
var _cells: Dictionary = {}  # Vector2i -> Node3D holding that cell's scenery.
## Scenery waiting to be added: [cell holder, node]. Building a prop (and
## merging its meshes) costs a few ms, so it's spread over frames (Phase 5).
var _build_queue: Array = []
## Milliseconds per frame spent adding queued scenery (at least one piece).
const BUILD_BUDGET_MS := 3.0
var _cam_target := Vector3.ZERO
## Debug `-- --seed=<n>`: the first zone's seed.
var _first_seed: int = -1
## Debug `-- --spin`: the character walks on the spot, turning slowly.
var _spin: bool = false
var _spin_angle: float = 0.0

@onready var _ground: MeshInstance3D = $Ground
@onready var _scenery: Node3D = $Scenery
@onready var _player: Player = $Player
@onready var _camera: Camera3D = $Camera
var _ambience: Ambience


func _ready() -> void:
	_rng.randomize()
	if OS.is_debug_build():
		for arg in OS.get_cmdline_user_args():
			if arg == "--brutes":  # Only Brutes (to test blocking).
				brute_chance = 1.0
			elif arg.begins_with("--cam="):  # Camera: pitch°, distance m, fov°.
				var v := arg.trim_prefix("--cam=").split(",")
				camera_pitch = float(v[0])
				camera_distance = float(v[1]) if v.size() > 1 else camera_distance
				camera_fov = float(v[2]) if v.size() > 2 else camera_fov
			elif arg.begins_with("--mood="):  # Start with a mood preset (off, moody, dark).
				Mood.current = maxi(0, Mood.Preset.keys().find(arg.trim_prefix("--mood=").to_upper())) as Mood.Preset
			elif arg.begins_with("--speed="):  # Walk faster (for checks).
				march_speed *= float(arg.trim_prefix("--speed="))
			elif arg.begins_with("--seed="):  # The same zone every time.
				_first_seed = int(arg.trim_prefix("--seed="))
			elif arg == "--spin":  # Doll check: walk on the spot, turning slowly; no monsters.
				_spin = true
				camera_lead = 0.0
	# Footstep dust, arrows and fireballs go into the scenery (world space).
	_player.ground = _scenery
	_ground_material = _ground.mesh.surface_get_material(0) as ShaderMaterial
	_ground_material.shader = preload("res://shaders/open_ground.gdshader")
	_ground_material.set_shader_parameter("corruption", corruption)
	_make_mood_filter()
	_light_map = LightMap.new()
	add_child(_light_map)
	_ash = AshField.new()
	add_child(_ash)
	Mood.apply(Mood.current, ($WorldEnvironment as WorldEnvironment).environment, _mood_filter)
	Sfx.setup(self, _camera, _player)
	_ambience = Ambience.new()
	add_child(_ambience)
	_player.hurt.connect(_on_player_hurt)
	_player.died.connect(_on_player_died)
	_start_zone()

	var combat := AutoCombat.new()
	combat.world = self
	combat.player = _player
	combat.camera = _camera
	add_child(combat)


func _process(delta: float) -> void:
	Heartbeat.advance(delta)
	if not dying:
		zone_time += delta
	if _spin:
		_spin_angle += delta * 0.6
		var a := _spin_angle
		_player.facing = Vector3(-sin(a), 0, -cos(a))
		_player.walking = fmod(_spin_angle, TAU) < PI * 1.5  # Stands for the last quarter turn.
		_update_camera(delta)
		return
	_update_packs()
	_moving = false
	if marching:
		_walk(delta)
	_player.walking = _moving
	_update_camera(delta)
	_update_cells(false)
	_flush_build_queue(false)
	distance_changed.emit(_progress, zone.length)


## The end of the zone's path. The last zone of an act is where the act's boss
## goes (Jacob: a boss later, then on to the next act); for now it goes
## straight on.
func _finish_zone() -> void:
	print("Zone %d done in %.1f min" % [zone_number, zone_time / 60.0])
	zone_finished.emit(zone_number)
	var az := Progression.act_and_zone(zone_number)
	if az.y == Progression.ZONES_PER_ACT:
		# TODO: the act boss fight, then on to the next act; the boss will open the slot.
		_player.unlock_slots_for_act(az.x)
	_start_zone()


## A fresh zone: everything from the last one is cleared and the character
## stands at the new one's entrance.
func _start_zone() -> void:
	for node in _scenery.get_children():
		node.queue_free()
	_cells.clear()
	for job in _build_queue:
		(job[1] as Node).free()
	_build_queue.clear()
	zone_number += 1
	var zone_seed := _first_seed if _first_seed >= 0 and zone_number == 1 else _rng.randi()
	zone = ZoneLayout.new(zone_seed, brute_chance)
	if _ambience != null:
		_ambience.set_zone(zone_seed)
	area_level = Progression.area_level(zone_number)
	print("Zone %d (seed %d): path %d m, %d packs" % [zone_number, zone_seed, int(zone.length), zone.packs.size()])
	zone_started.emit(zone_number)
	_ground_material.set_shader_parameter("zone_map", ImageTexture.create_from_image(zone.map))
	for arg in OS.get_cmdline_user_args():
		if OS.is_debug_build() and arg.begins_with("--map="):  # Debug: save the path map (dark = path).
			zone.map.save_png(arg.trim_prefix("--map="))
	var b := ZoneLayout.BOUNDS
	_ground_material.set_shader_parameter("zone_rect", Vector4(b.position.x, b.position.y, b.size.x, b.size.y))
	zone_time = 0.0
	_progress = 0.0
	_detour = {}
	_facing = zone.dir_at(0.0)
	_player.facing = Vector3(_facing.x, 0, _facing.y)
	_set_player(zone.entrance())
	_ash.position = _player.position
	_update_cells(true)
	_flush_build_queue(true)
	_update_camera(0.0, true)


## One step of walking: toward the pack being visited, else along the main
## path. The character turns smoothly, so the path's bends become curves.
func _walk(delta: float) -> void:
	var pos := Vector2(_player.position.x, _player.position.z)
	# Footsteps: stone on the trail, now and then wet flesh off it.
	_player.flesh_underfoot = 0.0 if zone.path_distance(pos) < 2.5 else corruption * 0.5
	_pick_detour(pos, delta)
	var target: Vector2
	if not _detour.is_empty():
		target = _detour.pos
	else:
		_progress = zone.nearest_s(pos, _progress, _progress + 25.0)
		# Never wait on the path: where it folds back, the point ahead can be
		# right beside the character, so look further along until it isn't.
		while zone.point_at(_progress + PATH_LOOKAHEAD).distance_to(pos) < 2.0 and _progress < zone.length:
			_progress += 1.0
		if _progress >= zone.length - 2.0:
			_finish_zone()
			return
		target = zone.point_at(_progress + PATH_LOOKAHEAD)
	var to := target - pos
	if to.length() < 0.8:
		return  # Waiting where the pack was (its monsters are on their way).
	_facing = _facing.slerp(to.normalized(), 1.0 - exp(-7.0 * delta)).normalized()
	var step := march_speed * _player.stats.speed(&"movement_speed") * delta  # Faster with movement speed.
	var moved := _facing * step
	distance += step
	_set_player(pos + moved)
	_moving = true
	if not _player.is_attacking():
		_player.facing = Vector3(_facing.x, 0, _facing.y)
	# The ash box follows the character; the flakes stay put in the air.
	_ash.shift(-moved.x)
	_ash.advance(-moved.y)


## Leave the path for the nearest uncleared pack within `detour_range`; drop it
## once it's cleared or after `detour_time` seconds.
func _pick_detour(pos: Vector2, delta: float) -> void:
	if not _detour.is_empty():
		_detour_left -= delta
		if _detour.cleared:
			_detour = {}
		elif _detour_left <= 0.0:
			_detour.skipped = true
			_detour = {}
		else:
			return
	var best_d := detour_range
	for pack in zone.packs:
		if pack.cleared or pack.get("skipped", false):
			continue
		var d := (pack.pos as Vector2).distance_to(pos)
		if d < best_d:
			best_d = d
			_detour = pack
	if not _detour.is_empty():
		_detour_left = detour_time


func _set_player(p: Vector2) -> void:
	_player.position = Vector3(p.x, 0, p.y)
	Mood.set_focus(_player.position)


## The camera eases after a point a little ahead of the character, looking down
## at it (`camera_pitch` degrees, `camera_distance` metres); the ground plane
## follows it (its pattern is in world space, so it stays put).
func _update_camera(delta: float, snap: bool = false) -> void:
	var at := Vector3(_player.position.x, 0, _player.position.z) + Vector3(_facing.x, 0, _facing.y) * camera_lead
	_cam_target = at if snap else _cam_target.lerp(at, 1.0 - exp(-camera_ease * delta))
	var pitch := deg_to_rad(camera_pitch)
	var look := _cam_target + Vector3(0, 0.6, 0)
	_camera.position = look + Vector3(0, sin(pitch), cos(pitch)) * camera_distance
	# Debug: a fov of 0 (`-- --cam=pitch,dist,0`) is a flat projection (no
	# perspective, like Diablo 2), as wide as the perspective view at that distance.
	if camera_fov <= 1.0:
		_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		_camera.size = 2.0 * camera_distance * tan(deg_to_rad(22.5))
	else:
		_camera.fov = camera_fov
	_camera.look_at(look, Vector3.UP)
	if _shake > 0.0:  # Hits on the character shake the view a little.
		_shake = maxf(0.0, _shake - delta * 0.6)
		_camera.position += Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), 0.0) * _shake
	_ground.position.x = _cam_target.x
	_ground.position.z = _cam_target.z
	_light_map.update(_player.global_position)  # Every frame: lights flicker and move.


## Spawn packs the character comes near; remove far ones that aren't fighting
## (the dead stay dead, the rest come back when it returns).
func _update_packs() -> void:
	var pos := Vector2(_player.position.x, _player.position.z)
	for pack in zone.packs:
		if pack.cleared:
			continue
		var d := (pack.pos as Vector2).distance_to(pos)
		var spawned: bool = pack.get("spawned", false)
		if not spawned and d < PACK_SPAWN:
			_spawn_pack(pack)
		elif spawned and d > PACK_DESPAWN and not _pack_fighting(pack):
			for enemy in pack.nodes:
				if is_instance_valid(enemy):
					(enemy as Enemy).queue_free()
			pack.nodes = []
			pack.spawned = false


func _spawn_pack(pack: Dictionary) -> void:
	var group: Array = []
	for i in pack.members.size():
		if pack.dead[i]:
			continue
		var m: Dictionary = pack.members[i]
		var enemy := Enemy.new()
		enemy.setup(m.kind, area_level)
		enemy.target = _player
		enemy.pack = group
		if pack.ambush:
			enemy.aggro_range *= 1.8  # Lurking further out: they spot it from afar and charge in.
		var p: Vector2 = pack.pos + m.off
		enemy.position = Vector3(p.x, 0, p.y)
		var index: int = i
		enemy.died.connect(func(e: Enemy) -> void:
			_on_member_died(pack, index)
			_xp_wisp(e.global_position, Progression.kill_xp(e.kind, area_level, _player.level))
			if _player.has_support(&"life_flask"):  # Blood leech: the kill's blood into the flask.
				blood_drained.emit(_camera.unproject_position(e.global_position + Vector3(0, 0.6, 0)))
			var loot := Loot.roll(e.kind, area_level)
			if loot != null:
				LootDrop.spawn(_scenery, _scenery.to_local(e.global_position), loot, self, _player))
		group.append(enemy)
		_scenery.add_child(enemy)
	pack.nodes = group
	pack.spawned = true


func _on_member_died(pack: Dictionary, index: int) -> void:
	pack.dead[index] = true
	if not pack.dead.has(false):
		pack.cleared = true


## The fight is over and the character walks on (Jacob: loot lies there until
## the pack is killed and you move on; then it gets picked up).
func is_moving_on() -> bool:
	return _moving and not dying and is_calm()


## No monster round the character is fighting.
func is_calm() -> bool:
	for node in get_tree().get_nodes_in_group("enemies"):
		var e := node as Enemy
		if e != null and e.aggro and e.hp > 0.0 and e.global_position.distance_to(_player.global_position) < 14.0:
			return false
	return true


func _pack_fighting(pack: Dictionary) -> bool:
	for enemy in pack.nodes:
		if is_instance_valid(enemy) and (enemy as Enemy).aggro:
			return true
	return false


## Build the scenery cells near the character (one per frame once running, so
## there's no hitch) and free the far ones.
func _update_cells(all: bool) -> void:
	var pos := Vector2(_player.position.x, _player.position.z)
	for key in _cells.keys():
		if _cell_centre(key).distance_to(pos) > UNLOAD_RADIUS:
			(_cells[key] as Node3D).queue_free()
			_cells.erase(key)
	var lo := Vector2i(floori((pos.x - LOAD_RADIUS) / CELL), floori((pos.y - LOAD_RADIUS) / CELL))
	var hi := Vector2i(floori((pos.x + LOAD_RADIUS) / CELL), floori((pos.y + LOAD_RADIUS) / CELL))
	for cy in range(lo.y, hi.y + 1):
		for cx in range(lo.x, hi.x + 1):
			var key := Vector2i(cx, cy)
			if _cells.has(key) or _cell_centre(key).distance_to(pos) > LOAD_RADIUS:
				continue
			_cells[key] = _build_cell(key)
			if not all:
				return


func _queue_add(holder: Node3D, node: Node3D) -> void:
	_build_queue.append([holder, node])


## Adds queued scenery until the frame's budget is spent (`all`: everything).
func _flush_build_queue(all: bool) -> void:
	var start := Time.get_ticks_usec()
	while not _build_queue.is_empty():
		var job: Array = _build_queue.pop_front()
		var holder: Node3D = job[0]
		if is_instance_valid(holder) and not holder.is_queued_for_deletion():
			holder.add_child(job[1])
		else:
			(job[1] as Node).free()  # Its cell was dropped before it was built.
		if not all and (Time.get_ticks_usec() - start) / 1000.0 > BUILD_BUDGET_MS:
			return


func _cell_centre(key: Vector2i) -> Vector2:
	return (Vector2(key) + Vector2(0.5, 0.5)) * CELL


## One cell's scenery (always the same for the same zone and cell): small
## clutter, 0–3 props kept off the path (spine growths; rarely a dead machine,
## a hint of the old world), sometimes low mist, and any landmark standing in it.
func _build_cell(key: Vector2i) -> Node3D:
	var holder := Node3D.new()
	_scenery.add_child(holder)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(key.x, key.y, zone.zone_seed))
	var base := Vector2(key) * CELL
	var centre := _cell_centre(key)

	var clutter := ClutterPatch.new()
	clutter.setup(rng.randi(), CELL, 0.45)
	clutter.position = Vector3(centre.x, 0, centre.y)
	clutter.rotation.y = rng.randf() * TAU
	_queue_add(holder, clutter)

	for i in rng.randi_range(0, 3):
		var p := base + Vector2(rng.randf(), rng.randf()) * CELL
		if zone.path_distance(p) < 3.5:
			continue
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		var prop: Node3D
		if rng.randf() < 0.08:
			var machine := MachineProp.new()
			machine.setup(side, rng.randi(), corruption)
			prop = machine
		else:
			var spine := SpineProp.new()
			spine.setup(side, rng.randi(), SpineProp.pick_kind(rng, corruption))
			prop = spine
		prop.position = Vector3(p.x, 0, p.y)
		prop.rotation.y = rng.randf() * TAU
		_queue_add(holder, prop)

	if rng.randf() < 0.1:
		var mist := MistPatch.new()
		mist.setup(rng.randf_range(8.0, 16.0), rng.randf_range(0.5, 0.8))
		mist.position = Vector3(centre.x + rng.randf_range(-4.0, 4.0), 0, centre.y + rng.randf_range(-4.0, 4.0))
		mist.rotation.y = rng.randf() * TAU
		_queue_add(holder, mist)

	var area := Rect2(base, Vector2(CELL, CELL))
	for l in zone.landmarks:
		if not area.has_point(l.pos):
			continue
		var landmark: Node3D
		if l.kind == 0:
			var skeleton := GiantSkeleton.new()
			skeleton.setup(l.side, l.seed)
			landmark = skeleton
		else:
			var ruin := RuinProp.new()
			ruin.setup(l.side, l.seed)
			landmark = ruin
		landmark.position = Vector3(l.pos.x, 0, l.pos.y)
		landmark.rotation.y = l.rot
		_queue_add(holder, landmark)
	for t in zone.torches:
		if not area.has_point(t.pos):
			continue
		var torch := TorchProp.new()
		torch.setup(t.seed)
		torch.position = Vector3(t.pos.x, 0, t.pos.y)
		_queue_add(holder, torch)
	return holder


## The full-screen mood filter over the 3D view (canvas layer 0, under the HUD).
func _make_mood_filter() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 0
	add_child(layer)
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mood_filter = ShaderMaterial.new()
	_mood_filter.shader = preload("res://shaders/mood_filter.gdshader")
	rect.material = _mood_filter
	layer.add_child(rect)


## Debug: 4 = stop/start walking; 7 = next mood preset (off, moody, dark);
## N = skip to the next zone.
func _unhandled_input(event: InputEvent) -> void:
	if not OS.is_debug_build():
		return
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode == KEY_4:
		debug_stopped = not debug_stopped
	elif key.keycode == KEY_7:
		var next := (Mood.current + 1) % Mood.Preset.size()
		Mood.apply(next as Mood.Preset, ($WorldEnvironment as WorldEnvironment).environment, _mood_filter)
		print("Mood: ", Mood.Preset.keys()[next])
	elif key.keycode == KEY_N:
		_start_zone()


## A hit on the character shakes the view (more for more life lost).
func _on_player_hurt(life_lost: float, ff_lost: float, _ff_broke: bool) -> void:
	var max_life := maxf(_player.stats.total(&"max_life"), 1.0)
	_shake = maxf(_shake, 0.05 + 0.5 * life_lost / max_life + (0.03 if ff_lost > 0.0 else 0.0))


## Down (Jacob: for now the run starts again from zone 1): it falls, marching
## and fighting stop, the HUD fades to "You died"; then a fresh zone 1 and the
## character back on its feet, full. Level and XP are kept.
func _on_player_died() -> void:
	dying = true
	_shake = 0.25
	_player.play_death()
	get_tree().create_timer(3.0).timeout.connect(func() -> void:
		zone_number = 0
		_start_zone()
		_player.revive()
		dying = false)


## An item dropped from the inventory (Hud.item_dropped; Jacob: gear and body
## parts): tossed out by the character's feet like loot, its glow, name and
## beam, but marked so it's never picked up (LootDrop.dropped). It fades like
## any unpicked drop (LootDrop.LIFETIME, or when the zone ends).
func drop_item(item: ItemData) -> void:
	if _player == null:
		return
	var drop := LootDrop.spawn(_scenery, _scenery.to_local(_player.global_position), item, self, _player)
	drop.dropped = true


## A kill's XP: a small glowing wisp rises from the corpse and flies into the
## character; the XP counts when it arrives.
func _xp_wisp(from: Vector3, amount: float) -> void:
	if amount <= 0.0:
		return
	_wisp(from, Color(1.0, 0.78, 0.45), 0.45, func() -> void: _player.gain_xp(amount))


## A glowing mote rising off a corpse and flying into the character; `arrive`
## runs when it gets there (if the character is up).
func _wisp(from: Vector3, color: Color, size: float, arrive: Callable) -> void:
	var wisp := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	wisp.mesh = quad
	var mat := FX.glow_material(true)
	mat.albedo_color = color
	wisp.material_override = mat
	wisp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_scenery.add_child(wisp)
	var start := _scenery.to_local(from) + Vector3(0, 0.6, 0)
	wisp.position = start
	var rise := start + Vector3(randf_range(-0.8, 0.8), 1.6, randf_range(-0.8, 0.8))
	var fly := func(t: float) -> void:
		if not is_instance_valid(_player):
			return
		var end := _scenery.to_local(_player.global_position) + Vector3(0, 1.0, 0)
		var a := start.lerp(rise, t)
		var b := rise.lerp(end, t)
		wisp.position = a.lerp(b, t)
		wisp.scale = Vector3.ONE * (1.0 - 0.5 * t)
	var tween := wisp.create_tween()
	tween.tween_interval(randf_range(0.15, 0.3))
	tween.tween_method(fly, 0.0, 1.0, 0.75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void:
		if not _player.dead:
			arrive.call()
		wisp.queue_free())
