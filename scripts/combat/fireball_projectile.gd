class_name FireballProjectile
extends Node3D
## A fireball in flight. Lives in World's scenery (so it lines up with the
## enemies while the ground slides), flies straight at `velocity`, and bursts
## on the first enemy its path crosses (flat, edge to edge), on the ground, or
## at the end of its flight. The burst hurts the enemy it hit (`damage`) and
## every other enemy within `splash_radius` (`splash_damage`).
## Set everything before adding it to the tree.
## Look (Jacob: magic comes from tech; geometric, panes like coloured glass, a
## trail; fire with cyan edges; it must read as fire first; Jacob's sketch): a
## churning flame and a white-hot core inside one cracked ball of hot glass
## panes (TechFX), and a comet tail of glass pieces in an outline, each in a
## fiery glow with small flames (GlassTail); the burst shatters it into a small
## burst of the same pieces, the hex ring marking the splash area
## (TechFX.spawn_plasma_burst).

## Emitted once, when it bursts: how many enemies it hurt, and if a Brute was
## among them.
signal burst(hits: int, heavy: bool)

## Metres flown before it bursts on its own.
const MAX_FLIGHT := 13.0
## Its own size, for hitting (metres).
const RADIUS := 0.2
## The flame inside the glass, as a scale of FX.fireball_texture (0.56 m): about 0.3 m, inside the outer panes.
const FLAME_SCALE := 0.52
## The fire trail (Trail3D, Godot 4.8): seconds it lasts behind the ball
## (at 12 m/s about 3.5 m), and its width at the ball (m).
const TRAIL_TIME := 0.3
const TRAIL_WIDTH := 0.42

var velocity: Vector3 = Vector3.FORWARD
var damage: float = 20.0
var splash_damage: float = 10.0
var splash_radius: float = 1.2
## Its tree's numbers and big nodes (FireballTree.numbers): flags such as
## "pierce", "split", "chain"; "burn" scales burning damage. Empty: none.
var mods: Dictionary = {}
## 0 for a thrown fireball; 1+ for one a burst threw (Split, Chain): those
## don't split again, and Chain stops after 3.
var generation: int = 0
## Metres it may fly before bursting on its own.
var max_flight: float = MAX_FLIGHT

var _flown: float = 0.0
var _time: float = 0.0
var _done: bool = false
var _core: MeshInstance3D
var _halo: MeshInstance3D
var _shell: MeshInstance3D
var _tail: GlassTail
var _trail: Trail3D
var _light: LightSource
var _flame: Sprite3D
var _pierced: Array = []  # Enemies it burned through (Pierce).
var _scorched: Array = []  # Enemies its tail scorched (Heat Trail).


func _ready() -> void:
	if mods.get("overcharge", false):
		scale = Vector3.ONE * 1.5  # Overcharge: a bigger ball.
	elif generation > 0:
		scale = Vector3.ONE * 0.75  # Thrown by a burst: smaller.
	# The white-hot core and a warm halo round it (glows, billboards).
	_halo = _glow(0.8, Color(1.0, 0.55, 0.2, 0.45))  # Soft: the cyan edges must read over it.
	_core = _glow(0.24, Color(1.0, 0.95, 0.85, 1.0), FX.soft_dot_texture())  # White, not the orange glow.
	_core.material_override.render_priority = 2
	# Fire first (Jacob: make clear it is a fire skill): a churning flame inside
	# the glass, spilling out between the panes.
	_flame = Sprite3D.new()
	_flame.texture = FX.fireball_texture()
	_flame.pixel_size = FX.FIRE_PIXEL
	_flame.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_flame.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	_flame.render_priority = 1
	_flame.scale = Vector3.ONE * FLAME_SCALE
	add_child(_flame)
	# One ball of hot glass, cracked into panes (Jacob's sketch), slowly turning.
	_shell = MeshInstance3D.new()
	_shell.mesh = TechFX.facet_mesh(0.2, 0.07, 3)
	_shell.material_override = TechFX.glass_material(0.55)
	add_child(_shell)
	# Under the glass: a fire trail that lingers along the path it flew.
	_trail = _fire_trail()
	add_child(_trail)
	# The tail: glass pieces in a comet outline, each in a fiery glow (GlassTail).
	_tail = GlassTail.new()
	_tail.direction = velocity
	add_child(_tail)
	# It lights the ground as it flies (LightSource, flickering like a flame).
	_light = LightSource.new()
	_light.radius = 4.5
	_light.color = Color(1.0, 0.55, 0.2)
	_light.flicker = 1.0
	add_child(_light)


func _process(delta: float) -> void:
	_time += delta
	if _done:
		return
	# The core throbs; the ball turns.
	var throb := 1.0 + 0.08 * sin(_time * 41.0) + 0.04 * sin(_time * 97.0)
	_core.scale = Vector3.ONE * throb
	_halo.scale = Vector3.ONE * (0.9 + 0.12 * sin(_time * 29.0))
	# The flame churns: turns, and licks bigger and smaller like a fire.
	_flame.rotation.z = _time * 5.0
	_flame.scale = Vector3.ONE * FLAME_SCALE * (1.0 + 0.1 * sin(_time * 23.0) + 0.06 * sin(_time * 61.0))
	_shell.rotation = Vector3(_time * 1.4, _time * 1.9, 0.0)

	var from := position
	position += velocity * delta
	_flown += velocity.length() * delta
	_tail.grow(_flown)
	for node in get_tree().get_nodes_in_group("enemies"):
		var enemy := node as Enemy
		if enemy.hp <= 0.0 or enemy.get_parent() != get_parent() or enemy in _pierced:
			continue
		var gap := Arrow.flat_distance(enemy.position, from, position)
		if mods.get("heat_trail", false) and gap <= enemy.radius + 0.6 and not enemy in _scorched:
			_scorched.append(enemy)  # Heat Trail: the tail scorches what it passes.
			enemy.take_hit(damage * 0.15 * float(mods.get("burn", 1.0)), _flat_dir(), true)
		if gap <= enemy.radius + RADIUS * scale.x:
			if mods.get("pierce", false) and _pierced.is_empty():
				_pierce(enemy)
				continue
			_burst(enemy)
			return
	if position.y <= RADIUS or _flown > max_flight:
		_burst(null)


## Hurts the enemy it hit and everyone close to the burst, plays the explosion,
## then lingers (hidden) until its trail is gone. The tree's big nodes add to
## it: Implosion pulls enemies in first, Afterburn sets the hurt burning,
## Fragmentation flings glass pieces, Burning Ground leaves the scorch hurting,
## Split throws 2 smaller fireballs on, Chain throws one per kill.
func _burst(direct: Enemy) -> void:
	_done = true
	var at := Vector3(position.x, maxf(position.y, 0.3), position.z)
	var burn: float = mods.get("burn", 1.0)
	var reach := splash_radius
	if mods.get("implosion", false):
		reach = splash_radius * 2.0  # Pulled in before the burst: they're in it.
	var hits := 0
	var heavy := false
	var hurt: Array = []
	var killed: Array = []
	for node in get_tree().get_nodes_in_group("enemies"):
		var enemy := node as Enemy
		if enemy.hp <= 0.0 or enemy.get_parent() != get_parent():
			continue
		var flat := Vector3(enemy.position.x - at.x, 0, enemy.position.z - at.z)
		var amount := 0.0
		if enemy == direct:
			amount = damage
		elif flat.length() <= reach + enemy.radius:
			amount = splash_damage
		if amount <= 0.0:
			continue
		if mods.get("implosion", false) and flat.length() > splash_radius * 0.4:
			enemy.pull(get_parent().to_global(at), splash_radius * 0.4 + enemy.radius, 0.12)
		hits += 1
		heavy = heavy or enemy.kind == Enemy.Kind.BRUTE
		hurt.append(enemy)
		var push := flat.normalized() if flat.length() > 0.01 else _flat_dir()
		enemy.take_hit(amount, push, true)
		if enemy.hp <= 0.0:
			killed.append(enemy)
		elif mods.get("afterburn", false):
			enemy.ignite(amount * 0.5 * burn / 3.0, 3.0)
	if mods.get("fragmentation", false):
		_fragments(at)
	var parent := get_parent() as Node3D
	TechFX.spawn_plasma_burst(parent, parent.to_global(at), splash_radius)
	Sfx.play(&"fire_burst", parent.to_global(at))
	LightSource.flash(parent, at, 8.0, Color(1.0, 0.62, 0.25), 0.45)  # The burst lights everything round it.
	if mods.get("burning_ground", false):
		_burning_ground(parent, at, splash_radius, damage * 0.1 * burn)
	if mods.get("split", false) and generation == 0:
		for side in [-1.0, 1.0]:
			var dir := _flat_dir().rotated(Vector3.UP, deg_to_rad(35.0) * side)
			_spawn_child(at, dir, 0.5, 5.0)
	if mods.get("chain", false) and generation < 3:
		for dead in killed:
			var next := _nearest_enemy((dead as Enemy).position, hurt, 8.0)
			if next != null:
				var from := Vector3(dead.position.x, 0.8, dead.position.z)
				var aim := next.position + Vector3(0, next.radius, 0)
				_spawn_child(from, (aim - from).normalized(), 1.0, 9.0)
	_light.queue_free()
	burst.emit(hits, heavy)
	for part in [_core, _halo, _flame, _shell]:
		part.visible = false
	_tail.stop()
	_trail.emitting = false  # The last stretch hangs in the air and fades.
	get_tree().create_timer(maxf(0.6, TRAIL_TIME + 0.1)).timeout.connect(queue_free)


## Pierce: burns through `enemy` (the full hit) and flies on.
func _pierce(enemy: Enemy) -> void:
	_pierced.append(enemy)
	enemy.take_hit(damage, _flat_dir(), true)
	if mods.get("afterburn", false) and enemy.hp > 0.0:
		enemy.ignite(damage * 0.5 * float(mods.get("burn", 1.0)) / 3.0, 3.0)
	FX._burst(get_parent() as Node3D, global_position, FX.fire_bit_mesh(), 10, 0.35, 1.0, 3.0, Vector3(0, 2.0, 0), FX.fire_ramp())


## Fragmentation: 4 glass pieces, each hitting a random enemy near the burst
## for a quarter of the damage.
func _fragments(at: Vector3) -> void:
	var near: Array = []
	for node in get_tree().get_nodes_in_group("enemies"):
		var enemy := node as Enemy
		if enemy.hp > 0.0 and enemy.get_parent() == get_parent() \
				and Vector2(enemy.position.x - at.x, enemy.position.z - at.z).length() <= splash_radius * 2.2:
			near.append(enemy)
	for i in 4:
		if near.is_empty():
			return
		var enemy := near[randi() % near.size()] as Enemy
		enemy.take_hit(damage * 0.25, (enemy.position - at).normalized(), true)
		if enemy.hp <= 0.0:
			near.erase(enemy)


## Burning Ground: for 2 s, every half second, enemies within `radius` of
## `at` (parent space) take `per_tick` fire damage. Runs on the parent (the
## fireball itself is gone by then).
static func _burning_ground(parent: Node3D, at: Vector3, radius: float, per_tick: float) -> void:
	var tween := parent.create_tween().set_loops(4)
	tween.tween_interval(0.5)
	tween.tween_callback(func() -> void:
		for node in parent.get_tree().get_nodes_in_group("enemies"):
			var enemy := node as Enemy
			if enemy.hp > 0.0 and enemy.get_parent() == parent \
					and Vector2(enemy.position.x - at.x, enemy.position.z - at.z).length() <= radius + enemy.radius:
				enemy.take_hit(per_tick, Vector3.ZERO, true))


## A smaller fireball thrown by this burst (Split, Chain): from `from`
## (parent space) along `dir`, `power` of the damage, flying up to `flight` m.
func _spawn_child(from: Vector3, dir: Vector3, power: float, flight: float) -> void:
	var child := FireballProjectile.new()
	child.velocity = dir * velocity.length()
	child.damage = damage * power
	child.splash_damage = splash_damage * power
	child.splash_radius = splash_radius * (0.7 if power < 1.0 else 1.0)
	child.mods = mods.duplicate()
	child.mods["overcharge"] = false
	child.generation = generation + 1
	child.max_flight = flight
	child.position = from
	for connection in burst.get_connections():
		child.burst.connect(connection.callable)
	get_parent().add_child(child)


## The nearest living enemy to `from` (parent space) within `reach` m, not in `skip`.
func _nearest_enemy(from: Vector3, skip: Array, reach: float) -> Enemy:
	var best: Enemy = null
	var best_d := reach
	for node in get_tree().get_nodes_in_group("enemies"):
		var enemy := node as Enemy
		if enemy.hp <= 0.0 or enemy.get_parent() != get_parent() or enemy in skip:
			continue
		var d := Vector2(enemy.position.x - from.x, enemy.position.z - from.z).length()
		if d < best_d:
			best_d = d
			best = enemy
	return best


## Its flight direction on the ground.
func _flat_dir() -> Vector3:
	var flat := Vector3(velocity.x, 0, velocity.z)
	return flat.normalized() if flat.length() > 0.01 else Vector3.FORWARD


## A soft glowing billboard `size` m across, tinted `color`.
func _glow(size: float, color: Color, texture: Texture2D = null) -> MeshInstance3D:
	var glow := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	glow.mesh = quad
	var m := FX.glow_material(true)
	m.albedo_color = color
	if texture != null:
		m.albedo_texture = texture
	glow.material_override = m
	add_child(glow)
	return glow



static var _trail_material: ShaderMaterial
static var _trail_gradient: Gradient
static var _trail_curve: Curve


## The fire trail (Trail3D): white-hot at the ball, orange, deep red, dark at
## the end, thinning to a point; flames and cyan edges from shaders/fire_trail.
## Thinner for the small fireballs a burst throws (Split, Chain).
func _fire_trail() -> Trail3D:
	if _trail_material == null:
		_trail_material = ShaderMaterial.new()
		_trail_material.shader = preload("res://shaders/fire_trail.gdshader")
		_trail_gradient = Gradient.new()
		_trail_gradient.offsets = PackedFloat32Array([0.0, 0.15, 0.5, 0.85, 1.0])
		_trail_gradient.colors = PackedColorArray([Color(1.0, 0.95, 0.8, 1.0), Color(1.0, 0.6, 0.18, 1.0),
				Color(0.75, 0.16, 0.04, 0.8), Color(0.25, 0.04, 0.02, 0.4), Color(0.1, 0.02, 0.01, 0.0)])
		_trail_curve = Curve.new()
		_trail_curve.add_point(Vector2(0.0, 1.0))
		_trail_curve.add_point(Vector2(0.4, 0.75))
		_trail_curve.add_point(Vector2(1.0, 0.1))
	var trail := Trail3D.new()
	trail.limit_mode = Trail3D.LIMIT_MODE_LIFETIME
	trail.lifetime = TRAIL_TIME
	trail.width = TRAIL_WIDTH * (0.65 if generation > 0 else 1.0)
	trail.width_curve = _trail_curve
	trail.color_gradient = _trail_gradient
	trail.mesh_alignment = LineBase3D.MESH_ALIGNMENT_BILLBOARD
	trail.material_mode = LineBase3D.MATERIAL_MODE_CUSTOM
	trail.material = _trail_material
	trail.tiling_mode = LineBase3D.TILING_MODE_STRETCH
	trail.min_section_length = 0.1
	trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return trail
