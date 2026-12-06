class_name Enemy
extends Node3D
## A test enemy: a billboard sprite with an idle bob, a blob shadow, a health bar
## shown once hurt, a white flash and knockback when hit, and a gory death.
## It doesn't walk: it stands on the ground and the World slides it toward the
## camera with everything else. Call `setup()` before adding it to the tree.

signal died(enemy: Enemy)

enum Kind { CRAWLER, BRUTE }

## Same art scale as the character (0.01 m per screen pixel x 4).
const PIXEL_SIZE := 0.04
const STATS := {
	Kind.CRAWLER: {"hp": 15.0, "radius": 0.5, "bob_speed": 3.0, "bob": 0.05},
	Kind.BRUTE: {"hp": 45.0, "radius": 0.75, "bob_speed": 0.8, "bob": 0.04},
}
const FLASH_TIME := 0.08
const BAR_WIDTH := 0.8

static var _textures: Dictionary = {}  # Kind -> [normal, white]

var kind: Kind = Kind.CRAWLER
var max_hp: float = 15.0
var hp: float = 15.0
## Rough size on the ground, for hit tests and blocking.
var radius: float = 0.5

var _body: Node3D  # Moved by knockback; the sprite and bar ride on it.
var _sprite: Sprite3D
var _bar_root: Node3D
var _bar_fill: MeshInstance3D
var _time: float = randf() * 10.0
var _flash_left: float = 0.0


func setup(p_kind: Kind) -> void:
	kind = p_kind
	max_hp = STATS[kind].hp
	hp = max_hp
	radius = STATS[kind].radius


func _ready() -> void:
	add_to_group("enemies")
	var textures := _get_textures(kind)
	_body = Node3D.new()
	add_child(_body)

	_sprite = Sprite3D.new()
	_sprite.texture = textures[0]
	_sprite.pixel_size = PIXEL_SIZE
	_sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
	_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_sprite.offset = Vector2(0, (textures[0] as Texture2D).get_height() * 0.5)  # Pivot at the feet.
	_body.add_child(_sprite)

	var plane := PlaneMesh.new()
	plane.size = Vector2(radius * 2.4, radius * 1.4)
	var shadow := MeshInstance3D.new()
	shadow.mesh = plane
	shadow.material_override = FX.blob_shadow_material()
	shadow.position.y = 0.02
	add_child(shadow)

	# The billboard leans back toward the camera (45°), so its top sits up and back.
	var top: float = (textures[0] as Texture2D).get_height() * PIXEL_SIZE
	_make_health_bar(Vector3(0, top * 0.71 + 0.2, -top * 0.71))


func _process(delta: float) -> void:
	_time += delta
	var stats: Dictionary = STATS[kind]
	_sprite.position.y = (0.5 + 0.5 * sin(_time * stats.bob_speed * TAU)) * stats.bob
	if _flash_left > 0.0:
		_flash_left -= delta
		if _flash_left <= 0.0:
			_sprite.texture = _get_textures(kind)[0]


## Takes damage. `knock_dir` (flat, normalized) is where the hit pushes it.
func take_hit(damage: float, knock_dir: Vector3) -> void:
	if hp <= 0.0:
		return
	hp -= damage
	if hp <= 0.0:
		_die()
		return
	_sprite.texture = _get_textures(kind)[1]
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


func _die() -> void:
	died.emit(self)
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


static func _get_textures(k: Kind) -> Array:
	if not _textures.has(k):
		var img := EnemyArt.crawler() if k == Kind.CRAWLER else EnemyArt.brute()
		_textures[k] = [
			ImageTexture.create_from_image(img),
			ImageTexture.create_from_image(EnemyArt.white_silhouette(img)),
		]
	return _textures[k]
