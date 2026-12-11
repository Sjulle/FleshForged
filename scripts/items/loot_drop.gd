class_name LootDrop
extends Node3D
## An item on the ground (Jacob, 2026-12-10: drops fly out and land on the
## ground; rares get a yellow light beam, uniques an orange one, the item
## colours). It pops out of the corpse in an arc, lands with a small bounce,
## and lies there: its icon, a glow on the ground in its rarity colour, its name
## above it; rares and uniques a tall beam of light.
## Pick-up (Jacob: they lie there until the pack is killed and you move on):
## once the fight is over and the character walks on (World.is_moving_on), it
## flies into the character and goes into the backpack. No
## room: it stays, its name says "backpack full". Unpicked drops fade after
## LIFETIME seconds (or when the zone ends).
## Dropped by the player from the inventory (`dropped`, World.drop_item; Jacob:
## gear and body parts): it lies there the same way but is never picked up.

const LIFETIME := 90.0
const PICKUP_RANGE := 22.0
## Seconds it lies on the ground before it can be picked up.
const REST := 0.8
const BEAM_HEIGHT := 7.0

static var _beam_tex: Texture2D
static var _glow_tex: Texture2D

var item: ItemData
var world: World
var player: Player
## Dropped by the player: never picked up again.
var dropped := false

var _age := 0.0
var _landed := false
var _flying := false
var _full := false
var _rest := REST
var _beam: MeshInstance3D
var _glow: MeshInstance3D
var _label: Label3D
var _icon: Sprite3D


## Makes it at `from` (in its parent's space) and throws it out.
static func spawn(parent: Node3D, from: Vector3, p_item: ItemData, p_world: World, p_player: Player) -> LootDrop:
	var drop := LootDrop.new()
	drop.item = p_item
	drop.world = p_world
	drop.player = p_player
	drop.position = Vector3(from.x, 0.0, from.z)
	parent.add_child(drop)
	drop._throw()
	return drop


func _ready() -> void:
	var tint := item.get_rarity_color()
	var big := item.rarity >= ItemData.Rarity.RARE
	_glow = MeshInstance3D.new()  # The glow on the ground.
	var disc := QuadMesh.new()
	disc.size = Vector2.ONE * (2.2 if big else 1.3)
	disc.orientation = PlaneMesh.FACE_Y
	_glow.mesh = disc
	_glow.material_override = _material(_glow_texture(), Color(tint, 0.55 if big else 0.32), false)
	_glow.position.y = 0.03
	_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_glow.visible = false
	add_child(_glow)
	if big:
		_beam = MeshInstance3D.new()  # The light beam (rare yellow, unique orange).
		var quad := QuadMesh.new()
		quad.size = Vector2(1.1, BEAM_HEIGHT)
		quad.center_offset = Vector3(0, BEAM_HEIGHT * 0.5, 0)
		_beam.mesh = quad
		var mat := _material(_beam_texture(), Color(tint.lightened(0.2), 1.0), false)
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
		_beam.material_override = mat
		_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_beam.scale = Vector3(1, 0.001, 1)
		_beam.visible = false
		add_child(_beam)
		var core := MeshInstance3D.new()  # A hot thin core inside it.
		var thin := QuadMesh.new()
		thin.size = Vector2(0.35, BEAM_HEIGHT * 0.8)
		thin.center_offset = Vector3(0, BEAM_HEIGHT * 0.4, 0)
		core.mesh = thin
		var core_mat := _material(_beam_texture(), Color(tint.lerp(Color.WHITE, 0.6), 0.8), false)
		core_mat.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
		core.material_override = core_mat
		core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_beam.add_child(core)
	_icon = Sprite3D.new()
	_icon.texture = InventoryView.icon(item.icon)
	_icon.pixel_size = 1.0 / 160.0
	_icon.no_depth_test = true
	_icon.render_priority = 1
	_icon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_icon.shaded = false
	_icon.modulate = item.color.lerp(tint, 0.25)
	_icon.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_icon.position.y = 0.55
	add_child(_icon)
	_label = Label3D.new()
	_label.text = item.display_name
	_label.font = UiFonts.header()
	_label.font_size = 64
	_label.pixel_size = 0.0075
	_label.outline_size = 18
	_label.outline_modulate = Color(0.02, 0.01, 0.0, 0.9)
	_label.modulate = tint
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.render_priority = 2
	_label.position.y = 1.25
	_label.visible = false
	add_child(_label)


func _process(delta: float) -> void:
	_age += delta
	if not _landed or _flying:
		return
	var t := Time.get_ticks_msec() * 0.001
	if _beam != null:
		(_beam.material_override as StandardMaterial3D).albedo_color.a = 0.9 + 0.1 * sin(t * 2.4 + position.x)
	_icon.position.y = 0.55 + 0.04 * sin(t * 2.0 + position.z)
	if _age > LIFETIME:  # Never picked up: it fades away.
		_flying = true
		var fade := create_tween()
		fade.tween_property(self, "scale", Vector3(1, 0.01, 1), 0.6)
		fade.tween_callback(queue_free)
		return
	if dropped:
		return
	_rest -= delta
	if _rest > 0.0 or world == null or player == null or player.dead or not world.is_moving_on():
		return
	if global_position.distance_to(player.global_position) > PICKUP_RANGE:
		return
	if player.inventory.find_free(item).x < 0:
		if not _full:
			_full = true
			_label.text = item.display_name + " (full)"
		_rest = 1.0
		return
	_fly_in()


## Out of the corpse: an arc to a spot near it, a bounce on landing, then the
## glow, the name and (rare / unique) the beam rising out of it.
func _throw() -> void:
	var start := position + Vector3(0, 0.6, 0)
	var dir := Vector2.from_angle(randf() * TAU) * randf_range(0.8, 1.7)
	var end := position + Vector3(dir.x, 0, dir.y)
	var height := randf_range(1.2, 1.8)
	position = start
	var arc := func(k: float) -> void:
		var p := start.lerp(end, k)
		p.y += height * 4.0 * k * (1.0 - k) * (1.0 - 0.3 * k)
		position = p
	var tween := create_tween()
	tween.tween_method(arc, 0.0, 1.0, 0.55).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(_land)
	tween.tween_property(_icon, "scale", Vector3(1.25, 0.7, 1), 0.06)
	tween.tween_property(_icon, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _land() -> void:
	_landed = true
	_glow.visible = true
	_label.visible = true
	Sfx.play(&"arrow_hit", global_position, -8.0)
	if _beam != null:
		_beam.visible = true
		create_tween().tween_property(_beam, "scale", Vector3.ONE, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		Sfx.play(&"ui_confirm")


## Into the character: up and over along a curve, shrinking; then into the backpack.
func _fly_in() -> void:
	_flying = true
	_label.visible = false
	_glow.visible = false
	if _beam != null:
		_beam.visible = false
	var start := global_position + Vector3(0, 0.4, 0)
	var rise := start + Vector3(0, 1.4, 0)
	var fly := func(k: float) -> void:
		if not is_instance_valid(player):
			return
		var end := player.global_position + Vector3(0, 1.0, 0)
		global_position = start.lerp(rise, k).lerp(rise.lerp(end, k), k)
		_icon.position.y = 0.0
		scale = Vector3.ONE * (1.0 - 0.6 * k)
	var tween := create_tween()
	tween.tween_method(fly, 0.0, 1.0, 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tween.tween_callback(func() -> void:
		if is_instance_valid(player) and player.inventory.add(item):
			Sfx.play(&"ui_press")
			queue_free()
		else:  # Filled up on the way: back on the ground.
			_flying = false
			_full = true
			scale = Vector3.ONE
			_label.visible = true
			_glow.visible = true
			if _beam != null:
				_beam.visible = true)


static func _material(tex: Texture2D, color: Color, billboard: bool) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.albedo_texture = tex
	mat.albedo_color = color
	if billboard:
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	return mat


## A white beam: bright at the bottom fading up, soft at the sides, a hot core.
static func _beam_texture() -> Texture2D:
	if _beam_tex == null:
		var img := Image.create(32, 128, false, Image.FORMAT_RGBA8)
		for y in 128:
			var up := float(y) / 127.0  # 0 top, 1 bottom.
			var v := 0.3 + 0.7 * pow(up, 1.3)
			for x in 32:
				var side := absf((x + 0.5) / 16.0 - 1.0)
				var a := v * (pow(1.0 - side, 1.5) * 0.8 + pow(maxf(0.0, 1.0 - side * 2.5), 1.5) * 1.0)
				img.set_pixel(x, y, Color(1, 1, 1, clampf(a, 0.0, 1.0)))
		_beam_tex = ImageTexture.create_from_image(img)
	return _beam_tex


## A soft white disc.
static func _glow_texture() -> Texture2D:
	if _glow_tex == null:
		var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
		for y in 64:
			for x in 64:
				var d := Vector2(x - 31.5, y - 31.5).length() / 32.0
				img.set_pixel(x, y, Color(1, 1, 1, clampf(pow(maxf(0.0, 1.0 - d), 2.0), 0.0, 1.0)))
		_glow_tex = ImageTexture.create_from_image(img)
	return _glow_tex
