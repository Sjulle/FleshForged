class_name ShrineTentacle
extends Node3D
## The shrine's tentacle (Jacob): it shoots out of the dispenser flap in an arc
## and burrows into the character's chest (`struck`), then drops and drags
## along the floor as the character walks on, stretching thinner, until it
## snaps (`snapped`): a spurt of gore, a blood splatter on the floor, and the
## torn end flails back into the flap. Spiked and bloody, squeezing as it pulls.
## Lives in World's scenery (its points are fixed to the ground); rebuilt every
## frame from the flap to the character.

signal struck
signal snapped

const STRIKE_TIME := 0.22
## Seconds after hitting before it drops to the floor.
const DROP_TIME := 0.35
## Snaps when it is this long (metres, flap to chest).
const SNAP_LENGTH := 5.5
const RETRACT_TIME := 0.8
const SEGMENTS := 20
const SPIKES := 12
## Where on the character it burrows in: behind the chest on the leaning billboard.
const CHEST := Vector3(0, 0.6, -0.66)

var shrine: ShrineProp
var player: Node3D

enum Phase { STRIKE, ATTACHED, RETRACT }
var _phase := Phase.STRIKE
var _time: float = 0.0
var _air: float = 1.0
var _break := Vector3.ZERO  # Where it tore (own space), retracting toward the flap.
var _last_start := Vector3.ZERO
var _tube: MeshInstance3D
var _spikes: Array[MeshInstance3D] = []


func _ready() -> void:
	_tube = MeshInstance3D.new()
	_tube.material_override = PropBase._mat("raw")
	add_child(_tube)
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.045
	cone.height = 0.22
	cone.radial_segments = 5
	cone.rings = 1
	for i in SPIKES:
		var spike := MeshInstance3D.new()
		spike.mesh = cone
		spike.material_override = PropBase._mat("bone")
		add_child(spike)
		_spikes.append(spike)
	_update(0.0)


func _process(delta: float) -> void:
	_update(delta)


func _update(delta: float) -> void:
	_time += delta
	var start := _last_start
	if is_instance_valid(shrine):
		start = to_local(shrine.hatch_global())
		_last_start = start
	var chest := to_local(player.global_position + CHEST)
	match _phase:
		Phase.STRIKE:
			var e := clampf(_time / STRIKE_TIME, 0.0, 1.0)
			_draw(start, chest, 0.0, e * e * (3.0 - 2.0 * e), 1.0, 1.0)
			if e >= 1.0:
				_phase = Phase.ATTACHED
				_time = 0.0
				struck.emit()
		Phase.ATTACHED:
			_air = 1.0 - smoothstep(0.0, DROP_TIME, _time)
			var length := Vector2(chest.x - start.x, chest.z - start.z).length()
			var thin := clampf(1.3 - length / SNAP_LENGTH * 0.6, 0.6, 1.0)
			_draw(start, chest, 0.0, 1.0, _air, thin)
			if length > SNAP_LENGTH:
				_snap(start, chest)
		Phase.RETRACT:
			var k := 1.0 - clampf(_time / RETRACT_TIME, 0.0, 1.0)
			_draw(start, _break, 2.5, k * k, 0.0, 0.6)
			if k <= 0.0:
				queue_free()


func _snap(start: Vector3, chest: Vector3) -> void:
	var at := _point(start, chest, 0.88, 0.0, 0.0)
	_break = Vector3(at.x, 0.06, at.z)
	_phase = Phase.RETRACT
	_time = 0.0
	var parent := get_parent() as Node3D
	FX.spawn_gore(parent, to_global(_break) + Vector3(0, 0.15, 0), 0.8)
	FX.spawn_blood_splat(parent, to_global(_break), 1.4)
	FX.spawn_gore(parent, player.global_position + CHEST, 0.3)  # The stub in the chest.
	snapped.emit()


## A point on the tentacle, `t` 0 (flap) .. 1 (tip). `air` 1 = arcing through the
## air, 0 = lying along the floor between its ends; `flail` = side-to-side whip.
func _point(a: Vector3, b: Vector3, t: float, air: float, flail: float) -> Vector3:
	var p := a.lerp(b, t)
	var ground := a.y * (1.0 - smoothstep(0.0, 0.2, t)) + b.y * smoothstep(0.8, 1.0, t) + 0.06
	var arc := lerpf(a.y, b.y, t) + 0.45 * sin(PI * t)
	p.y = lerpf(ground, arc, air)
	# Sideways squirm (more when flailing), none at the ends.
	var across := Vector3(b.z - a.z, 0, a.x - b.x).normalized()
	var w := (0.12 + flail * 0.25) * sin(PI * t) * sin(t * 9.0 + _time * (4.0 + flail * 6.0))
	return p + across * w


## Rebuild the tube from the flap along to `upto` (0..1) of the way to `b`.
func _draw(a: Vector3, b: Vector3, flail: float, upto: float, air: float, thin: float) -> void:
	if upto <= 0.01:
		_tube.visible = false
		for spike in _spikes:
			spike.visible = false
		return
	_tube.visible = true
	var path := PackedVector3Array()
	var radii := PackedFloat32Array()
	for i in SEGMENTS + 1:
		var t := upto * i / SEGMENTS
		path.append(_point(a, b, t, air, flail))
		# Thick at the flap, thinner to the tip; a squeeze wave pulling along it.
		var r := lerpf(0.13, 0.07, t) * thin * (1.0 + 0.18 * sin(_time * 9.0 - t * 16.0))
		radii.append(r)
	_tube.mesh = PropMesh.sweep(path, radii, 6)
	# Spikes along it, turning round the tube.
	for i in SPIKES:
		var t := upto * (i + 0.5) / SPIKES
		var spike := _spikes[i]
		spike.visible = true
		var p := _point(a, b, t, air, flail)
		var tangent := (_point(a, b, minf(t + 0.02, 1.0), air, flail) - p).normalized()
		var side := tangent.cross(Vector3.UP).normalized()
		if side.length() < 0.5:
			side = Vector3.RIGHT
		var up := tangent.cross(side).normalized()
		var out := (side * cos(i * 2.4) + up * sin(i * 2.4)).normalized()
		var r := lerpf(0.13, 0.07, t) * thin
		var y_axis := (out + tangent * 0.5).normalized()  # Raked back along the tube.
		var x_axis := y_axis.cross(tangent).normalized()
		spike.transform = Transform3D(Basis(x_axis, y_axis, x_axis.cross(y_axis)), p + out * (r + 0.07))
