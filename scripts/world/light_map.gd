class_name LightMap
extends Node
## The light map: a small top-down picture of all the light round the character
## (`SIZE` metres square, `RES` pixels), redrawn every frame. Every LightSource
## is a soft coloured circle in it, added together (2D sprites in a SubViewport,
## additive). The world shaders read it through the global uniforms
## `light_map` / `light_map_rect` (`shaders/light.gdshaderinc`). One tiny extra
## render however many lights there are, and it works on the Compatibility
## renderer. World owns it and calls `update` with where the character is.

const SIZE := 64.0
const RES := 128
## The circle texture's size in pixels.
const TEX := 64

var _viewport: SubViewport
var _sprites: Array[Sprite2D] = []
var _texture: GradientTexture2D
var _material: CanvasItemMaterial


## How bright a light is at `d` = distance / radius (0 middle, 1 edge): full in
## the middle quarter, then a smooth fall to nothing. LightSource.falloff and
## the circle texture both use this.
static func falloff(d: float) -> float:
	if d >= 1.0:
		return 0.0
	return 1.0 - smoothstep(0.25, 1.0, d)


func _ready() -> void:
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(RES, RES)
	_viewport.disable_3d = true
	_viewport.transparent_bg = false
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_viewport)
	var black := ColorRect.new()  # The dark everywhere no light reaches.
	black.color = Color.BLACK
	black.size = Vector2(RES, RES)
	_viewport.add_child(black)
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array()
	gradient.colors = PackedColorArray()
	for i in 9:
		var d := i / 8.0
		var v := falloff(d)
		gradient.add_point(d, Color(v, v, v, 1.0))
	_texture = GradientTexture2D.new()
	_texture.gradient = gradient
	_texture.fill = GradientTexture2D.FILL_RADIAL
	_texture.fill_from = Vector2(0.5, 0.5)
	_texture.fill_to = Vector2(1.0, 0.5)
	_texture.width = TEX
	_texture.height = TEX
	_material = CanvasItemMaterial.new()
	_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	RenderingServer.global_shader_parameter_set("light_map", _viewport.get_texture())


## Redraws the map round `centre` (world position; the map is snapped to whole
## pixels so the light doesn't crawl as it moves).
func update(centre: Vector3) -> void:
	var texel := SIZE / RES
	var origin := Vector2(snappedf(centre.x - SIZE * 0.5, texel), snappedf(centre.z - SIZE * 0.5, texel))
	RenderingServer.global_shader_parameter_set("light_map_rect", Vector4(origin.x, origin.y, SIZE, 0.0))
	var used := 0
	for light in LightSource.all:
		var r := light.current_radius()
		if r <= 0.0 or not light.is_inside_tree():
			continue
		var p := Vector2(light.global_position.x, light.global_position.z) - origin
		if p.x < -r or p.y < -r or p.x > SIZE + r or p.y > SIZE + r:
			continue
		if used == _sprites.size():
			var sprite := Sprite2D.new()
			sprite.texture = _texture
			sprite.material = _material
			sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR  # The project default is nearest.
			_viewport.add_child(sprite)
			_sprites.append(sprite)
		var s := _sprites[used]
		s.visible = true
		s.position = p / texel
		s.scale = Vector2.ONE * (2.0 * r / texel) / TEX
		s.modulate = light.current_color()
		used += 1
	for i in range(used, _sprites.size()):
		_sprites[i].visible = false
