class_name ShrineProp
extends TapProp
## A shrine (Jacob): a creepy old vending machine standing in a bulge of the
## road. Its cracked screen flickers and shows the icon of the buff it gives
## (ShrineBuffs). Tap it and the character walks over; when close, a spiked,
## bloody tentacle (ShrineTentacle) shoots out of the dispenser flap into the
## character's body and the buff is given. Rusted, dented, tilted, cables
## spilling out the back and meat creeping up from the ground.
## Front (screen, flap) is local +z; World turns it toward the road and the
## approaching character. Call `setup()` before adding it to the tree.

const BODY := Vector3(1.2, 2.3, 0.9)

var buff: ShrineBuffs.Id = ShrineBuffs.Id.RAGE

var _holder: Node3D
var _screen: ShaderMaterial
var _hatch := Vector3.ZERO  # Holder space.


func setup(p_side: float, p_seed: int, p_buff: ShrineBuffs.Id) -> void:
	side = p_side
	_rng.seed = p_seed
	buff = p_buff


func _ready() -> void:
	_holder = Node3D.new()
	_holder.position.y = BODY.y * 0.5 - _rng.randf_range(0.08, 0.2)
	_holder.rotation = Vector3(_rng.randf_range(-0.06, 0.02), 0, _rng.randf_range(-0.07, 0.07))
	add_child(_holder)
	var front := BODY.z * 0.5
	_mesh_on(_holder, PropMesh.dented_box(BODY, _rng, _rng.randi_range(4, 7), 0.1), _mat("metal"), Vector3.ZERO, Vector3.ONE)
	# Faded hazard paint band round the body.
	_mesh_on(_holder, PropMesh.dented_box(Vector3(BODY.x + 0.02, 0.16, BODY.z + 0.02), _rng, 2, 0.02, 4),
			_mat("paint"), Vector3(0, -BODY.y * 0.12, 0), Vector3.ONE)
	_build_header(front)
	_build_screen(front)
	_build_keypad(front)
	_build_flap(front)
	_build_growth(front)


func _process(delta: float) -> void:
	_tick_sparks(delta)


## Where the tentacle comes out (global).
func hatch_global() -> Vector3:
	return _holder.global_transform * _hatch


## The middle of the screen (global), for tapping.
func tap_point() -> Vector3:
	return _holder.global_transform * Vector3(0, BODY.y * 0.18, BODY.z * 0.5)



func stand_off() -> float:
	return 1.6


## The tentacle strikes from about 4.5 m away.
func arrive_z() -> float:
	return -4.5

## Blink the screen's border (it can be tapped now).
func set_hint(on: bool) -> void:
	_screen.set_shader_parameter("hint", 1.0 if on and not tapped else 0.0)


## The tentacle struck: the screen dies to static.
func spend() -> void:
	used = true
	_screen.set_shader_parameter("used", 1.0)
	_screen.set_shader_parameter("hint", 0.0)


## A flickering light strip across the top (the old product sign).
func _build_header(front: float) -> void:
	var strip := BoxMesh.new()
	strip.size = Vector3(BODY.x * 0.82, 0.16, 0.04)
	_mesh_on(_holder, strip, _mat("glow"), Vector3(0, BODY.y * 0.5 - 0.2, front + 0.01), Vector3.ONE)
	# Part of it smashed dark.
	var dead := BoxMesh.new()
	dead.size = Vector3(BODY.x * _rng.randf_range(0.15, 0.35), 0.17, 0.05)
	_mesh_on(_holder, dead, _mat("hole"), Vector3(_rng.randf_range(-0.3, 0.3), BODY.y * 0.5 - 0.2, front + 0.015), Vector3.ONE)


## The screen in a metal bezel, a crack across the glass.
func _build_screen(front: float) -> void:
	var y := BODY.y * 0.18
	var size := Vector2(0.9, 0.7)
	var bezel := BoxMesh.new()
	bezel.size = Vector3(size.x + 0.12, size.y + 0.12, 0.05)
	_mesh_on(_holder, bezel, _mat("chitin"), Vector3(0, y, front + 0.01), Vector3.ONE)
	var quad := QuadMesh.new()
	quad.size = size
	_screen = ShaderMaterial.new()
	_screen.shader = preload("res://shaders/shrine_screen.gdshader")
	_screen.set_shader_parameter("icon", int(buff))
	_screen.set_shader_parameter("icon_color", ShrineBuffs.COLORS[buff])
	_screen.set_shader_parameter("size", size)
	_screen.set_shader_parameter("seed", _rng.randf() * 10.0)
	_mesh_on(_holder, quad, _screen, Vector3(0, y, front + 0.04), Vector3.ONE)
	var crack := BoxMesh.new()
	crack.size = Vector3(size.x * 0.7, 0.02, 0.01)
	var mi := _mesh_on(_holder, crack, _mat("hole"), Vector3(_rng.randf_range(-0.1, 0.1), y + _rng.randf_range(-0.15, 0.15), front + 0.045), Vector3.ONE)
	mi.rotation.z = _rng.randf_range(-0.6, 0.6)


## Rows of buttons (a few still lit) and a coin slot.
func _build_keypad(front: float) -> void:
	var y0 := -BODY.y * 0.02
	for row in 2:
		for col in 4:
			if _rng.randf() < 0.15:
				continue  # Button gone.
			var button := BoxMesh.new()
			button.size = Vector3(0.12, 0.08, 0.04)
			var lit := _rng.randf() < 0.3
			_mesh_on(_holder, button, _mat("glow") if lit else _mat("chitin"),
					Vector3(-0.38 + col * 0.17, y0 - row * 0.12, front + 0.02), Vector3.ONE)
	var slot := BoxMesh.new()
	slot.size = Vector3(0.06, 0.18, 0.04)
	_mesh_on(_holder, slot, _mat("hole"), Vector3(0.45, y0 - 0.06, front + 0.02), Vector3.ONE)


## The dispenser flap at the bottom: a dark mouth with raw lips, the metal flap
## hanging open, blood dribbled down the front and pooled on the ground.
func _build_flap(front: float) -> void:
	var y := -BODY.y * 0.3
	_hatch = Vector3(0, y, front + 0.05)
	var mouth := BoxMesh.new()
	mouth.size = Vector3(0.72, 0.32, 0.06)
	_mesh_on(_holder, mouth, _mat("throat"), Vector3(0, y, front + 0.005), Vector3.ONE)
	for i in 7:  # Lips of raw meat round the opening.
		var a := TAU * i / 7.0
		var at := Vector3(cos(a) * 0.38, y + sin(a) * 0.18, front + 0.03)
		_blob(Vector3(0.14, 0.1, 0.08) * _rng.randf_range(0.8, 1.3), _mat("wound"), at, _holder)
	var flap := BoxMesh.new()
	flap.size = Vector3(0.7, 0.28, 0.03)
	var mi := _mesh_on(_holder, flap, _mat("metal"), Vector3(0, y - 0.2, front + 0.12), Vector3.ONE)
	mi.rotation.x = 1.1 + _rng.randf_range(-0.2, 0.2)
	# Dribble down the front and a stain in front of it.
	var drip := BoxMesh.new()
	drip.size = Vector3(0.08, 0.5, 0.02)
	_mesh_on(_holder, drip, _mat("wound"), Vector3(_rng.randf_range(-0.2, 0.2), y - 0.4, front + 0.01), Vector3.ONE)
	_blob(Vector3(1.2, 0.03, 0.8), _mat("wound"), Vector3(0, 0.0, front + 0.5))


## Meat creeping up from the ground, sinew strands, cables out the back.
func _build_growth(front: float) -> void:
	_mound(Vector3(0, 0, -0.25), 0.8)
	for i in _rng.randi_range(5, 8):
		var sx := 1.0 if _rng.randf() < 0.5 else -1.0
		var at := Vector3(sx * BODY.x * 0.5, _rng.randf_range(-0.2, 1.0), _rng.randf_range(-0.4, 0.4))
		_blob(Vector3(0.3, 0.45, 0.35) * _rng.randf_range(0.6, 1.2), _mat("flesh"), at)
	for i in 3:
		var from := Vector3(_rng.randf_range(-0.6, 0.6), _rng.randf_range(0.8, 1.9), _rng.randf_range(-0.45, 0.45))
		var to := from * Vector3(1.8, 0, 1.8) + Vector3(0, 0.02, 0)
		_strand(from, to, 0.04, 0.05)
	for i in 3:
		var from := Vector3(_rng.randf_range(-0.4, 0.4), _rng.randf_range(0.6, 1.6), -BODY.z * 0.5)
		var tip := from + Vector3(_rng.randf_range(-0.8, 0.8), 0, -_rng.randf_range(1.0, 1.8))
		tip.y = 0.03
		_loose_cable(from, (from + tip) * 0.5 + Vector3(0, 0.3, 0), tip, 0.035, i == 0)
