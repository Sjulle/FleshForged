class_name FireballProjectile
extends Node3D
## A fireball in flight. Lives in World's scenery (so it lines up with the
## enemies while the ground slides), flies straight at `velocity` trailing
## embers, and bursts on the first enemy its path crosses (flat, edge to edge),
## on the ground, or at the end of its flight. The burst hurts the enemy it hit
## (`damage`) and every other enemy within `splash_radius` (`splash_damage`).
## Set everything before adding it to the tree.

## Emitted once, when it bursts: how many enemies it hurt, and if a Brute was
## among them.
signal burst(hits: int, heavy: bool)

## Metres flown before it bursts on its own.
const MAX_FLIGHT := 13.0
## How wide the flying fireball looks (metres per art pixel of the 16 px art).
const PIXEL_SIZE := 0.035
## Its own size, for hitting (metres).
const RADIUS := 0.2

var velocity: Vector3 = Vector3.FORWARD
var damage: float = 20.0
var splash_damage: float = 10.0
var splash_radius: float = 1.2

var _flown: float = 0.0
var _time: float = 0.0
var _done: bool = false
var _sprite: Sprite3D
var _halo: MeshInstance3D
var _embers: CPUParticles3D


func _ready() -> void:
	_sprite = Sprite3D.new()
	_sprite.texture = FX.fireball_texture()
	_sprite.pixel_size = PIXEL_SIZE
	_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	# Blended (not alpha cut), so it is drawn after the glow (see FX.glow_material).
	_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	_sprite.render_priority = 1
	add_child(_sprite)
	_halo = MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(1.3, 1.3)
	_halo.mesh = quad
	_halo.material_override = FX.glow_material(true)
	add_child(_halo)

	# Embers: left behind in the world as it flies (not carried along).
	_embers = CPUParticles3D.new()
	_embers.mesh = FX.fire_bit_mesh()
	_embers.amount = 28
	_embers.lifetime = 0.4
	_embers.local_coords = false
	_embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_embers.emission_sphere_radius = 0.15
	_embers.direction = Vector3.UP
	_embers.spread = 60.0
	_embers.initial_velocity_min = 0.3
	_embers.initial_velocity_max = 1.2
	_embers.gravity = Vector3(0, 1.5, 0)  # Embers rise.
	_embers.scale_amount_min = 0.4
	_embers.scale_amount_max = 0.9
	_embers.color_ramp = FX.fire_ramp()
	add_child(_embers)


func _process(delta: float) -> void:
	_time += delta
	if _done:
		return
	# Flicker: a quick wobble in size and a little spin.
	var flicker := 1.0 + 0.1 * sin(_time * 41.0) + 0.05 * sin(_time * 97.0)
	_sprite.scale = Vector3.ONE * flicker
	_sprite.rotation.z = 0.3 * sin(_time * 19.0)
	_halo.scale = Vector3.ONE * (0.9 + 0.15 * sin(_time * 29.0))

	var from := position
	position += velocity * delta
	_flown += velocity.length() * delta
	for node in get_tree().get_nodes_in_group("enemies"):
		var enemy := node as Enemy
		if enemy.hp <= 0.0 or enemy.get_parent() != get_parent():
			continue
		if Arrow.flat_distance(enemy.position, from, position) <= enemy.radius + RADIUS:
			_burst(enemy)
			return
	if position.y <= RADIUS or _flown > MAX_FLIGHT:
		_burst(null)


## Hurts the enemy it hit and everyone close to the burst, plays the explosion,
## then lingers (hidden) until the last embers are gone.
func _burst(direct: Enemy) -> void:
	_done = true
	var at := Vector3(position.x, maxf(position.y, 0.3), position.z)
	var hits := 0
	var heavy := false
	for node in get_tree().get_nodes_in_group("enemies"):
		var enemy := node as Enemy
		if enemy.hp <= 0.0 or enemy.get_parent() != get_parent():
			continue
		var flat := Vector3(enemy.position.x - at.x, 0, enemy.position.z - at.z)
		var amount := 0.0
		if enemy == direct:
			amount = damage
		elif flat.length() <= splash_radius + enemy.radius:
			amount = splash_damage
		if amount <= 0.0:
			continue
		hits += 1
		heavy = heavy or enemy.kind == Enemy.Kind.BRUTE
		var push := flat.normalized() if flat.length() > 0.01 else Vector3(velocity.x, 0, velocity.z).normalized()
		enemy.take_hit(amount, push)
	var parent := get_parent() as Node3D
	FX.spawn_explosion(parent, parent.to_global(at), splash_radius)
	burst.emit(hits, heavy)
	_sprite.visible = false
	_halo.visible = false
	_embers.emitting = false
	get_tree().create_timer(_embers.lifetime + 0.1).timeout.connect(queue_free)
