class_name Enemy
extends Node3D
## A test enemy: a 3D body (EnemyBody: built and moved in code, lit by the real
## lights; was a pixel sprite), a blob shadow, a health bar shown once hurt, a
## white flash, a flinch and knockback when hit, and a gory death.
## It waits where it was placed until the character (`target`) comes within
## `aggro_range`; then it and its whole pack charge in and crowd round it,
## pushing each other apart (Jacob: monsters swarm the character from the
## sides). Call `setup()` before adding it to the tree.

signal died(enemy: Enemy)

enum Kind { CRAWLER, BRUTE }

## speed in m/s (the character walks 2.5), aggro = how close it notices the character.
## Attacks (Jacob: mobs hurt you; placeholders): `damage` a hit, `windup` seconds
## it rears back first (a miss if the character got away), `cooldown` between hits.
const STATS := {
	Kind.CRAWLER: {"hp": 15.0, "radius": 0.5, "bob_speed": 3.0, "bob": 0.05, "speed": 3.2, "aggro": 9.0,
			"damage": 4.0, "windup": 0.35, "cooldown": 1.1},
	Kind.BRUTE: {"hp": 45.0, "radius": 0.75, "bob_speed": 0.8, "bob": 0.04, "speed": 1.9, "aggro": 8.0,
			"damage": 12.0, "windup": 0.6, "cooldown": 2.0},
}
## The character's rough radius on the ground (they stop this far plus their own).
const TARGET_RADIUS := 0.35
const FLASH_TIME := 0.08
const BAR_WIDTH := 0.8

var kind: Kind = Kind.CRAWLER
var max_hp: float = 15.0
## Damage per strike (STATS damage x the area level scale).
var hit_damage: float = 4.0
## Its level (the area level; evasion is rolled against it).
var level: int = 1
var hp: float = 15.0
## Rough size on the ground, for hit tests and blocking.
var radius: float = 0.5
var speed: float = 3.2
var aggro_range: float = 9.0
## Who it goes for (the character; set by World).
var target: Node3D
## Charging the target.
var aggro: bool = false
## Its pack-mates (one shared Array): when one notices the character, all do.
var pack: Array = []

var _body: Node3D  # Moved by knockback; the body and bar ride on it.
var _shape: EnemyBody
var _bar_root: Node3D
var _bar_fill: MeshInstance3D
var _time: float = randf() * 10.0
var _flash_left: float = 0.0
## Damage numbers shown close together stack up instead of overlapping.
var _last_number_time: float = -10.0
var _number_stack: int = 0
## Attacking: seconds to the next attack, and the wind-up under way (-1 = none).
var _attack_wait: float = 0.5
var _windup: float = -1.0
## Burning (Fireball's tree): fire damage per second, seconds left, time to the next tick.
var _burn_dps: float = 0.0
var _burn_left: float = 0.0
var _burn_tick: float = 0.0
var _bleed_dps: float = 0.0
var _bleed_left: float = 0.0
var _bleed_tick: float = 0.0
var _slow_factor: float = 1.0
var _slow_left: float = 0.0
## Frozen (Frost Bloom): seconds left; no moving, no attacking, an icy look.
var _frozen_left: float = 0.0


func setup(p_kind: Kind, area: int = 1) -> void:
	kind = p_kind
	max_hp = STATS[kind].hp * Progression.monster_life(area)
	hp = max_hp
	radius = STATS[kind].radius
	speed = STATS[kind].speed
	level = area
	hit_damage = STATS[kind].damage * Progression.monster_damage(area)
	aggro_range = STATS[kind].aggro


func _ready() -> void:
	add_to_group("enemies")
	_body = Node3D.new()
	add_child(_body)

	_shape = EnemyBody.new()
	_body.add_child(_shape)
	_shape.build(kind)

	var plane := PlaneMesh.new()
	plane.size = Vector2(radius * 2.4, radius * 1.4)
	var shadow := MeshInstance3D.new()
	shadow.mesh = plane
	shadow.material_override = FX.blob_shadow_material()
	shadow.position.y = 0.02
	add_child(shadow)

	# Above the head (the body leans back toward the camera by EnemyBody.LEAN).
	_make_health_bar(Vector3(0, _shape.height + 0.25, _shape.height * sin(EnemyBody.LEAN)))


func _process(delta: float) -> void:
	_time += delta
	if _frozen_left > 0.0:  # Frozen stiff: no chasing, no striking, no moving.
		_frozen_left -= delta
		if _frozen_left <= 0.0:
			thaw()
	else:
		var moving := _chase(delta)
		_attack(delta)
		var face := Vector3.ZERO
		if is_instance_valid(target) and (aggro or moving):
			face = target.global_position - global_position
			face.y = 0.0
		_shape.animate(delta, moving, face)
	_burn(delta)
	_bleed(delta)
	_slow_left -= delta
	if _flash_left > 0.0:
		_flash_left -= delta
		if _flash_left <= 0.0:
			_shape.flash(false)


## Sets it burning: `dps` fire damage a second for `seconds` (a stronger or
## longer burn replaces a weaker one; they don't stack).
func ignite(dps: float, seconds: float) -> void:
	if hp <= 0.0:
		return
	if dps * seconds >= _burn_dps * _burn_left:
		_burn_dps = dps
		_burn_left = seconds
		_burn_tick = minf(_burn_tick, 0.5) if _burn_tick > 0.0 else 0.5


func _burn(delta: float) -> void:
	if _burn_left <= 0.0 or hp <= 0.0:
		return
	_burn_left -= delta
	_burn_tick -= delta
	if _burn_tick <= 0.0:
		_burn_tick = 0.5
		take_hit(_burn_dps * 0.5, Vector3.ZERO, true)
		FX._burst(get_parent() as Node3D, global_position + Vector3(0, radius, 0), FX.fire_bit_mesh(), 5, 0.4, 0.3, 1.2, Vector3(0, 2.5, 0), FX.fire_ramp())  # Flames lick off it.


## Sets it bleeding (Multishot's Barbed): `dps` damage a second for `seconds`;
## like burning, the stronger bleed wins.
func bleed(dps: float, seconds: float) -> void:
	if hp <= 0.0:
		return
	if dps * seconds >= _bleed_dps * _bleed_left:
		_bleed_dps = dps
		_bleed_left = seconds
		_bleed_tick = minf(_bleed_tick, 0.5) if _bleed_tick > 0.0 else 0.5


func _bleed(delta: float) -> void:
	if _bleed_left <= 0.0 or hp <= 0.0:
		return
	_bleed_left -= delta
	_bleed_tick -= delta
	if _bleed_tick <= 0.0:
		_bleed_tick = 0.5
		take_hit(_bleed_dps * 0.5, Vector3.ZERO, false, true)
		FX.spawn_gore(get_parent() as Node3D, global_position + Vector3(0, radius, 0), 0.2)


## Slowed to `factor` of its speed for `seconds` (Multishot's Pinning).
func slow(factor: float, seconds: float) -> void:
	_slow_factor = minf(factor, _slow_factor) if _slow_left > 0.0 else factor
	_slow_left = maxf(_slow_left, seconds)


## Frozen for `seconds` (Frost Bloom): it stops where it is, a wind-up is cut
## off, and it turns icy. A longer freeze replaces a shorter one.
func freeze(seconds: float) -> void:
	if hp <= 0.0:
		return
	_frozen_left = maxf(_frozen_left, seconds)
	_windup = -1.0
	_shape.ice(true)


func is_frozen() -> bool:
	return _frozen_left > 0.0 and hp > 0.0


## The ice is gone (it ran out, or Absolute Zero shattered it).
func thaw() -> void:
	_frozen_left = 0.0
	_shape.ice(false)


## Pulled toward `point` (world, flat) until `gap` m from it, over `seconds`
## (Fireball's Implosion).
func pull(point: Vector3, gap: float, seconds: float) -> void:
	if hp <= 0.0:
		return
	var to := point - global_position
	to.y = 0.0
	if to.length() <= gap:
		return
	var goal := global_position + to - to.normalized() * gap
	create_tween().tween_property(self, "global_position", goal, seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


## Notices the character: it and its pack charge.
func alert() -> void:
	if aggro:
		return
	aggro = true
	Sfx.play(&"chitter" if kind == Kind.CRAWLER else &"growl", global_position + Vector3(0, 0.6, 0))
	for mate in pack:
		if is_instance_valid(mate):
			(mate as Enemy).alert()


## Runs at the target until touching it, kept apart from other monsters.
## Returns whether it moved noticeably.
func _chase(delta: float) -> bool:
	if hp <= 0.0 or not is_instance_valid(target):
		return false
	var to := target.global_position - global_position
	to.y = 0.0
	var d := to.length()
	if not aggro:
		if d < aggro_range:
			alert()
		else:
			return false
	var vel := Vector3.ZERO
	if d - radius - TARGET_RADIUS > 0.12:
		vel = to / d * speed * (_slow_factor if _slow_left > 0.0 else 1.0)
	for node in get_tree().get_nodes_in_group("enemies"):
		var other := node as Enemy
		if other == self:
			continue
		var away := global_position - other.global_position
		away.y = 0.0
		var od := away.length()
		var room := (radius + other.radius) * 0.9
		if od < room and od > 0.001:
			vel += away / od * (room - od) * 8.0
	position += vel * delta
	return vel.length() > 0.4


## In reach of the character: rears back (the wind-up, a sound), then lunges
## and hits if the character is still in reach. Not while it is dying or the
## character is down.
func _attack(delta: float) -> void:
	var player := target as Player
	if hp <= 0.0 or player == null or player.dead or not aggro:
		if _windup >= 0.0 and hp > 0.0:  # A cut-off wind-up: settle back.
			var settle := create_tween()
			settle.tween_property(_body, "position", Vector3.ZERO, 0.2)
			settle.parallel().tween_property(_body, "scale", Vector3.ONE, 0.2)
		_windup = -1.0
		return
	var to := player.global_position - global_position
	to.y = 0.0
	var gap := to.length() - radius - TARGET_RADIUS
	var s: Dictionary = STATS[kind]
	if _windup >= 0.0:
		_windup += delta
		if _windup >= s.windup:
			_windup = -1.0
			_attack_wait = s.cooldown * randf_range(0.9, 1.15)
			var dir := to.normalized() if to.length() > 0.01 else Vector3.FORWARD
			var lunge := create_tween()  # The strike: a quick lunge in and back.
			lunge.tween_property(_body, "position", dir * 0.4, 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			lunge.parallel().tween_property(_body, "scale", Vector3.ONE, 0.07)
			lunge.tween_property(_body, "position", Vector3.ZERO, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
			if gap < 0.6:
				player.take_damage(hit_damage, level)
		return
	_attack_wait -= delta
	if _attack_wait <= 0.0 and gap < 0.3:
		_windup = 0.0
		Sfx.play(&"chitter" if kind == Kind.CRAWLER else &"growl", global_position + Vector3(0, 0.6, 0))
		var dir := to.normalized() if to.length() > 0.01 else Vector3.FORWARD
		var rear := create_tween()  # The wind-up: it pulls back and swells.
		rear.tween_property(_body, "position", -dir * 0.22, s.windup).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		rear.parallel().tween_property(_body, "scale", Vector3(1.08, 1.14, 1.08), s.windup)


## Takes damage. `knock_dir` (flat, normalized) is where the hit pushes it.
## `cold`: the hit was cold (pale ice-blue number, no flesh sound: the ice bursts).
## `fire`: the hit was fire (its damage number is orange). `quiet`: no hit
## sound (a bleed tick).
func take_hit(damage: float, knock_dir: Vector3, fire: bool = false, quiet: bool = false, cold: bool = false) -> void:
	if hp <= 0.0:
		return
	hp -= damage
	if not fire and not quiet and not cold:  # Fire and cold have their own burst; a bleed tick is quiet.
		Sfx.play(&"flesh_hit", global_position + Vector3(0, 0.6, 0))
	alert()  # Shot from afar: it comes for you.
	_show_damage(damage, DamageNumber.Style.KILL if hp <= 0.0 else (DamageNumber.Style.FIRE if fire else (DamageNumber.Style.COLD if cold else DamageNumber.Style.PHYSICAL)))
	if hp <= 0.0:
		_die()
		return
	_shape.flash(true)
	_shape.flinch()
	_flash_left = FLASH_TIME
	_bar_root.visible = true
	var ratio := hp / max_hp
	_bar_fill.scale.x = ratio
	_bar_fill.position.x = -(1.0 - ratio) * BAR_WIDTH * 0.5
	var tween := create_tween()
	tween.tween_property(_body, "position", knock_dir * 0.35, 0.06) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(_body, "position", Vector3.ZERO, 0.25) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)


## A damage number above the head. Hits within 0.25 s of the last one stack
## up (higher, alternating sides) so they don't cover each other.
func _show_damage(amount: float, style: DamageNumber.Style) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	_number_stack = _number_stack + 1 if now - _last_number_time < 0.25 else 0
	_last_number_time = now
	var size := 1.0 if kind == Kind.CRAWLER else 2.0
	var side := 0.0 if _number_stack == 0 else (0.3 if _number_stack % 2 == 1 else -0.3)
	var at := position + Vector3(side, 0.85 * size + 0.35 + 0.45 * mini(_number_stack, 4), 0)
	DamageNumber.spawn(get_parent() as Node3D, at, amount, style)


func _die() -> void:
	died.emit(self)
	Sfx.play(&"gore", global_position + Vector3(0, 0.5, 0))
	var parent := get_parent() as Node3D
	var size := 1.0 if kind == Kind.CRAWLER else 2.0
	FX.spawn_gore(parent, global_position + Vector3(0, 0.5 * size, 0), size)
	FX.spawn_blood_splat(parent, global_position, radius * 3.0)
	queue_free()


func _make_health_bar(at: Vector3) -> void:
	_bar_root = Node3D.new()
	_bar_root.position = at
	_bar_root.visible = false
	_body.add_child(_bar_root)
	var back := _bar_quad(Vector2(BAR_WIDTH + 0.06, 0.12), Color(0.08, 0.03, 0.03), 1)
	_bar_root.add_child(back)
	_bar_fill = _bar_quad(Vector2(BAR_WIDTH, 0.07), Color(0.85, 0.15, 0.12), 2)
	_bar_root.add_child(_bar_fill)


## A camera-facing quad drawn on top of everything (no depth test).
func _bar_quad(size: Vector2, color: Color, priority: int) -> MeshInstance3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.billboard_keep_scale = true
	material.no_depth_test = true
	material.render_priority = priority
	material.albedo_color = color
	var quad := QuadMesh.new()
	quad.size = size
	var mesh := MeshInstance3D.new()
	mesh.mesh = quad
	mesh.material_override = material
	return mesh

