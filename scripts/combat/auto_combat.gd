class_name AutoCombat
extends Node
## Basic auto-combat for the test enemies (step 2 start):
## - melee weapon: an enemy within the cleave's reach in front → the character
##   cleaves; the strike hits every enemy inside the cleave's arc;
## - bow: an enemy within Multishot's range ahead → the character shoots the
##   nearest one; at the release a fan of arrows flies at it (Arrow does the hits);
## - bare hands: the same with Fireball's range; at the throw a fireball flies at
##   it and bursts with splash (FireballProjectile does the hits);
## - an enemy right in front, in the character's lane, blocks the road: the march
##   stops until it's dead. A one-shot kill never blocks, so the march carries on;
## - a cleave hit gives a short hit-stop and a small camera shake; an arrow hit
##   only a little shake.
## Created by World.

## An enemy this close in front (metres, edge to edge) blocks the road.
const BLOCK_DISTANCE := 0.4
## Half-width of the character's lane, for blocking.
const LANE_HALF_WIDTH := 0.6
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

var world: World
var player: Player
var camera: Camera3D

var _trauma: float = 0.0
var _target: Enemy  # The ranged skill's target for the attack being wound up.


func _ready() -> void:
	player.attack_hit.connect(_on_attack_hit)


func _process(delta: float) -> void:
	var blocked := false
	var in_reach := false
	var skill := player.active_skill()
	var nearest: Enemy = null
	var nearest_dist := INF
	for node in get_tree().get_nodes_in_group("enemies"):
		var enemy := node as Enemy
		if enemy.hp <= 0.0:
			continue
		var v := enemy.global_position - player.global_position
		if -v.z < -0.5:
			continue  # Already behind the character.
		if _in_arc(v, enemy.radius):
			in_reach = true
		var dist := Vector2(v.x, v.z).length()
		if dist < nearest_dist and _in_ranged_reach(skill, v, enemy.radius):
			nearest = enemy
			nearest_dist = dist
		var gap := -v.z - enemy.radius
		if gap <= BLOCK_DISTANCE and absf(v.x) <= LANE_HALF_WIDTH + enemy.radius:
			blocked = true
	world.blocked = blocked
	if not player.is_attacking():
		if skill == &"cleave":
			if in_reach:
				player.cleave()
		elif skill != &"" and nearest != null:
			_target = nearest
			player.attack()

	_trauma = maxf(0.0, _trauma - SHAKE_DECAY * delta)
	var shake := SHAKE_STRENGTH * _trauma * _trauma
	camera.h_offset = randf_range(-1.0, 1.0) * shake
	camera.v_offset = randf_range(-1.0, 1.0) * shake


func _on_attack_hit(skill: StringName) -> void:
	if skill == &"multishot":
		_loose_arrows()
		return
	if skill == &"fireball":
		_throw_fireball()
		return
	var hits := 0
	var heavy := false
	for node in get_tree().get_nodes_in_group("enemies"):
		var enemy := node as Enemy
		var v := enemy.global_position - player.global_position
		if not _in_arc(v, enemy.radius):
			continue
		hits += 1
		heavy = heavy or enemy.kind == Enemy.Kind.BRUTE
		enemy.take_hit(Cleave.DAMAGE, Vector3(v.x, 0, v.z).normalized())
	if hits > 0:
		_hit_stop()
		_trauma = minf(1.0, _trauma + (0.7 if heavy else 0.45))


## Is a point (relative to the character, flat) inside the cleave's arc, counting
## the enemy's radius?
func _in_arc(v: Vector3, enemy_radius: float) -> bool:
	var flat := Vector2(v.x, -v.z)  # y = ahead.
	var dist := flat.length()
	if dist > Cleave.RANGE + enemy_radius:
		return false
	if dist <= enemy_radius:
		return true
	var angle := absf(atan2(flat.x, flat.y))
	var allowance := asin(clampf(enemy_radius / dist, 0.0, 1.0))
	return angle <= deg_to_rad(Cleave.ARC_DEGREES * 0.5) + allowance


## Multishot's release: a fan of arrows from the bow at the target's middle (or
## straight ahead if it's gone, e.g. when shooting with the debug key).
func _loose_arrows() -> void:
	var from := player.launch_point(&"multishot")
	var dir := _aim(from, Multishot.RANGE)
	var count := Multishot.ARROWS
	for i in count:
		var angle := 0.0 if count < 2 else (i / float(count - 1) - 0.5) * Multishot.SPREAD_DEGREES
		var arrow := Arrow.new()
		arrow.velocity = dir.rotated(Vector3.UP, deg_to_rad(angle)) * Multishot.ARROW_SPEED
		arrow.damage = Multishot.DAMAGE
		arrow.pierce = Multishot.PIERCE
		arrow.hit.connect(_on_arrow_hit)
		arrow.position = player.ground.to_local(from)  # Placed before it enters the tree.
		player.ground.add_child(arrow)
	_target = null


## Fireball's throw: one fireball from the hand at the target's middle.
func _throw_fireball() -> void:
	var from := player.launch_point(&"fireball")
	var fireball := FireballProjectile.new()
	fireball.velocity = _aim(from, Fireball.RANGE) * Fireball.SPEED
	fireball.damage = Fireball.DAMAGE
	fireball.splash_damage = Fireball.SPLASH_DAMAGE
	fireball.splash_radius = Fireball.SPLASH_RADIUS
	fireball.burst.connect(_on_fireball_burst)
	fireball.position = player.ground.to_local(from)  # Placed first, so its embers start there.
	player.ground.add_child(fireball)
	_target = null


## Direction from `from` to the target's middle, or straight ahead (dipping to
## the ground at `reach`) if it's gone, e.g. when attacking with the debug key.
func _aim(from: Vector3, reach: float) -> Vector3:
	var aim := from + Vector3(0, -0.9, -reach)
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


## Is an enemy (relative position, flat) close enough ahead for a ranged skill?
func _in_ranged_reach(skill: StringName, v: Vector3, enemy_radius: float) -> bool:
	var reach := 0.0
	var cone := 0.0
	match skill:
		&"multishot":
			reach = Multishot.RANGE
			cone = Multishot.CONE_DEGREES
		&"fireball":
			reach = Fireball.RANGE
			cone = Fireball.CONE_DEGREES
		_:
			return false
	var flat := Vector2(v.x, -v.z)  # y = ahead.
	if flat.length() > reach + enemy_radius:
		return false
	return absf(atan2(flat.x, flat.y)) <= deg_to_rad(cone * 0.5)


func _hit_stop() -> void:
	Engine.time_scale = HIT_STOP_SCALE
	get_tree().create_timer(HIT_STOP, true, false, true).timeout.connect(_end_hit_stop)


func _end_hit_stop() -> void:
	Engine.time_scale = 1.0
