class_name Player
extends Node3D
## The marching character. For now a placeholder sprite with a walking bob.

## Bobs per second while walking.
@export var bob_speed: float = 4.0
## Bob height in metres.
@export var bob_height: float = 0.08

var walking: bool = true

var _time: float = 0.0
var _base_y: float = 0.0

@onready var _sprite: Sprite3D = $Sprite


func _ready() -> void:
	if _sprite.texture == null:
		_sprite.texture = _make_placeholder_texture()
	# Stand the sprite on the ground: lift it by half its height.
	_base_y = _sprite.texture.get_height() * _sprite.pixel_size * 0.5
	_sprite.position.y = _base_y


func _process(delta: float) -> void:
	if not walking:
		_sprite.position.y = _base_y
		return
	_time += delta
	_sprite.position.y = _base_y + absf(sin(_time * bob_speed * PI)) * bob_height


## A 24x36 pixel stand-in figure: pale body, dark outline, red "flesh" accents.
func _make_placeholder_texture() -> ImageTexture:
	var w := 24
	var h := 36
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var outline := Color(0.08, 0.03, 0.03)
	var skin := Color(0.78, 0.66, 0.6)
	var flesh := Color(0.6, 0.12, 0.12)
	# Head
	img.fill_rect(Rect2i(8, 1, 8, 8), outline)
	img.fill_rect(Rect2i(9, 2, 6, 6), skin)
	# Body
	img.fill_rect(Rect2i(6, 9, 12, 14), outline)
	img.fill_rect(Rect2i(7, 10, 10, 12), skin)
	img.fill_rect(Rect2i(9, 12, 6, 6), flesh)
	# Arms
	img.fill_rect(Rect2i(3, 10, 3, 11), outline)
	img.fill_rect(Rect2i(18, 10, 3, 11), outline)
	# Legs
	img.fill_rect(Rect2i(7, 23, 4, 12), outline)
	img.fill_rect(Rect2i(13, 23, 4, 12), outline)
	return ImageTexture.create_from_image(img)
