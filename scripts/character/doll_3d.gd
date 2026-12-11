class_name Doll3D
extends Node3D
## The character as a low-poly 3D body (Jacob: it has to be seen
## from every direction, turning fully smoothly). It lives alone in the Player's
## small DollViewport (its own 3D world): an orthographic camera looks down at
## it a little (`VIEW_PITCH`, shallower than the world camera, so the body
## reads standing up like the old drawn art) and the picture (RESOLUTION square,
## anti-aliased) is shown smooth on the Player's billboard sprite. Once chunky
## pixel art (96 px); the game left pixel art. Smooth shading, wear and a dark outline (`shaders/doll.gdshader`, `doll_outline`).
##
## The body is built in code (capsules and spheres on a joint tree) and moved in
## code: a walk cycle, smooth turning toward `facing`, standing with weight
## shifts and head twitches, and the attacks as whole-body poses: the cleave a
## real swing with a glowing trail on the blade (`shaders/doll_trail.gdshader`),
## the fireball growing in the palm, the bow drawn with a live string and
## nocked arrows. Same signals and calls as the old PaperDoll.
## Step 3 (test looks): two skin tones (`tone`), test gear (`gear`: helmet,
## chest, boots) and stand-in weapons (sword, long axe, bow), all plain shapes
## with the same wear as the body. Wings are much later (Jacob).

signal footstep(side: int)
signal strike_started
signal attack_hit

## Metres the viewport's height covers, and how far the doll camera looks down.
const VIEW_HEIGHT := 3.2
const VIEW_PITCH := 40.0
## The pitch in use (debug: `-- --dollpitch=40` to try others).
static var view_pitch: float = VIEW_PITCH
## Pixels across the doll's picture (the Player's DollViewport). Was 96, blown up
## as chunky pixel art; now about one doll pixel per screen pixel at 720 wide.
const RESOLUTION := 384
## World metres one doll pixel covers on the Player's sprite (the picture stays
## 3.84 m tall in the world, as before).
const SPRITE_PIXEL := 3.84 / RESOLUTION
## Doll metres × this = world metres.
const WORLD_SCALE := SPRITE_PIXEL / (VIEW_HEIGHT / RESOLUTION)
## How quickly the body turns to `facing` (per second; higher = snappier).
const TURN_SPEED := 12.0
const HIP_Y := 0.92

const WRAP := Color(0.9, 0.88, 0.82)
const WRAP_SHADE := Color(0.72, 0.69, 0.63)
const WRAP_DARK := Color(0.5, 0.47, 0.42)
## The hip cloth, stained, and the bandages (dirty off-white).
const CLOTH := Color(0.72, 0.66, 0.54)
const CLOTH_MID := Color(0.58, 0.52, 0.41)
const CLOTH_DARK := Color(0.4, 0.34, 0.27)
const BANDAGE := Color(0.82, 0.77, 0.66)
const BANDAGE_MID := Color(0.68, 0.62, 0.52)
const BANDAGE_DARK := Color(0.46, 0.4, 0.33)
## Radians the chest leans forward all the time (a slight hunch).
const HUNCH := 0.13
const SOCKET := Color(0.16, 0.06, 0.06)
const BLADE := Color(0.9, 0.92, 0.95)
const BLADE_MID := Color(0.72, 0.74, 0.78)
const BLADE_DARK := Color(0.45, 0.46, 0.5)
const WOOD := Color(0.5, 0.33, 0.2)
const WOOD_MID := Color(0.42, 0.27, 0.17)
const WOOD_DARK := Color(0.29, 0.18, 0.11)
const STRING_COLOR := Color(0.88, 0.84, 0.74)
const ARROW_COLOR := Color(0.62, 0.5, 0.36)
const IRON := Color(0.52, 0.52, 0.54)
const IRON_MID := Color(0.36, 0.36, 0.39)
const IRON_DARK := Color(0.19, 0.19, 0.22)
const RUST := Color(0.42, 0.24, 0.14)
const LEATHER := Color(0.5, 0.36, 0.24)
const LEATHER_MID := Color(0.38, 0.26, 0.17)
const LEATHER_DARK := Color(0.24, 0.16, 0.1)
## Seconds a bit of the blade trail lasts.
const TRAIL_LIFE := 0.11

## Attack poses (radians; legs and body in metres where named). sh = shoulder
## (x: forward/up, z: out to the side, mirrored for the left), el = elbow bend,
## wr = wrist (turns what the hand holds), hips = turn of the hips, twist = turn
## of the chest on the hips (+ = to its left), lean = forward. Leg keys (hip_l,
## knee_l, ...), `drop` (body down) and `lunge` (body forward) take over the
## legs too. Every pose names the same keys as the others of its attack.
const CLEAVE_WINDUP := {"hips": -0.4, "twist": -0.75, "lean": 0.02, "sh_r_x": -0.25, "sh_r_z": 1.35, "el_r": 0.95, "wr_r": 1.1,
		"sh_l_x": 0.9, "sh_l_z": 0.45, "el_l": 0.6, "hip_l": 0.15, "knee_l": -0.25, "hip_r": -0.25, "knee_r": -0.4, "drop": 0.05, "lunge": -0.06}
const CLEAVE_STRIKE := {"hips": 0.4, "twist": 0.55, "lean": 0.3, "sh_r_x": 1.45, "sh_r_z": 0.2, "el_r": 0.05, "wr_r": 0.1,
		"sh_l_x": -0.35, "sh_l_z": 0.45, "el_l": 0.5, "hip_l": 0.6, "knee_l": -0.55, "hip_r": -0.4, "knee_r": -0.25, "drop": 0.1, "lunge": 0.16}
const CLEAVE_FOLLOW := {"hips": 0.5, "twist": 0.85, "lean": 0.34, "sh_r_x": 1.2, "sh_r_z": -0.4, "el_r": 0.35, "wr_r": 0.35,
		"sh_l_x": -0.5, "sh_l_z": 0.55, "el_l": 0.6, "hip_l": 0.6, "knee_l": -0.6, "hip_r": -0.4, "knee_r": -0.3, "drop": 0.11, "lunge": 0.17}
const CAST_GATHER := {"hips": -0.2, "twist": -0.45, "lean": 0.0, "sh_r_x": -0.55, "sh_r_z": 0.4, "el_r": 1.4, "wr_r": 0.3,
		"sh_l_x": 0.85, "sh_l_z": 0.25, "el_l": 0.5}
const CAST_THROW := {"hips": 0.25, "twist": 0.35, "lean": 0.25, "sh_r_x": 1.6, "sh_r_z": 0.1, "el_r": 0.05, "wr_r": 0.0,
		"sh_l_x": -0.3, "sh_l_z": 0.3, "el_l": 0.5}
const CAST_FOLLOW := {"hips": 0.3, "twist": 0.4, "lean": 0.22, "sh_r_x": 1.35, "sh_r_z": 0.0, "el_r": 0.15, "wr_r": 0.0,
		"sh_l_x": -0.35, "sh_l_z": 0.3, "el_l": 0.5}
## Shot: side-on like a real archer. Hips and chest turn right (together 1.2
## rad) so the left shoulder points at the target; the bow arm goes straight
## out at shoulder height toward it (sh_l_z swings it back from out-front to the
## target, as the chest is turned); the right elbow goes out behind on the
## arrow's line and the forearm folds back so the string hand sits at the jaw.
## Release: the string hand snaps back past the ear, the bow arm jumps a little.
const SHOT_DRAW := {"hips": -0.35, "twist": -0.85, "lean": -0.08, "sh_l_x": 1.6, "sh_l_z": 1.2, "el_l": 0.0, "wr_l": 0.0,
		"sh_r_x": 1.57, "sh_r_z": 1.94, "el_r": 2.7, "wr_r": 0.0}
const SHOT_FLICK := {"hips": -0.35, "twist": -0.9, "lean": -0.1, "sh_l_x": 1.72, "sh_l_z": 1.2, "el_l": 0.0, "wr_l": 0.0,
		"sh_r_x": 1.5, "sh_r_z": 2.3, "el_r": 0.35, "wr_r": 0.0}

var look: CharacterLook  # Unused: the Player passes on what to draw (tone, gear, weapon).
## Skin tone (index into PlaceholderArt.SKIN_TONES).
var tone: int = 0:
	set(value):
		tone = value
		_apply_tone()
## Gear models by slot ("helmet", "chest", "boots" -> &"test_helmet", ...).
var gear: Dictionary[String, StringName] = {}:
	set(value):
		if gear != value:
			gear = value.duplicate()
			_build_gear()
var walking: bool = true
## A melee weapon is on the back (Fireball with a sword): the right hand is free.
var sheathed: bool = false:
	set(value):
		if sheathed != value:
			sheathed = value
			_build_weapon()
## What's in the hands: &"sword", &"axe", &"bow", or &"" (bare).
var weapon: StringName = &"":
	set(value):
		if weapon != value:
			weapon = value
			_build_weapon()
var cycles_per_second: float = 1.1
## How high the body is in its step (0..1), for the Player's shadow.
var lift: float = 0.0
var squeeze: float = 0.0
## Where to face (flat, normalized; world directions, the camera has no yaw).
var facing := Vector3.FORWARD

var _mats: Dictionary = {}
var _root: Node3D  # Turns.
var _body: Node3D  # Bobs and squashes.
var _pelvis: Node3D
var _spine: Node3D
var _neck: Node3D
var _head: Node3D
var _sh: Array[Node3D] = []  # Shoulders, left then right.
var _el: Array[Node3D] = []
var _wr: Array[Node3D] = []
var _hip: Array[Node3D] = []
var _kn: Array[Node3D] = []
var _an: Array[Node3D] = []
var _weapon_nodes: Array[Node3D] = []
var _blade: Node3D  # The melee weapon's holder (its local -y runs out along it).
## Where the blade trail runs (the holder's space): the sword's blade from guard
## to tip, the axe's head only.
var _trail_a := Vector3(0, -0.3, 0)
var _trail_b := Vector3(0, -0.8, 0)
var _skin_mats: Array[ShaderMaterial] = []
var _bone_mats: Array[ShaderMaterial] = []
var _gear_nodes: Array[Node3D] = []
var _bow_tips: Array[Node3D] = []  # Top and bottom of the bow.
var _bow_grip: Node3D
var _yaw: float = 0.0
var _phase: float = 0.0
var _walk_weight: float = 1.0
var _time: float = 0.0
var _last_s: float = 0.0
var _springs: Dictionary = {}
var _attack: Dictionary = {}
var _attack_time: float = 0.0
var _strike_sent: bool = false
var _hit_sent: bool = false
var _vault_time: float = -1.0
var _vault_length: float = 0.6
var _press_time: float = -1.0
var _press_length: float = 0.8
var _press_left: bool = false
## Blade trail: [time, base, tip] in the doll's world, newest last.
var _trail_points: Array = []
var _trail_mesh: ImmediateMesh
var _trail_material: ShaderMaterial
var _trail_from: float = -1.0  # Attack time sampled up to.
var _orb: MeshInstance3D
var _lattice: MeshInstance3D  # Tech magic: a wireframe snapping together round the orb.
var _lines: ImmediateMesh  # Bow string and nocked arrows.
var _line_material: StandardMaterial3D
var _arrows: int = 3
var _release_time: float = -10.0
var _next_twitch: float = 2.0
var _debug_hold: Dictionary = {}  # See `_ready`.


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if OS.is_debug_build() and arg.begins_with("--dollpitch="):
			view_pitch = float(arg.trim_prefix("--dollpitch="))
	_make_camera()
	_build_body()
	_build_weapon()
	_build_gear()
	_make_effects()
	_yaw = atan2(-facing.x, -facing.z)
	# Debug: hold one attack pose all the time (with `--spin`, to see it from
	# every side), e.g. `-- --spin --bow --hold=draw`.
	if OS.is_debug_build():
		var holds := {"draw": SHOT_DRAW, "release": SHOT_FLICK, "windup": CLEAVE_WINDUP, "strike": CLEAVE_STRIKE,
				"gather": CAST_GATHER, "throw": CAST_THROW}
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--hold="):
				_debug_hold = holds.get(arg.trim_prefix("--hold="), {})


func _process(delta: float) -> void:
	delta = minf(delta, 1.0 / 30.0)
	_time += delta
	_walk_weight = move_toward(_walk_weight, 1.0 if walking else 0.0, delta * 4.0)
	if _walk_weight > 0.0:
		_phase += delta * cycles_per_second * (1.0 - 0.4 * squeeze)
	var s := sin(TAU * _phase)
	if walking and signf(s) != signf(_last_s) and _last_s != 0.0:
		footstep.emit(-1 if _last_s > 0.0 else 1)
	_last_s = s
	if facing.length_squared() > 0.001:
		_yaw = lerp_angle(_yaw, atan2(-facing.x, -facing.z), 1.0 - exp(-TURN_SPEED * delta))
	_root.rotation.y = _yaw
	var sample_to := -1.0
	if not _attack.is_empty():
		_attack_time += delta
		sample_to = _attack_time
		if not _strike_sent and _attack_time >= _attack.windup:
			_strike_sent = true
			strike_started.emit()
		if not _hit_sent and _attack_time >= _attack.windup + _attack.strike * float(_attack.hit_at):
			_hit_sent = true
			if _attack.kind == "shot":
				_release_time = _time
			attack_hit.emit()
		if _attack_time >= _attack.windup + _attack.strike + _attack.follow + _attack.recover:
			_attack = {}
	if _vault_time >= 0.0:
		_vault_time += delta
		if _vault_time >= _vault_length:
			_vault_time = -1.0
	if _press_time >= 0.0:
		_press_time += delta
		if _press_time >= _press_length:
			_press_time = -1.0
	_twitch(delta)
	_pose(delta)
	if sample_to >= 0.0 and not _attack.is_empty() and _attack.kind == "cleave":
		_sample_trail(sample_to)
	_update_trail()
	_update_orb()
	_update_lines()


## Where a skill's projectile leaves, in the doll's world (doll metres from its
## feet; turned with the body): the fireball from the right palm, arrows from
## the bow's grip.
func launch_point(skill: StringName) -> Vector3:
	if skill == &"fireball":
		return _wr[1].global_position + _wr[1].global_basis.y * -0.09
	if _bow_grip != null:
		return _bow_grip.global_position
	return _wr[0].global_position


## Where a doll-world point shows in the doll's picture, in doll metres from the
## feet: x to the right, y up (the sprite's bottom middle is the feet).
func screen_point(p: Vector3) -> Vector2:
	var a := deg_to_rad(view_pitch)
	return Vector2(p.x, p.y * cos(a) - p.z * sin(a) + 0.03)


func play_cleave(windup: float, strike: float, follow: float, recover: float) -> void:
	_start_attack({"kind": "cleave", "windup": windup, "strike": strike, "follow": follow, "recover": recover, "hit_at": 0.6,
			"poses": [CLEAVE_WINDUP, CLEAVE_STRIKE, CLEAVE_FOLLOW]})
	_trail_from = -1.0


func play_cast(gather: float, throw: float, follow: float, recover: float) -> void:
	_start_attack({"kind": "cast", "windup": gather, "strike": throw, "follow": follow, "recover": recover, "hit_at": 0.6,
			"poses": [CAST_GATHER, CAST_THROW, CAST_FOLLOW]})


## Carving a rune (Echo Rune): the cast's gesture without the fireball in the palm.
func play_carve(gather: float, throw: float, follow: float, recover: float) -> void:
	_start_attack({"kind": "carve", "windup": gather, "strike": throw, "follow": follow, "recover": recover, "hit_at": 0.6,
			"poses": [CAST_GATHER, CAST_THROW, CAST_FOLLOW]})


func play_shot(draw: float, hold: float, flick: float, recover: float, arrows: int) -> void:
	_arrows = arrows
	_start_attack({"kind": "shot", "windup": draw, "strike": hold, "follow": flick, "recover": recover, "hit_at": 1.0,
			"poses": [SHOT_DRAW, SHOT_DRAW, SHOT_FLICK]})


func play_vault(duration: float) -> void:
	_vault_time = 0.0
	_vault_length = duration


func is_vaulting() -> bool:
	return _vault_time >= 0.0


func play_press(duration: float, left: bool = false) -> void:
	_press_time = 0.0
	_press_length = duration
	_press_left = left


func is_attacking() -> bool:
	return not _attack.is_empty()


func _start_attack(timings: Dictionary) -> void:
	_attack = timings
	_attack_time = 0.0
	_strike_sent = false
	_hit_sent = false


## The running attack as [weight 0..1, pose].
func _attack_blend() -> Array:
	if not _debug_hold.is_empty():
		return [1.0, _debug_hold]
	if _attack.is_empty():
		return [0.0, {}]
	return _pose_at(_attack_time)


## The attack's pose `t` seconds in: eases into the wind-up pose and holds it a
## moment (anticipation), whips to the strike pose (slow start, fast middle),
## overshoots on to the follow-through, then eases back out.
func _pose_at(t: float) -> Array:
	var poses: Array = _attack.poses
	var windup: float = _attack.windup
	var strike: float = _attack.strike
	var follow: float = _attack.follow
	var recover: float = _attack.recover
	if t < windup:
		var k := clampf(t / (windup * 0.8), 0.0, 1.0)
		return [smoothstep(0.0, 1.0, k), poses[0]]
	t -= windup
	if t < strike:
		var k := t / strike
		return [1.0, _lerp_pose(poses[0], poses[1], k * k * (3.0 - 2.0 * k))]
	t -= strike
	if t < follow:
		var k := t / follow
		return [1.0, _lerp_pose(poses[1], poses[2], 1.0 - pow(1.0 - k, 2.0))]
	t -= follow
	return [1.0 - smoothstep(0.0, 1.0, t / maxf(recover, 0.001)), poses[2]]


func _lerp_pose(a: Dictionary, b: Dictionary, k: float) -> Dictionary:
	var out := {}
	for key in a:
		out[key] = lerpf(a[key], b.get(key, a[key]), k)
	return out


## Everything that moves, every frame. Walking: the legs swing with the knee
## bending on the forward swing and the foot kept near flat; the hips twist
## and sway toward the standing leg; the chest twists back, the arms swing
## opposite the legs with the elbows bending forward; the body dips and
## squashes as each foot lands. Standing: breaths, a slow shift of weight from
## leg to leg, now and then a twitch of the head. Attacks blend toward their
## poses (the cleave takes the legs and body too: it steps into the swing).
func _pose(delta: float) -> void:
	var w := _walk_weight
	var still := 1.0 - w
	var s := sin(TAU * _phase)
	var c := cos(TAU * _phase)
	var short := 1.0 - 0.5 * squeeze
	var vw := 0.0
	if _vault_time >= 0.0:
		vw = sin(PI * smoothstep(0.08, 0.92, clampf(_vault_time / _vault_length, 0.0, 1.0)))
	var pw := 0.0
	if _press_time >= 0.0:
		pw = sin(PI * clampf(_press_time / _press_length, 0.0, 1.0))
	var attack := _attack_blend()
	var aw: float = attack[0]
	var ap: Dictionary = attack[1]
	var lw := aw if ap.has("hip_l") else 0.0  # The attack takes the legs too.
	var shift := sin(TAU * 0.17 * _time) * still  # Standing: weight from leg to leg.

	# Legs.
	var hips := [0.42 * s * w * short, -0.42 * s * w * short]
	var knees := [-(0.12 + 0.95 * maxf(0.0, c)) * w * short - 0.12 * still * maxf(0.0, shift),
			-(0.12 + 0.95 * maxf(0.0, -c)) * w * short - 0.12 * still * maxf(0.0, -shift)]
	var leg_keys := [["hip_l", "knee_l"], ["hip_r", "knee_r"]]
	for i in 2:
		var hip := lerpf(lerpf(hips[i], 1.3, vw), ap.get(leg_keys[i][0], 0.0), lw)
		var knee := lerpf(lerpf(knees[i], -2.0, vw), ap.get(leg_keys[i][1], 0.0), lw)
		_hip[i].rotation = Vector3(hip, 0, 0)
		_kn[i].rotation = Vector3(knee, 0, 0)
		_an[i].rotation = Vector3(-(hip + knee) * 0.8, 0, 0)

	# Body: dips and squashes as a foot lands (legs apart), highest as they pass;
	# an attack drops into it and lunges forward.
	var apart := absf(s) * w * (1.0 - lw)
	var land := pow(apart, 4.0)
	_body.position = Vector3(0, -0.04 * apart + 0.12 * vw - lw * float(ap.get("drop", 0.0)), -lw * float(ap.get("lunge", 0.0)))
	_body.scale = Vector3(1.0 + 0.035 * land, 1.0 - 0.045 * land, 1.0 + 0.035 * land)
	lift = maxf((1.0 - absf(s)) * w, vw)

	# Hips twist with the legs and sway over the standing leg; an attack turns them.
	_pelvis.position = Vector3(0.022 * c * w + 0.03 * shift, HIP_Y, 0)
	var hips_turn := lerpf(0.14 * s * w, ap.get("hips", 0.0), aw)
	_pelvis.rotation = Vector3(0, hips_turn, 0.04 * c * w - 0.03 * shift)

	# Chest: twists back against the hips, leans into the walk, breathes.
	var lean := HUNCH + 0.1 * w + 0.18 * squeeze + 0.3 * vw
	var twist := -0.2 * s * w
	lean = lerpf(lean, HUNCH + float(ap.get("lean", 0.0)), aw)
	twist = lerpf(twist, ap.get("twist", 0.0), aw)
	_spine.rotation = Vector3(-lean, twist, -0.04 * c * w + 0.035 + 0.03 * shift)  # Leaning a touch to the low shoulder.
	_spine.scale = Vector3(1, 1.0 + 0.02 * sin(TAU * 0.3 * _time) * still, 1)

	# Arms swing opposite the legs, the elbow bending forward on the forward
	# swing. A sword arm swings less and holds the blade forward and down; the
	# bow is held by its grip at the left hip, a little out from the leg, lying
	# near flat (front tip a little down, Jacob: more horizontal).
	var armed := (weapon == &"sword" or weapon == &"axe") and not sheathed
	var bow := weapon == &"bow"
	var swing := 0.45 * (1.0 - 0.6 * squeeze)
	var sh_x := [-swing * s * w, swing * s * w * (0.4 if armed else 1.0)]
	var el := [0.25 + 0.45 * maxf(0.0, -s) * w, 0.25 + 0.45 * maxf(0.0, s) * w]
	var sh_z := [0.1, 0.1]
	var wr := [0.0, 0.0]
	if armed:
		sh_x[1] += 0.25
		el[1] = 0.55
		wr[1] = 0.55 if weapon == &"sword" else 0.95  # The long axe rides higher.
	if bow:
		sh_x[0] *= 0.5
		sh_z[0] = 0.25
		el[0] = 0.2
		wr[0] = -0.44  # Turned so the string is on top.
	sh_x[0] = lerpf(sh_x[0], 0.7, vw)
	sh_z[0] = lerpf(sh_z[0], 1.0, vw)
	sh_z[1] = lerpf(sh_z[1], 1.0, vw)
	# Attack poses.
	sh_x[0] = lerpf(sh_x[0], ap.get("sh_l_x", sh_x[0]), aw)
	sh_z[0] = lerpf(sh_z[0], ap.get("sh_l_z", sh_z[0]), aw)
	el[0] = lerpf(el[0], ap.get("el_l", el[0]), aw)
	wr[0] = lerpf(wr[0], ap.get("wr_l", wr[0]), aw)
	sh_x[1] = lerpf(sh_x[1], ap.get("sh_r_x", sh_x[1]), aw)
	sh_z[1] = lerpf(sh_z[1], ap.get("sh_r_z", sh_z[1]), aw)
	el[1] = lerpf(el[1], ap.get("el_r", el[1]), aw)
	wr[1] = lerpf(wr[1], ap.get("wr_r", wr[1]), aw)
	# Pressing: that arm reaches forward.
	var presser := 0 if _press_left else 1
	sh_x[presser] = lerpf(sh_x[presser], 1.4, pw)
	el[presser] = lerpf(el[presser], 0.1, pw)
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		# The forearm lags a little behind the upper arm (springy).
		var el_follow: float = _spring("el%d" % i, el[i], delta, 260.0, 16.0) if aw < 0.01 else el[i]
		if aw >= 0.01:
			_springs["el%d" % i] = Vector2(el[i], 0.0)
		_sh[i].rotation = Vector3(sh_x[i], 0, side * sh_z[i])
		_el[i].rotation = Vector3(el_follow, 0, 0)
		_wr[i].rotation = Vector3(wr[i], 0, 0)

	# Head: nods against the bob (springy), turns a little against the chest,
	# plus any twitch.
	var nod := _spring("nod", 0.06 * apart + 0.1 * squeeze, delta, 140.0, 9.0)
	var tw_y := _spring("tw_y", 0.0, delta, 90.0, 7.0)
	var tw_z := _spring("tw_z", 0.0, delta, 90.0, 7.0)
	_neck.rotation = Vector3(nod + lean * 0.4, -twist * 0.4 + tw_y, tw_z)


## Standing (and now and then walking), the head jerks to one side and settles
## (a kick on its springs): creepy, a bit broken.
func _twitch(delta: float) -> void:
	_next_twitch -= delta
	if _next_twitch > 0.0:
		return
	var still := 1.0 - _walk_weight
	_next_twitch = randf_range(1.2, 3.5) if still > 0.5 else randf_range(5.0, 10.0)
	if not _attack.is_empty():
		return
	var kick := randf_range(5.0, 9.0) * (1.0 if randf() < 0.5 else -1.0)
	var st: Vector2 = _springs.get("tw_y", Vector2.ZERO)
	_springs["tw_y"] = Vector2(st.x, st.y + kick)
	st = _springs.get("tw_z", Vector2.ZERO)
	_springs["tw_z"] = Vector2(st.x, st.y + kick * randf_range(0.3, 0.8))


func _spring(key: String, target: float, delta: float, stiffness: float, damping: float) -> float:
	var st: Vector2 = _springs.get(key, Vector2(target, 0.0))
	st.y += ((target - st.x) * stiffness - st.y * damping) * delta
	st.x += st.y * delta
	_springs[key] = st
	return st.x


## The cleave's blade trail: from where it was sampled last up to `to` (attack
## time), finely (every 1/240 s), puts the sword arm into the attack's pose at
## that moment and records where the blade was, so the trail is a smooth arc
## even though only a few frames pass during the swing. Only from the strike on.
func _sample_trail(to: float) -> void:
	if _blade == null:
		return
	var start: float = _attack.windup - 0.02
	var stop: float = _attack.windup + _attack.strike + _attack.follow
	var from := maxf(_trail_from, start)
	if to <= from or from >= stop:
		_trail_from = to
		return
	var saved := [_pelvis.rotation, _spine.rotation, _sh[1].rotation, _el[1].rotation, _wr[1].rotation, _body.position]
	var t := from
	var end := minf(to, stop)
	while t <= end:
		var ap: Dictionary = _pose_at(t)[1]
		_pelvis.rotation = Vector3(saved[0].x, ap.hips, saved[0].z)
		_spine.rotation = Vector3(-(HUNCH + float(ap.lean)), ap.twist, saved[1].z)
		_sh[1].rotation = Vector3(ap.sh_r_x, 0, ap.sh_r_z)
		_el[1].rotation = Vector3(ap.el_r, 0, 0)
		_wr[1].rotation = Vector3(ap.wr_r, 0, 0)
		_body.position = Vector3(saved[5].x, -float(ap.drop), -float(ap.lunge))
		var xf := _blade.global_transform
		_trail_points.append([_time - (to - t), xf * _trail_a, xf * _trail_b])
		t += 1.0 / 240.0
	_pelvis.rotation = saved[0]
	_spine.rotation = saved[1]
	_sh[1].rotation = saved[2]
	_el[1].rotation = saved[3]
	_wr[1].rotation = saved[4]
	_body.position = saved[5]
	_trail_from = to


## Rebuilds the trail ribbon: newest bits bright and near white, older ones
## warmer and thinner, fading out (the shader dithers the fade).
func _update_trail() -> void:
	while not _trail_points.is_empty() and _time - float(_trail_points[0][0]) > TRAIL_LIFE:
		_trail_points.pop_front()
	_trail_mesh.clear_surfaces()
	if _trail_points.size() < 2:
		return
	_trail_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _trail_material)
	for i in range(1, _trail_points.size()):
		var a: Array = _trail_points[i - 1]
		var b: Array = _trail_points[i]
		var fa := 1.0 - (_time - float(a[0])) / TRAIL_LIFE
		var fb := 1.0 - (_time - float(b[0])) / TRAIL_LIFE
		# The inner edge creeps out toward the tip as it fades: a thinning crescent.
		var ia: Vector3 = (a[1] as Vector3).lerp(a[2], 0.75 * (1.0 - fa))
		var ib: Vector3 = (b[1] as Vector3).lerp(b[2], 0.75 * (1.0 - fb))
		var verts := [ia, a[2], ib, ib, a[2], b[2]]
		var alphas := [fa * 0.5, fa, fb * 0.5, fb * 0.5, fa, fb]
		for v in 6:
			var f: float = alphas[v]
			_trail_mesh.surface_set_color(Color(1.0, lerpf(0.62, 0.97, f), lerpf(0.4, 0.9, f), f))
			_trail_mesh.surface_add_vertex(verts[v])
	_trail_mesh.surface_end()


## The fireball growing in the right palm while gathering (flickering), gone
## when it's thrown. Tech magic (Jacob): a faceted plasma core, and round it
## a cyan wireframe lattice that snaps together in steps and turns.
func _update_orb() -> void:
	var show: bool = not _attack.is_empty() and _attack.kind == "cast" and not _hit_sent
	_orb.visible = show
	_lattice.visible = show
	if show:
		var k := smoothstep(0.0, 1.0, _attack_time / float(_attack.windup))
		_orb.scale = Vector3.ONE * maxf(0.05, k * (1.0 + 0.18 * sin(_time * 47.0)))
		_orb.rotation = Vector3(_time * 3.0, _time * 4.0, 0.0)
		# It flickers like a flame (fire first): its colours swing between
		# yellow-hot and deep orange-red, unevenly.
		var heat := clampf(0.5 + 0.35 * sin(_time * 23.0) + 0.25 * sin(_time * 57.0 + 1.3), 0.0, 1.0)
		var fire := _orb.material_override as ShaderMaterial
		fire.set_shader_parameter("mid_color", Color(0.95, 0.4, 0.08).lerp(Color(1.0, 0.82, 0.35), heat))
		fire.set_shader_parameter("dark_color", Color(0.7, 0.14, 0.04).lerp(Color(0.95, 0.42, 0.1), heat))
		var snap := floorf(k * 4.0) / 4.0  # Snaps together in four steps.
		_lattice.scale = Vector3.ONE * maxf(0.05, snap)
		_lattice.rotation = Vector3(-_time * 2.0, 0.0, _time * 2.6)


## The bow's string (pulled back to the right hand while drawing, quivering
## after the release) and the arrows nocked on it, as 1-pixel lines.
func _update_lines() -> void:
	_lines.clear_surfaces()
	if weapon != &"bow" or _bow_tips.size() < 2:
		return
	var top := _bow_tips[0].global_position
	var bottom := _bow_tips[1].global_position
	var mid := (top + bottom) * 0.5
	var nock := mid
	var held: bool = _debug_hold == SHOT_DRAW
	var drawing: bool = held or (not _attack.is_empty() and _attack.kind == "shot" and not _hit_sent)
	if drawing:
		var pull := 1.0 if held else smoothstep(0.0, 1.0, _attack_time / float(_attack.windup))
		nock = mid.lerp(_wr[1].global_position, pull)
	else:
		var since := _time - _release_time
		if since < 0.3:
			var out := (_bow_grip.global_position - mid).normalized() if _bow_grip != null else Vector3.FORWARD
			nock = mid + out * 0.05 * sin(since * 95.0) * exp(-since * 14.0)
	_lines.surface_begin(Mesh.PRIMITIVE_LINES, _line_material)
	_lines.surface_set_color(STRING_COLOR)
	_lines.surface_add_vertex(top)
	_lines.surface_add_vertex(nock)
	_lines.surface_add_vertex(nock)
	_lines.surface_add_vertex(bottom)
	if drawing and _bow_grip != null:
		var along := (_bow_grip.global_position - nock)
		var spread := (top - bottom).normalized() * 0.035
		for i in _arrows:
			var off := spread * (i - (_arrows - 1) * 0.5)
			_lines.surface_set_color(ARROW_COLOR)
			_lines.surface_add_vertex(nock + off * 0.3)
			_lines.surface_add_vertex(nock + along * 1.35 + off)
	_lines.surface_end()


## The trail ribbon, the palm fireball and the string lines.
func _make_effects() -> void:
	_trail_mesh = ImmediateMesh.new()
	var trail := MeshInstance3D.new()
	trail.mesh = _trail_mesh
	trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(trail)
	_trail_material = ShaderMaterial.new()
	_trail_material.shader = preload("res://shaders/doll_trail.gdshader")

	_lines = ImmediateMesh.new()
	var lines := MeshInstance3D.new()
	lines.mesh = _lines
	add_child(lines)
	_line_material = StandardMaterial3D.new()
	_line_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_line_material.vertex_color_use_as_albedo = true

	_orb = MeshInstance3D.new()
	_orb.mesh = TechFX.facet_mesh(0.075, 0.06, 7)  # Faceted: tech, not a fire ball.
	var fire := ShaderMaterial.new()
	fire.shader = preload("res://shaders/doll.gdshader")
	fire.set_shader_parameter("light_color", Color(1.0, 0.97, 0.75))
	fire.set_shader_parameter("mid_color", Color(1.0, 0.72, 0.25))
	fire.set_shader_parameter("dark_color", Color(0.92, 0.36, 0.1))
	_orb.material_override = fire
	_orb.visible = false
	_wr[1].add_child(_orb)
	_orb.position = Vector3(0, -0.1, -0.03)
	_lattice = MeshInstance3D.new()
	_lattice.mesh = TechFX.lattice_mesh(0.12)
	var cyan := StandardMaterial3D.new()
	cyan.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cyan.albedo_color = TechFX.CYAN
	_lattice.material_override = cyan
	_lattice.visible = false
	_wr[1].add_child(_lattice)
	_lattice.position = _orb.position


## Orthographic camera looking down `VIEW_PITCH`, the feet at the bottom of the picture.
func _make_camera() -> void:
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.size = VIEW_HEIGHT
	cam.near = 0.1
	cam.far = 30.0
	var p := deg_to_rad(view_pitch)
	var up := Vector3(0, cos(p), -sin(p))
	var view := Vector3(0, -sin(p), -cos(p))
	var target := up * (VIEW_HEIGHT * 0.5 - 0.03)
	add_child(cam)
	cam.position = target - view * 10.0
	cam.look_at(target, Vector3.UP)
	cam.current = true


## The body (Jacob's base body, now in 3D; then: dirty, battered, bony): thin
## and creepy but clearly flesh. An oversized bald head with a heavy brow, dark
## eye sockets, cheekbones and a slit mouth; a narrow chest with ribs, sternum
## and collarbones showing, spine bumps and shoulder blades on the back, sharp
## hip bones over a stained, ragged hip cloth; long thin limbs with big knobby
## knees, elbows, wrists and ankles. Every skin part has its own grime, bruises
## and blood spots (doll shader `wear`), grime heavier toward the feet; a
## stitched scar on the chest and the left thigh, a fresh cut on the right upper
## arm, dirty bandages round the left forearm and right shin. Faces -z.
func _build_body() -> void:
	var t: Dictionary = PlaceholderArt.SKIN_TONES[tone % PlaceholderArt.SKIN_TONES.size()]
	var socket := _mat(SOCKET, SOCKET, SOCKET)
	var n := [0.0]  # Seed counter: every skin part wears differently.
	var skin := func(scar: Vector4 = Vector4.ZERO) -> ShaderMaterial:
		n[0] += 1.0
		var m := _worn(t.light, t.skin, t.shade, n[0], scar)
		_skin_mats.append(m)
		return m
	var bone := func() -> ShaderMaterial:
		n[0] += 1.0
		var m := _worn(t.light, t.light, t.skin, n[0])
		_bone_mats.append(m)
		return m
	_root = Node3D.new()
	add_child(_root)
	_body = Node3D.new()
	_root.add_child(_body)

	_pelvis = _joint(_body, Vector3(0, HIP_Y, 0))
	var cloth := _worn(CLOTH, CLOTH_MID, CLOTH_DARK, 90.0)
	_mesh(_pelvis, _cylinder(0.112, 0.128, 0.17), Vector3.ZERO, cloth, Vector3(1, 1, 0.8))
	# Rags hanging off the cloth's lower edge, all different lengths.
	for i in 7:
		var a := TAU * (i + 0.35 * sin(i * 2.7)) / 7.0
		var length := 0.07 + 0.11 * fmod(i * 0.618, 1.0)
		var rag := _mesh(_pelvis, _box(Vector3(0.05, length, 0.012)), Vector3(sin(a) * 0.118, -0.085 - length * 0.5, cos(a) * 0.095), cloth)
		rag.rotation = Vector3(0.12 * cos(a), a, -0.12 * sin(a))
	for side: float in [-1.0, 1.0]:
		_mesh(_pelvis, _sphere(0.026, 0.045), Vector3(0.1 * side, 0.095, -0.05), bone.call())  # Hip bone.

	_spine = _joint(_pelvis, Vector3(0, 0.06, 0))
	_mesh(_spine, _capsule(0.118, 0.5), Vector3(0, 0.23, 0), skin.call(Vector4(-0.06, 0.12, 1.0, -2.6)), Vector3(1, 1, 0.7))
	_mesh(_spine, _sphere(0.125, 0.25), Vector3(0, 0.3, -0.01), skin.call(), Vector3(1.05, 1.0, 0.68))  # Ribcage.
	_mesh(_spine, _capsule(0.012, 0.17), Vector3(0, 0.27, -0.081), bone.call())  # Sternum.
	for k in 6:
		_mesh(_spine, _sphere(0.019, 0.032), Vector3(0, 0.06 + 0.06 * k, 0.082), bone.call())  # Spine bumps.
	for side: float in [-1.0, 1.0]:
		for k in 3:  # Ribs slanting down and out.
			var rib := _mesh(_spine, _capsule(0.011, 0.13), Vector3(0.066 * side, 0.15 + 0.06 * k, -0.067), bone.call())
			rib.rotation = Vector3(0, 0, -side * (PI * 0.5 + 0.35))
		var collar := _mesh(_spine, _capsule(0.014, 0.15), Vector3(0.075 * side, 0.4, -0.045), bone.call())
		collar.rotation = Vector3(0, 0, side * (PI * 0.5 - 0.2))
		_mesh(_spine, _sphere(0.05, 0.09), Vector3(0.065 * side, 0.3, 0.07), bone.call(), Vector3(1, 1, 0.35))  # Shoulder blade.

	_neck = _joint(_spine, Vector3(0, 0.44, -0.035))  # Pushed forward: a slight hunch.
	_mesh(_neck, _capsule(0.034, 0.16), Vector3(0, 0.04, 0), skin.call())
	_head = _joint(_neck, Vector3(0, 0.08, -0.01))
	_mesh(_head, _sphere(0.142, 0.32), Vector3(0, 0.15, -0.01), skin.call())
	_mesh(_head, _sphere(0.07, 0.045), Vector3(0, 0.205, -0.112), bone.call(), Vector3(1.6, 1, 0.6))  # Brow.
	_mesh(_head, _sphere(0.062, 0.1), Vector3(0, 0.035, -0.07), skin.call())  # Narrow jaw.
	_mesh(_head, _box(Vector3(0.06, 0.01, 0.02)), Vector3(0, 0.045, -0.128), socket)  # Mouth.
	for side: float in [-1.0, 1.0]:
		_mesh(_head, _sphere(0.034, 0.055), Vector3(0.055 * side, 0.155, -0.124), socket)  # Eye socket.
		_mesh(_head, _sphere(0.026, 0.04), Vector3(0.075 * side, 0.1, -0.106), bone.call())  # Cheekbone.
		_mesh(_head, _sphere(0.03, 0.07), Vector3(0.14 * side, 0.14, 0.0), skin.call())  # Ear.

	for side: float in [-1.0, 1.0]:
		var right: bool = side > 0.0
		# Uneven: the right shoulder hangs a little lower.
		var sh := _joint(_spine, Vector3(0.162 * side, 0.375 if right else 0.395, 0))
		_mesh(sh, _sphere(0.048, 0.09), Vector3.ZERO, bone.call())
		var upper_scar := Vector4(-0.12, 0.02, 2.0, PI * 0.5) if right else Vector4.ZERO  # A fresh cut.
		_mesh(sh, _capsule(0.034, 0.33), Vector3(0, -0.15, 0), skin.call(upper_scar))
		_mesh(sh, _sphere(0.04, 0.16), Vector3(0, -0.12, -0.008), skin.call())  # Upper arm muscle.
		var el := _joint(sh, Vector3(0, -0.3, 0))
		_mesh(el, _sphere(0.05, 0.095), Vector3.ZERO, bone.call())  # Knobby elbow.
		_mesh(el, _capsule(0.028, 0.29), Vector3(0, -0.14, 0), skin.call())
		_mesh(el, _sphere(0.034, 0.14), Vector3(0, -0.07, 0.004), skin.call())  # Forearm muscle.
		if not right:
			_mesh(el, _cylinder(0.035, 0.037, 0.11), Vector3(0, -0.15, 0), _worn(BANDAGE, BANDAGE_MID, BANDAGE_DARK, 70.0, Vector4.ZERO, 45.0))
		var wr := _joint(el, Vector3(0, -0.28, 0))
		_mesh(wr, _sphere(0.03, 0.05), Vector3.ZERO, bone.call())  # Wrist knob.
		var hand := skin.call() as ShaderMaterial
		_mesh(wr, _sphere(0.04, 0.09), Vector3(0, -0.045, 0), hand, Vector3(0.6, 1, 1))  # Palm.
		for f in 4:  # Fingers, curled in a little.
			_mesh(wr, _capsule(0.009, 0.06), Vector3(-side * 0.004, -0.1, -0.021 + f * 0.014), hand, Vector3.ONE, Vector3(0, 0, side * 0.25))
		_mesh(wr, _capsule(0.009, 0.05), Vector3(-side * 0.008, -0.055, -0.04), hand, Vector3.ONE, Vector3(-0.6, 0, side * 0.3))  # Thumb.
		var hip := _joint(_pelvis, Vector3(0.075 * side, -0.02, 0))
		var thigh_scar := Vector4(-0.25, -0.05, 1.0, PI) if not right else Vector4.ZERO
		_mesh(hip, _capsule(0.05, 0.45), Vector3(0, -0.2, 0), skin.call(thigh_scar))
		_mesh(hip, _sphere(0.062, 0.24), Vector3(0, -0.12, -0.008), skin.call())  # Thigh muscle.
		var kn := _joint(hip, Vector3(0, -0.41, 0))
		_mesh(kn, _sphere(0.062, 0.11), Vector3.ZERO, bone.call())  # Knobby knee.
		_mesh(kn, _capsule(0.037, 0.43), Vector3(0, -0.2, 0), skin.call())
		_mesh(kn, _sphere(0.045, 0.17), Vector3(0, -0.12, 0.018), skin.call())  # Calf.
		if right:
			_mesh(kn, _cylinder(0.046, 0.044, 0.13), Vector3(0, -0.24, 0), _worn(BANDAGE, BANDAGE_MID, BANDAGE_DARK, 71.0, Vector4.ZERO, 45.0))
		var an := _joint(kn, Vector3(0, -0.41, 0))
		_mesh(an, _sphere(0.032, 0.055), Vector3.ZERO, bone.call())  # Ankle knob.
		var foot := skin.call() as ShaderMaterial
		_mesh(an, _capsule(0.036, 0.19), Vector3(0, -0.045, -0.045), foot, Vector3(1.1, 0.8, 1), Vector3(PI * 0.5, 0, 0))  # Foot.
		_mesh(an, _sphere(0.032, 0.06), Vector3(0, -0.05, 0.03), foot)  # Heel.
		for k in 4:  # Toes.
			_mesh(an, _sphere(0.012, 0.022), Vector3((k - 1.5) * 0.017, -0.066, -0.135 - absf(k - 1.2) * -0.004), foot)
		_sh.append(sh)
		_el.append(el)
		_wr.append(wr)
		_hip.append(hip)
		_kn.append(kn)
		_an.append(an)


## A worn material (grime, bruises, blood; `doll.gdshader`), one per part.
func _worn(light: Color, mid: Color, dark: Color, p_seed: float, scar: Vector4 = Vector4.ZERO, stripes: float = 0.0) -> ShaderMaterial:
	var material := (_mat(light, mid, dark) as ShaderMaterial).duplicate() as ShaderMaterial
	material.set_shader_parameter("wear", 1.0)
	material.set_shader_parameter("seed", p_seed)
	material.set_shader_parameter("scar", scar)
	material.set_shader_parameter("stripes", stripes)
	return material


## The stand-in weapon: a plain sword in the right hand (or on the back when
## sheathed), or a bow in the left.
func _build_weapon() -> void:
	if _wr.is_empty():
		return
	for node in _weapon_nodes:
		node.queue_free()
	_weapon_nodes.clear()
	_blade = null
	_bow_grip = null
	_bow_tips.clear()
	if weapon == &"sword" or weapon == &"axe":
		var steel := _mat(BLADE, BLADE_MID, BLADE_DARK)
		var wood := _mat(WOOD, WOOD_MID, WOOD_DARK)
		var holder := Node3D.new()
		if sheathed:
			_spine.add_child(holder)
			holder.position = Vector3(0.0, 0.42, 0.1)
			holder.rotation = Vector3(0, 0, PI - 0.6)
		else:
			_wr[1].add_child(holder)
			holder.position = Vector3(0, -0.05, 0)
		if weapon == &"axe":
			_build_axe(holder, steel, wood)
		else:
			_mesh(holder, _box(Vector3(0.05, 0.68, 0.014)), Vector3(0, -0.44, 0), steel)
			_mesh(holder, _box(Vector3(0.17, 0.03, 0.04)), Vector3(0, -0.09, 0), wood)
			_mesh(holder, _capsule(0.018, 0.14), Vector3(0, 0.0, 0), wood)
			_trail_a = Vector3(0, -0.3, 0)
			_trail_b = Vector3(0, -0.8, 0)
		_weapon_nodes.append(holder)
		if not sheathed:
			_blade = holder
	elif weapon == &"bow":
		var wood := _mat(WOOD, WOOD_MID, WOOD_DARK)
		var holder := Node3D.new()
		_wr[0].add_child(holder)
		holder.position = Vector3(0, -0.05, 0)
		# A recurve about 1.3 m long: two limbs along the hand's z, bulging away
		# from the archer (the hand's -y) and bending back toward them, then the
		# tips flicking away again; the string side (+y) faces the archer when
		# the arm is out front. A darker wrap at the grip.
		_bow_grip = _joint(holder, Vector3.ZERO)
		_mesh(holder, _capsule(0.03, 0.14), Vector3.ZERO, _mat(WOOD_MID, WOOD_DARK, WOOD_DARK), Vector3.ONE, Vector3(PI * 0.5, 0, 0))
		for dir: float in [-1.0, 1.0]:
			var mid := Vector3(0, -0.06, 0.3 * dir)
			var bend := Vector3(0, 0.07, 0.56 * dir)
			var tip := Vector3(0, 0.03, 0.66 * dir)
			_limb(holder, Vector3(0, 0, 0.04 * dir), mid, 0.024, wood)
			_limb(holder, mid, bend, 0.019, wood)
			_limb(holder, bend, tip, 0.015, wood)
			_bow_tips.append(_joint(holder, tip))
		_weapon_nodes.append(holder)


## Recolours the skin and bones to the current `tone` (wear stays on top).
func _apply_tone() -> void:
	var t: Dictionary = PlaceholderArt.SKIN_TONES[tone % PlaceholderArt.SKIN_TONES.size()]
	for m in _skin_mats:
		m.set_shader_parameter("light_color", t.light)
		m.set_shader_parameter("mid_color", t.skin)
		m.set_shader_parameter("dark_color", t.shade)
	for m in _bone_mats:
		m.set_shader_parameter("light_color", t.light)
		m.set_shader_parameter("mid_color", t.light)
		m.set_shader_parameter("dark_color", t.skin)


## The test gear (`gear`), plain shapes on the body's joints, as dirty and
## battered as the body:
## - test_helmet: an iron cap over the top of the head (eyes free), a rim, a
##   ridge front to back, a crest spike and a nose guard.
## - test_chest: a leather jerkin over the chest, shoulder pads riding the
##   shoulders, a strap across front and back, a belt with an iron buckle.
## - test_boots: leather wrapped up to mid-shin (wraps as stripes), a cuff and a
##   covered foot.
func _build_gear() -> void:
	if _sh.is_empty():
		return
	for node in _gear_nodes:
		node.queue_free()
	_gear_nodes.clear()
	var holder := func(parent: Node3D) -> Node3D:
		var node := Node3D.new()
		parent.add_child(node)
		_gear_nodes.append(node)
		return node
	if gear.get("helmet", &"") == &"test_helmet":
		var iron := _gear_mat(IRON, IRON_MID, IRON_DARK, 50.0, RUST)
		var iron_dark := _gear_mat(IRON_DARK, IRON_DARK, IRON_DARK * 0.7, 51.0, RUST)
		var h: Node3D = holder.call(_head)
		var cap := SphereMesh.new()
		cap.radius = 0.162
		cap.height = 0.17
		cap.is_hemisphere = true
		cap.radial_segments = 12
		cap.rings = 4
		_mesh(h, cap, Vector3(0, 0.19, -0.01), iron)
		_mesh(h, _cylinder(0.172, 0.172, 0.034), Vector3(0, 0.198, -0.01), iron_dark)  # Rim.
		_mesh(h, cap, Vector3(0, 0.19, -0.01), iron_dark, Vector3(0.16, 1.2, 1.08))  # Ridge.
		_mesh(h, _cylinder(0.0, 0.026, 0.13), Vector3(0, 0.41, -0.01), iron_dark)  # Crest spike.
		_mesh(h, _box(Vector3(0.026, 0.1, 0.02)), Vector3(0, 0.15, -0.165), iron_dark)  # Nose guard.
	if gear.get("chest", &"") == &"test_chest":
		var leather := _gear_mat(LEATHER, LEATHER_MID, LEATHER_DARK, 52.0)
		var strap := _gear_mat(LEATHER_MID, LEATHER_DARK, LEATHER_DARK, 53.0)
		var c: Node3D = holder.call(_spine)
		_mesh(c, _capsule(0.132, 0.4), Vector3(0, 0.2, 0), leather, Vector3(1, 1, 0.78))
		_mesh(c, _box(Vector3(0.036, 0.46, 0.014)), Vector3(0, 0.2, -0.105), strap, Vector3.ONE, Vector3(0, 0, 0.62))
		_mesh(c, _box(Vector3(0.036, 0.46, 0.014)), Vector3(0, 0.2, 0.105), strap, Vector3.ONE, Vector3(0, 0, -0.62))
		for i in 2:
			var pad: Node3D = holder.call(_sh[i])
			_mesh(pad, _sphere(0.072, 0.1), Vector3(0, 0.0, 0), strap, Vector3(1.1, 0.8, 1.1))
		var b: Node3D = holder.call(_pelvis)
		_mesh(b, _cylinder(0.13, 0.133, 0.045), Vector3(0, 0.07, 0), strap, Vector3(1, 1, 0.82))
		var buckle := _gear_mat(IRON, IRON_MID, IRON_DARK, 54.0, RUST)
		_mesh(b, _box(Vector3(0.045, 0.04, 0.015)), Vector3(0, 0.07, -0.11), buckle)
	if gear.get("boots", &"") == &"test_boots":
		for i in 2:
			var shaft := _gear_mat(LEATHER, LEATHER_MID, LEATHER_DARK, 55.0 + i)
			shaft.set_shader_parameter("stripes", 40.0)
			var plain := _gear_mat(LEATHER_MID, LEATHER_DARK, LEATHER_DARK, 57.0 + i)
			var k: Node3D = holder.call(_kn[i])
			_mesh(k, _cylinder(0.052, 0.047, 0.2), Vector3(0, -0.31, 0), shaft)
			_mesh(k, _cylinder(0.06, 0.058, 0.035), Vector3(0, -0.21, 0), plain)  # Cuff.
			var f: Node3D = holder.call(_an[i])
			_mesh(f, _capsule(0.047, 0.23), Vector3(0, -0.045, -0.05), plain, Vector3.ONE, Vector3(PI * 0.5, 0, 0))


## A worn gear material: the body's grime and blood, but the bruises become
## rust on metal (`stain`) or darker stains on leather.
func _gear_mat(light: Color, mid: Color, dark: Color, p_seed: float, stain: Color = Color(0, 0, 0, 0)) -> ShaderMaterial:
	var m := _worn(light, mid, dark, p_seed)
	m.set_shader_parameter("bruise_color", stain if stain.a > 0.0 else dark * 0.75)
	return m


## The test long axe (in the sword's holder: local -y runs out along the haft):
## a long wooden haft held a third of the way up (so it clears the ground), a bearded iron head near the top with
## the curved edge out to the side (+x) and the beard sweeping back down along
## the haft, a small knob behind. The trail covers only the head.
func _build_axe(holder: Node3D, steel: Material, wood: Material) -> void:
	_mesh(holder, _capsule(0.022, 1.0), Vector3(0, -0.24, 0), wood)
	var iron := _mat(IRON, IRON_MID, IRON_DARK)
	_mesh(holder, _box(Vector3(0.15, 0.12, 0.036)), Vector3(0.07, -0.66, 0), iron)  # Cheek.
	_mesh(holder, _box(Vector3(0.08, 0.2, 0.03)), Vector3(0.09, -0.54, 0), iron, Vector3.ONE, Vector3(0, 0, 0.5))  # Beard.
	_mesh(holder, _box(Vector3(0.04, 0.32, 0.02)), Vector3(0.17, -0.6, 0), steel, Vector3.ONE, Vector3(0, 0, -0.1))  # Edge.
	_mesh(holder, _box(Vector3(0.05, 0.05, 0.045)), Vector3(-0.045, -0.67, 0), iron)  # Knob.
	_trail_a = Vector3(0.04, -0.5, 0)
	_trail_b = Vector3(0.19, -0.76, 0)


## A capsule from `a` to `b` (parent space).
func _limb(parent: Node3D, a: Vector3, b: Vector3, radius: float, material: Material) -> MeshInstance3D:
	var dir := b - a
	var instance := _mesh(parent, _capsule(radius, dir.length() + radius * 2.0), (a + b) * 0.5, material)
	var y := dir.normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	instance.basis = Basis(x, y, x.cross(y))
	return instance


func _joint(parent: Node3D, at: Vector3) -> Node3D:
	var joint := Node3D.new()
	joint.position = at
	parent.add_child(joint)
	return joint


func _mesh(parent: Node3D, mesh: Mesh, at: Vector3, material: Material, size: Vector3 = Vector3.ONE, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	instance.position = at
	instance.scale = size
	instance.rotation = rot
	parent.add_child(instance)
	return instance


func _mat(light: Color, mid: Color, dark: Color) -> ShaderMaterial:
	var key := "%s|%s|%s" % [light, mid, dark]
	if _mats.has(key):
		return _mats[key]
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/doll.gdshader")
	material.set_shader_parameter("light_color", light)
	material.set_shader_parameter("mid_color", mid)
	material.set_shader_parameter("dark_color", dark)
	var outline := ShaderMaterial.new()
	outline.shader = preload("res://shaders/doll_outline.gdshader")
	material.next_pass = outline
	_mats[key] = material
	return material


static func _capsule(radius: float, height: float) -> CapsuleMesh:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	mesh.radial_segments = 16
	mesh.rings = 6
	return mesh


static func _sphere(radius: float, height: float) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = height
	mesh.radial_segments = 18
	mesh.rings = 10
	return mesh


static func _cylinder(top: float, bottom: float, height: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = 16
	mesh.rings = 1
	return mesh


static func _box(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh
