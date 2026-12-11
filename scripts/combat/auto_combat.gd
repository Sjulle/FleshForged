class_name AutoCombat
extends Node
## Basic auto-combat for the test enemies. The character turns to the nearest
## enemy in reach of its skill (from any side: they swarm it) and attacks:
## - melee weapon: within the cleave's reach → it cleaves; the strike hits every
##   enemy inside the cleave's arc round where it faces;
## - bow: within Multishot's range → it shoots; at the release a fan of arrows
##   flies at it (Arrow does the hits);
## - bare hands: the same with Fireball's range; at the throw a fireball flies at
##   it and bursts with splash (FireballProjectile does the hits);
## - an enemy touching the character (any side) stops it walking until it's dead;
## - a cleave hit gives a short hit-stop and a small camera shake; an arrow hit
##   only a little shake.
## Created by World.

## An enemy this close to the character's edge (metres, edge to edge) stops it walking.
const BLOCK_DISTANCE := 0.4
## Real seconds the game nearly freezes on a hit.
const HIT_STOP := 0.06
const HIT_STOP_SCALE := 0.05
## Camera shake strength (metres) at full trauma; trauma decays per second.
const SHAKE_STRENGTH := 0.12
const SHAKE_DECAY := 3.0
## Shake added per arrow hit (Brute: more).
const ARROW_TRAUMA := 0.18
const ARROW_TRAUMA_HEAVY := 0.28
## Shake when a fireball bursts on something (Brute: more).
const FIREBALL_TRAUMA := 0.5
const FIREBALL_TRAUMA_HEAVY := 0.65
## Multishot tree: Barrage's second volley (seconds after, damage share) and
## Rain of Arrows (arrows, metres round the target, damage share, seconds
## before the first lands and between them, drop height and speed).
const BARRAGE_DELAY := 0.15
const BARRAGE_DAMAGE := 0.6
const RAIN_ARROWS := 6
const RAIN_RADIUS := 1.8
const RAIN_DAMAGE := 0.6
const RAIN_START := 0.2
const RAIN_GAP := 0.05
const RAIN_HEIGHT := 7.0
const RAIN_SPEED := 20.0

var world: World
var player: Player
var camera: Camera3D

var _trauma: float = 0.0
var _target: Enemy  # The ranged skill's target for the attack being wound up.
var _rune: EchoRune  # The Echo Rune on the ground (support skill), if any.
## Echo Rune's tree (EchoRuneTree): Twin Echo's fan (degrees each side),
## Aftershock, Rune Volley, the ranged path's attack speed by the rune.
const TWIN_SPREAD := 12.0
const AFTERSHOCK_DELAY := 0.4
const AFTERSHOCK_DAMAGE := 0.5
const AFTERSHOCK_RADIUS := 3.0
const RUNE_VOLLEY := 6
const QUICKENING_RANGE := 4.0
const QUICKENING_SPEED := 20.0
const RESONANCE_SPEED := 5.0
const RESONANCE_TIME := 4.0
const RESONANCE_STACKS := 5
var _resonance: Array[float] = []  # Seconds left on each Resonance stack.
var _rune_haste := [0.0, 0.0]  # [increased %, more %] attack speed handed to the stats last.
var _demo := false  # Debug (--runedemo): echoes fire with no enemy near.


func _ready() -> void:
	player.attack_hit.connect(_on_attack_hit)
	if OS.is_debug_build() and "--runedemo" in OS.get_cmdline_user_args():
		_rune_demo.call_deferred()


## Debug (`-- --runedemo`): after a second, an Echo Rune at the character's feet
## echoes the equipped skill every 0.6 s (with its tree, aimed where the
## character faces if no enemy is near), so its whole life (carve, flares,
## shockwaves, crumble, impression) can be watched in one spot.
func _rune_demo() -> void:
	await get_tree().create_timer(1.0).timeout
	_target = null
	_lay_rune()
	for i in _rune.echoes_left:
		await get_tree().create_timer(0.6).timeout
		_demo = true
		_echo(player.active_skill())
		_demo = false


func _process(delta: float) -> void:
	_update_rune(delta)
	if player.dead:  # Down: no fighting (World plays the death).
		return
	var blocked := false
	var skill := player.active_skill()
	var nearest: Enemy = null
	var nearest_gap := INF
	for node in get_tree().get_nodes_in_group("enemies"):
		var enemy := node as Enemy
		if enemy.hp <= 0.0:
			continue
		var v := enemy.global_position - player.global_position
		v.y = 0.0
		var gap := v.length() - enemy.radius  # From the character's middle to the enemy's edge.
		if gap <= BLOCK_DISTANCE + Enemy.TARGET_RADIUS:
			blocked = true
		if gap < nearest_gap and gap <= _reach(skill):
			nearest = enemy
			nearest_gap = gap
	world.blocked = blocked
	if not player.is_attacking() and nearest != null:
		var to := nearest.global_position - player.global_position
		to.y = 0.0
		if to.length() > 0.01:
			player.facing = to.normalized()
		_target = nearest
		if _wants_rune(skill):
			player.carve_rune()  # Echo Rune first, then the main skill.
		elif skill == &"cleave":
			player.cleave()
		else:
			player.attack()

	_trauma = maxf(0.0, _trauma - SHAKE_DECAY * delta)
	var shake := SHAKE_STRENGTH * _trauma * _trauma
	camera.h_offset = randf_range(-1.0, 1.0) * shake
	camera.v_offset = randf_range(-1.0, 1.0) * shake


func _on_attack_hit(skill: StringName) -> void:
	if skill == &"echo_rune":
		_lay_rune()
		return
	player.next_turn()  # Equipped main skills take turns (Jacob).
	_echo_later(skill)
	if skill == &"multishot":
		_loose_arrows()
		return
	if skill == &"fireball":
		_throw_fireball()
		return
	var damage: float = player.skill_numbers(&"cleave").damage
	var hits := 0
	var heavy := false
	for node in get_tree().get_nodes_in_group("enemies"):
		var enemy := node as Enemy
		var v := enemy.global_position - player.global_position
		if not _in_arc(v, enemy.radius):
			continue
		hits += 1
		heavy = heavy or enemy.kind == Enemy.Kind.BRUTE
		enemy.take_hit(damage, Vector3(v.x, 0, v.z).normalized())
	if hits > 0:
		_hit_stop()
		_trauma = minf(1.0, _trauma + (0.7 if heavy else 0.45))


## Is a point (relative to the character, flat) inside the cleave's arc round
## where the character faces, counting the enemy's radius?
func _in_arc(v: Vector3, enemy_radius: float) -> bool:
	var flat := _local(v)
	var dist := flat.length()
	if dist > Cleave.RANGE + enemy_radius:
		return false
	if dist <= enemy_radius:
		return true
	var angle := absf(atan2(flat.x, flat.y))
	var allowance := asin(clampf(enemy_radius / dist, 0.0, 1.0))
	return angle <= deg_to_rad(Cleave.ARC_DEGREES * 0.5) + allowance


## Multishot's release: a fan of arrows from the bow at the target's middle (or
## straight ahead if it's gone, e.g. when shooting with the debug key), with the
## numbers and big nodes of its tree (MultishotTree.numbers). Barrage looses a
## second, weaker fan right after; Rain of Arrows drops more round the target.
func _loose_arrows() -> void:
	var n := player.skill_numbers(&"multishot")
	var from := player.launch_point(&"multishot")
	var dir := _aim(from, n.range)
	_volley(from, dir, n, 1.0)
	if n.barrage:
		get_tree().create_timer(BARRAGE_DELAY).timeout.connect(func() -> void:
			if is_instance_valid(player):
				_volley(player.launch_point(&"multishot"), dir, n, BARRAGE_DAMAGE))
	if n.rain:
		var at := from + dir * float(n.range)
		if is_instance_valid(_target) and _target.hp > 0.0:
			at = _target.global_position
		_rain(player.ground.to_local(Vector3(at.x, 0.0, at.z)), n)
	_target = null


func _volley(from: Vector3, dir: Vector3, n: Dictionary, power: float) -> void:
	var count: int = n.arrows
	for i in count:
		var angle := 0.0 if count < 2 else (i / float(count - 1) - 0.5) * float(n.spread)
		var arrow := _new_arrow(n, float(n.damage) * power)
		arrow.velocity = dir.rotated(Vector3.UP, deg_to_rad(angle)) * float(n.speed)
		arrow.position = player.ground.to_local(from)  # Placed before it enters the tree.
		player.ground.add_child(arrow)


## Rain of Arrows: RAIN_ARROWS fall one after another round `at` (scenery space,
## on the ground), starting a moment after the volley.
func _rain(at: Vector3, n: Dictionary) -> void:
	for i in RAIN_ARROWS:
		var land := at + Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * sqrt(randf()) * RAIN_RADIUS
		var tilt := Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0)) * 1.5
		var arrow := _new_arrow(n, float(n.damage) * RAIN_DAMAGE)
		arrow.falling = true
		arrow.velocity = Vector3(0, -RAIN_SPEED, 0) + tilt
		arrow.position = land + Vector3(0, RAIN_HEIGHT, 0) - tilt * (RAIN_HEIGHT / RAIN_SPEED)
		var ground := player.ground
		get_tree().create_timer(RAIN_START + i * RAIN_GAP).timeout.connect(func() -> void:
			if is_instance_valid(ground):
				ground.add_child(arrow)
			else:
				arrow.free())


func _new_arrow(n: Dictionary, damage: float) -> Arrow:
	var arrow := Arrow.new()
	arrow.damage = damage
	arrow.pierce = n.pierce
	arrow.mods = n
	arrow.origin = player.global_position
	arrow.hit.connect(_on_arrow_hit)
	return arrow


## Fireball's throw: one fireball from the hand at the target's middle, with
## the numbers and big nodes of its tree (FireballTree.numbers).
func _throw_fireball() -> void:
	var from := player.launch_point(&"fireball")
	var aim := _aim(from, Fireball.RANGE)
	_launch_fireball(from, aim, 1.0)
	var extra: int = player.skill_numbers(&"fireball").get("extra", 0)
	for k in extra:  # Extra projectiles (Splitting Draught): fanned to either side.
		var side := (k / 2 + 1) * (1.0 if k % 2 == 0 else -1.0)
		_launch_fireball(from, aim.rotated(Vector3.UP, deg_to_rad(12.0 * side)), 1.0)
	_target = null


## One fireball from `from` (world space) along `dir`, `power` of the damage
## (Echo Rune's echoes throw weaker ones).
func _launch_fireball(from: Vector3, dir: Vector3, power: float, speed: float = 1.0) -> void:
	var n := player.skill_numbers(&"fireball")
	var fireball := FireballProjectile.new()
	fireball.velocity = dir * float(n.speed) * speed
	fireball.damage = n.damage * power
	fireball.splash_damage = n.splash_damage * power
	fireball.splash_radius = n.splash_radius
	fireball.mods = n
	fireball.burst.connect(_on_fireball_burst)
	fireball.position = player.ground.to_local(from)  # Placed first, so its embers start there.
	player.ground.add_child(fireball)


## Direction from `from` to the target's middle, or where the character faces
## (dipping to the ground at `reach`) if it's gone, e.g. with the debug key.
func _aim(from: Vector3, reach: float) -> Vector3:
	var aim := from + player.facing * reach + Vector3(0, -0.9, 0)
	if is_instance_valid(_target) and _target.hp > 0.0:
		aim = _target.global_position + Vector3(0, _target.radius, 0)
	return (aim - from).normalized()


func _on_fireball_burst(hits: int, heavy: bool) -> void:
	if hits == 0:
		return
	_hit_stop()
	_trauma = minf(1.0, _trauma + (FIREBALL_TRAUMA_HEAVY if heavy else FIREBALL_TRAUMA))


func _on_arrow_hit(enemy: Enemy) -> void:
	var add := ARROW_TRAUMA_HEAVY if enemy.kind == Enemy.Kind.BRUTE else ARROW_TRAUMA
	_trauma = minf(1.0, _trauma + add)


## How far (character's middle to an enemy's edge) the skill reaches; 0 = none.
func _reach(skill: StringName) -> float:
	match skill:
		&"cleave":
			return Cleave.RANGE
		&"multishot":
			return player.skill_numbers(&"multishot").range
		&"fireball":
			return Fireball.RANGE
	return -1.0


## A flat offset in the character's frame: x = to its right, y = ahead.
func _local(v: Vector3) -> Vector2:
	var fwd := player.facing
	var right := Vector3(-fwd.z, 0, fwd.x)
	return Vector2(v.dot(right), v.dot(fwd))


func _hit_stop() -> void:
	Engine.time_scale = HIT_STOP_SCALE
	get_tree().create_timer(HIT_STOP, true, false, true).timeout.connect(_end_hit_stop)


func _end_hit_stop() -> void:
	Engine.time_scale = 1.0


## Echo Rune (support): carve one when a fight starts and none is taking
## echoes, if the main skill can be used (it's what gets echoed).
func _wants_rune(skill: StringName) -> bool:
	if not player.has_support(&"echo_rune") or skill == &"":
		return false
	return not (is_instance_valid(_rune) and _rune.is_alive())


## Lays the rune on the ground between the character and its target (up to
## 2.5 m out), in the scenery's space so it stays where it was carved (with
## Bound Rune it slides along at the character's side instead). Its tree sets
## how long it lasts and how many echoes it holds.
func _lay_rune() -> void:
	var n := _rune_numbers()
	var at := player.global_position
	if n.bound_rune:
		at += _bound_offset()
	elif is_instance_valid(_target):
		var to := _target.global_position - at
		to.y = 0.0
		at += to.normalized() * minf(to.length() * 0.5, 2.5) if to.length() > 0.01 else Vector3.ZERO
	_rune = EchoRune.new()
	_rune.duration = n.duration
	_rune.echoes_left = n.echoes
	_rune.bound = n.bound_rune
	_rune.position = player.ground.to_local(Vector3(at.x, player.global_position.y, at.z))
	player.ground.add_child(_rune)
	_target = null


## Echo Rune's numbers with its tree (EchoRuneTree.numbers).
func _rune_numbers() -> Dictionary:
	return EchoRuneTree.numbers(player.skill_tree(&"echo_rune"))


## Bound Rune: where it rides, beside and a little behind the character.
func _bound_offset() -> Vector3:
	var side := player.facing.cross(Vector3.UP).normalized()
	return side * 1.3 - player.facing * 0.4


## Each frame: Bound Rune follows the character; the ranged path's attack
## speed by the rune (Quick Hands, Quickening Glyph) and Resonance's stacks go
## to the stats as the "Echo Rune" source.
func _update_rune(delta: float) -> void:
	var alive := is_instance_valid(_rune) and _rune.is_alive()
	if alive and _rune.bound:
		var at := player.global_position + _bound_offset()
		var to := player.ground.to_local(Vector3(at.x, player.global_position.y, at.z))
		_rune.position = _rune.position.lerp(to, minf(1.0, delta * 8.0))
	for i in range(_resonance.size() - 1, -1, -1):
		_resonance[i] -= delta
		if _resonance[i] <= 0.0:
			_resonance.remove_at(i)
	var increased := _resonance.size() * RESONANCE_SPEED
	var more := 0.0
	if alive and player.has_support(&"echo_rune"):
		var v := player.global_position - _rune.global_position
		v.y = 0.0
		if v.length() <= QUICKENING_RANGE:
			var n := _rune_numbers()
			increased += float(n.near_speed) * 100.0
			if n.quickening:
				more = QUICKENING_SPEED
	if increased != _rune_haste[0] or more != _rune_haste[1]:
		_rune_haste = [increased, more]
		var mods: Array = []
		if increased > 0.0:
			mods.append(Stats.mod(&"attack_speed", Stats.Kind.INCREASED, increased, "Echo Rune"))
		if more > 0.0:
			mods.append(Stats.mod(&"attack_speed", Stats.Kind.MORE, more, "Quickening Glyph"))
		player.stats.set_source("Echo Rune", mods)


## The rune echoes the main skill's hit a moment later.
func _echo_later(skill: StringName) -> void:
	if not (is_instance_valid(_rune) and _rune.is_alive()):
		return
	get_tree().create_timer(_rune_numbers().delay).timeout.connect(_echo.bind(skill))


## One echo: the skill again from the rune, at the tree's share of the damage
## (half to start), at the living enemy nearest the rune within its range. No
## enemy in range: no echo used. The paths' big nodes shape it (EchoRuneTree).
func _echo(skill: StringName) -> void:
	if not is_instance_valid(_rune) or not _rune.is_alive() or player.dead:
		return
	var n := _rune_numbers()
	var target := _nearest_to(_rune.global_position, n.range)
	if target == null and not _demo:
		return
	_rune.spend()
	var last := not _rune.is_alive()
	var from := _rune.launch_point()
	var dir := player.facing
	if target != null:
		dir = (target.global_position + Vector3(0, target.radius, 0) - from).normalized()
	var dirs: Array[Vector3] = [dir]
	if n.twin_echo:
		dirs = [dir.rotated(Vector3.UP, deg_to_rad(TWIN_SPREAD)), dir.rotated(Vector3.UP, deg_to_rad(-TWIN_SPREAD))]
	var share: float = n.share
	match skill:
		&"fireball":
			for d in dirs:
				_launch_fireball(from, d, share * float(n.spell), float(n.proj_speed))
		&"multishot":
			var m := player.skill_numbers(&"multishot").duplicate()
			m.speed = float(m.speed) * float(n.proj_speed)
			for d in dirs:
				_volley(from, d, m, share)
		&"cleave":  # A sweep all round the rune (Shatter Ring: twice as wide).
			var radius := Cleave.RANGE * float(n.area) * (2.0 if n.shatter_ring else 1.0)
			_shockwave(_rune, radius, _echo_damage(skill, n))
	if n.aftershock:
		var damage := _echo_damage(skill, n) * AFTERSHOCK_DAMAGE
		var radius := AFTERSHOCK_RADIUS * float(n.area)
		var rune := _rune
		get_tree().create_timer(AFTERSHOCK_DELAY).timeout.connect(func() -> void:
			if is_instance_valid(rune) and is_instance_valid(player):
				_shockwave(rune, radius, damage))
	if n.resonance:
		if _resonance.size() < RESONANCE_STACKS:
			_resonance.append(RESONANCE_TIME)
		else:  # Full: refresh the oldest.
			_resonance[_resonance.find(_resonance.min())] = RESONANCE_TIME
	if last and n.rune_volley:
		_rune_volley(skill, n)


## What one echo of `skill` deals to one enemy (for shockwaves).
func _echo_damage(skill: StringName, n: Dictionary) -> float:
	var damage: float = float(player.skill_numbers(skill).damage) * float(n.share)
	match skill:
		&"cleave":
			damage *= float(n.melee)
		&"fireball":
			damage *= float(n.spell)
	return damage


## A shockwave round `rune`: hurts every living enemy within `radius` m (to
## its edge), with a ring sweeping out over the ground.
func _shockwave(rune: EchoRune, radius: float, damage: float) -> void:
	EchoRune.shockwave(player.ground, rune.position, radius)
	for node in get_tree().get_nodes_in_group("enemies"):
		var enemy := node as Enemy
		var v := enemy.global_position - rune.global_position
		v.y = 0.0
		if enemy.hp > 0.0 and v.length() <= radius + enemy.radius:
			enemy.take_hit(damage, v.normalized() if v.length() > 0.01 else Vector3.FORWARD)


## Rune Volley: the last echo bursts into RUNE_VOLLEY projectiles all round the
## rune, fireballs or single arrows like the echoed skill (with Cleave, a
## shockwave twice as wide instead).
func _rune_volley(skill: StringName, n: Dictionary) -> void:
	if skill == &"cleave":
		_shockwave(_rune, Cleave.RANGE * float(n.area) * 2.0, _echo_damage(skill, n))
		return
	var from := _rune.launch_point()
	var m := {}
	if skill == &"multishot":
		m = player.skill_numbers(&"multishot").duplicate()
		m.arrows = 1
		m.speed = float(m.speed) * float(n.proj_speed)
	for i in RUNE_VOLLEY:
		var d := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / RUNE_VOLLEY + randf() * 0.2)
		if skill == &"fireball":
			_launch_fireball(from, (d + Vector3(0, -0.08, 0)).normalized(), float(n.share) * float(n.spell), float(n.proj_speed))
		else:
			_volley(from, d, m, float(n.share))


## The living enemy nearest `at` (world space) within `reach` m of its edge.
func _nearest_to(at: Vector3, reach: float) -> Enemy:
	var best: Enemy = null
	var best_gap := reach
	for node in get_tree().get_nodes_in_group("enemies"):
		var enemy := node as Enemy
		if enemy.hp <= 0.0:
			continue
		var v := enemy.global_position - at
		v.y = 0.0
		var gap := v.length() - enemy.radius
		if gap <= best_gap:
			best = enemy
			best_gap = gap
	return best
