class_name RoadShape
extends RefCounted
## The shape of the road along its length, in ground coordinates
## (`g = world z - distance marched`; a point on the ground keeps its g, and the
## character stands at g = -distance). For every g:
##  - `path_at(g)`: the x where the character walks,
##  - `centre_at(g)`: the x of the road's middle (props, growth and paint are
##    placed round it),
##  - `inner_at(g)` / `outer_at(g)`: how far from the centre the growth starts
##    and where it is solid (the ground shader's smoothstep edges).
## World slides the scenery sideways so the path stays under the character,
## which makes bends read as the character following the road.
## Road events (narrow sections, the shrine bulge and its detour; later the tech squeeze and the
## giant vent) are added as features over a stretch of g.

const INNER := 1.5
const OUTER := 9.0
## A narrow section: the growth closes in to here.
const NARROW_INNER := 1.2
const NARROW_OUTER := 3.2
## March speed share through a squeeze's gap (Jacob: 50%).
const SQUEEZE_SPEED := 0.5

## How far (metres) the road wanders left and right on normal stretches; 0 = straight.
var wander: float = 1.0
var _phase := Vector2.ZERO
## Each: {kind, far, near} with far < near (g); more keys per kind.
var _features: Array[Dictionary] = []


func _init(seed_value: int = 0) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	_phase = Vector2(rng.randf() * TAU, rng.randf() * TAU)


## Gentle bends: two slow waves (about 70 m and 170 m long), held straight over
## `straight` features (the bridge).
func _wander(g: float) -> float:
	var x := _wave(g)
	for f in _features:
		if f.kind == &"straight":
			x = lerpf(x, _wave(f.at), _envelope(f, g))
	return x


func _wave(g: float) -> float:
	return wander * (sin(g * 0.09 + _phase.x) * 0.6 + sin(g * 0.037 + _phase.y) * 0.4)


## 0 outside the feature, 1 inside, eased in over a few metres at each end.
static func _envelope(f: Dictionary, g: float) -> float:
	return smoothstep(f.far - 3.0, f.far + 2.0, g) * (1.0 - smoothstep(f.near - 2.0, f.near + 3.0, g))


func path_at(g: float) -> float:
	var x := _wander(g)
	for f in _features:
		if f.kind == &"detour":
			# Out to the stop and back, easing over `reach` metres each way.
			x += f.side * f.amount * (1.0 - smoothstep(0.6, f.reach, absf(g - f.at)))
		elif f.kind == &"squeeze":
			x += f.shift * _approach(f, g)
		elif f.kind == &"swerve":
			x += f.side * f.amount * _swerve(f, g)
	return x


func centre_at(g: float) -> float:
	var x := _wander(g)
	for f in _features:
		if f.kind == &"bulge":
			x += f.side * f.amount * 0.5 * _envelope(f, g)
		elif f.kind == &"swerve":
			x += f.side * f.amount * _swerve(f, g)
	return x


func inner_at(g: float) -> float:
	var inner := INNER
	for f in _features:
		if f.kind == &"narrow":
			inner = lerpf(inner, NARROW_INNER, _envelope(f, g))
		elif f.kind == &"squeeze":
			inner = lerpf(inner, NARROW_INNER, _approach(f, g))
		elif f.kind == &"bulge":
			inner += f.amount * 0.5 * _envelope(f, g)
	return inner


func outer_at(g: float) -> float:
	var outer := OUTER
	for f in _features:
		if f.kind == &"narrow":
			outer = lerpf(outer, NARROW_OUTER, _envelope(f, g))
		elif f.kind == &"squeeze":
			outer = lerpf(outer, NARROW_OUTER, _approach(f, g))
		elif f.kind == &"bulge":
			outer += f.amount * 0.5 * _envelope(f, g)
	return outer



## A squeeze: 1 from a few metres before its walls to a few after, easing in and out.
static func _approach(f: Dictionary, g: float) -> float:
	return smoothstep(f.wall_far - 6.0, f.wall_far - 1.0, g) * (1.0 - smoothstep(f.wall_near + 1.0, f.wall_near + 6.0, g))



## A swerve: the road eases out over `ramp` metres at each end and stays out between.
static func _swerve(f: Dictionary, g: float) -> float:
	return smoothstep(f.far, f.far + f.ramp, g) * (1.0 - smoothstep(f.near - f.ramp, f.near, g))

## Share of the march speed at g: SQUEEZE_SPEED between a squeeze's walls
## (slowing just before them), a `slow` feature's speed on it, 1 elsewhere.
func speed_at(g: float) -> float:
	var speed := lerpf(1.0, SQUEEZE_SPEED, squeeze_at(g))
	for f in _features:
		if f.kind == &"slow":
			speed = minf(speed, lerpf(1.0, f.speed, _envelope(f, g)))
	return speed


## 1 between a squeeze's walls (easing in just before them), 0 elsewhere (the hunched walk).
func squeeze_at(g: float) -> float:
	var s := 0.0
	for f in _features:
		if f.kind == &"squeeze":
			s = maxf(s, smoothstep(f.wall_far - 1.2, f.wall_far, g) * (1.0 - smoothstep(f.wall_near, f.wall_near + 1.2, g)))
	return s

## How far the road is swollen out at g (0 = normal width).
func bulge_at(g: float) -> float:
	var b := 0.0
	for f in _features:
		if f.kind == &"bulge":
			b += f.amount * _envelope(f, g)
	return b


## Centre, inner and outer at once (for the ground shader).
func sample(g: float) -> Vector3:
	return Vector3(centre_at(g), inner_at(g), outer_at(g))


## A narrow section from g `far` to `near`.
func add_narrow(far: float, near: float) -> void:
	_features.append({kind = &"narrow", far = far, near = near})


## The road swells `amount` metres out to `side` (-1/1) from g `far` to `near`.
## The far side and the path stay put.
func add_bulge(far: float, near: float, side: float, amount: float) -> void:
	_features.append({kind = &"bulge", far = far, near = near, side = side, amount = amount})


## The path steps `amount` metres out to `side` to reach a stop at g `at`, and
## back, easing over `reach` metres each way.
func add_detour(at: float, side: float, amount: float, reach: float = 7.0) -> void:
	_features.append({kind = &"detour", far = at - reach, near = at + reach, at = at,
			side = side, amount = amount, reach = reach})



## A squeeze: walls across the road from g `wall_far` to `wall_near`, leaving a
## gap `shift` metres from the centre that the path steps over to.
func add_squeeze(wall_far: float, wall_near: float, shift: float) -> void:
	_features.append({kind = &"squeeze", far = wall_far - 6.0, near = wall_near + 6.0,
			wall_far = wall_far, wall_near = wall_near, shift = shift})


## The whole road (path and centre) swings `amount` metres out to `side` from g
## `far` to `near`, easing over `ramp` metres at each end (round the giant vent).
func add_swerve(far: float, near: float, side: float, amount: float, ramp: float = 14.0) -> void:
	_features.append({kind = &"swerve", far = far, near = near, side = side, amount = amount, ramp = ramp})

## The road runs dead straight from g `far` to `near` (easing in and out over a few metres).
func add_straight(far: float, near: float) -> void:
	_features.append({kind = &"straight", far = far, near = near, at = (far + near) * 0.5})


## The march slows to `speed` (share) from g `far` to `near` (the bridge).
func add_slow(far: float, near: float, speed: float) -> void:
	_features.append({kind = &"slow", far = far, near = near, speed = speed})


## Forget features the character has left well behind (`g_player` = -distance).
func prune(g_player: float) -> void:
	_features = _features.filter(func(f: Dictionary) -> bool: return f.far < g_player + 15.0)
