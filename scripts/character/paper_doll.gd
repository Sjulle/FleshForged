class_name PaperDoll
extends Node2D
## Stacks the character's layers (body parts, gear, cosmetics) on a small rig and
## animates it: walk cycle, breathing when standing, wing flap, the cleave, the
## bow shot, the bare-handed fireball cast.
## Lives in a SubViewport; the Player shows that viewport on its 3D sprite.
##
## The doll is drawn at RENDER_SCALE screen pixels per art pixel, so parts move
## in sub-pixel steps (smooth motion) while the art pixels stay crisp.

## Emitted when a foot lands: -1 left, +1 right.
signal footstep(side: int)
## Emitted when an attack's strike begins (the fast part).
signal strike_started
## Emitted at the hit moment of an attack: deal damage now.
signal attack_hit

## Size of the layer art. The body stands bottom-centre on it.
const CANVAS_SIZE := Vector2i(64, 64)
## The viewport is bigger than the art (VIEW_SIZE art pixels), so a raised or
## extended weapon isn't cut off. The art sits bottom-centre: feet stay at the
## viewport's bottom centre, where the Player's billboard pivots.
const VIEW_SIZE := Vector2i(96, 96)
const ART_OFFSET := Vector2(16, 32)
const RENDER_SCALE := 4

## Rig parts: [parent, pivot in canvas pixels]. Parents come first; a child moves
## with its parent. Pivots match where PlaceholderArt draws the joints.
const RIG := {
	"body": ["", Vector2(32, 64)],  # Feet: squash and stretch.
	"thigh_left": ["body", Vector2(28.5, 47)],  # Hips.
	"shin_left": ["thigh_left", Vector2(28.5, 54.5)],  # Knees.
	"thigh_right": ["body", Vector2(35.5, 47)],
	"shin_right": ["thigh_right", Vector2(35.5, 54.5)],
	"torso": ["body", Vector2(32, 48)],  # Hips: bob and sway.
	"arm_left": ["torso", Vector2(24, 31)],  # Shoulders.
	"forearm_left": ["arm_left", Vector2(24, 39.5)],  # Elbows.
	"hand_left": ["forearm_left", Vector2(24, 49.5)],  # Hands: weapons ride here.
	"arm_right": ["torso", Vector2(40, 31)],
	"forearm_right": ["arm_right", Vector2(40, 39.5)],
	"hand_right": ["forearm_right", Vector2(40, 49.5)],
	"head": ["torso", Vector2(32, 30)],  # Neck.
	"back": ["torso", Vector2(32, 33)],  # Between the shoulder blades.
	"sheath": ["torso", Vector2(37, 28)],  # A weapon carried on the back: its grip.
}

## Canvas cuts, so limbs bend at the joints without separate art. The lower piece
## starts one row early and overlaps the upper one, hiding the seam when it bends.
const THIGH_L := Rect2(0, 0, 32, 55)
const THIGH_R := Rect2(32, 0, 32, 55)
const SHIN_L := Rect2(0, 54, 32, 10)
const SHIN_R := Rect2(32, 54, 32, 10)
const UPPER_ARM := Rect2(0, 0, 64, 40)
const FOREARM := Rect2(0, 39, 64, 25)
const HAND_L := Rect2(0, 39, 32, 25)
const HAND_R := Rect2(32, 39, 32, 25)

## Main-hand weapon art convention: blade pointing up, grip centred here on the
## canvas. The doll puts that grip in the right hand, or the left one if the
## texture's meta "hand" is "left" (a bow).
const MAIN_GRIP := Vector2(43, 48)
## Blade ends, relative to the grip (art pixels, blade pointing up), for the smear.
## A weapon texture can set its own with the metas "smear_base"/"smear_tip"
## (an axe smears only its head).
const BLADE_BASE := Vector2(0, -4)
const BLADE_TIP := Vector2(0, -29)
## Walking carry (low guard): the hand near the right hip, the forearm reaching
## forward (so it looks shorter from behind), the blade pointing forward and a
## little out to the right. Forward is up the screen, so the blade's screen angle
## is about PI (pointing up), and it looks shorter too.
const CARRY_BLADE := PI + 0.75  # Screen angle of the blade (0 = down, PI = up).
const CARRY_FORE := 0.3  # Forearm turned in toward the hip.
## The default carry. A weapon texture can override any key with the meta
## "carry" (a Dictionary): blade = screen angle of the art's up direction,
## fore = forearm turn, front = 1 to draw it behind the body, 0 on top,
## sway = how much it rocks per step, short = extra foreshortening while carried
## (0..1; for a long weapon hanging down and a little forward, so it doesn't
## poke through the ground).
const DEFAULT_CARRY := {
	"blade": CARRY_BLADE, "fore": CARRY_FORE, "front": 1.0, "sway": 0.06, "short": 0.0,
}
## A sheathed weapon (see `sheathed`): its angle on the back (art points up, so
## PI + a bit = blade down to the left, grip up over the right shoulder) and
## where its grip sits on the canvas. A weapon can set its own with the texture
## meta "sheath" (same keys).
const DEFAULT_SHEATH := {"angle": PI + 0.6, "at": Vector2(37, 28)}
## The blade's angle trails the hand on a soft spring, so it feels heavy.
const BLADE_STIFFNESS := 90.0
const BLADE_DAMPING := 9.0

## Layers, bottom first: [source, canvas cut or null for all, rig part]. Source
## "body:<part>" reads CharacterLook.body; "slot:<slot>" reads
## CharacterLook.slot_visual (cosmetic over gear). Seen from behind, so arms sit
## under the chest armour and the back slot (wings, capes) is on top.
const LAYERS := [
	["body:legs", THIGH_L, "thigh_left"], ["body:legs", THIGH_R, "thigh_right"],
	["body:legs", SHIN_L, "shin_left"], ["body:legs", SHIN_R, "shin_right"],
	["slot:boots", SHIN_L, "shin_left"], ["slot:boots", SHIN_R, "shin_right"],
	["body:arm_left", UPPER_ARM, "arm_left"], ["body:arm_right", UPPER_ARM, "arm_right"],
	["body:arm_left", FOREARM, "forearm_left"], ["body:arm_right", FOREARM, "forearm_right"],
	["slot:gloves", HAND_L, "forearm_left"], ["slot:gloves", HAND_R, "forearm_right"],
	["body:torso", null, "torso"], ["slot:chest", null, "torso"],
	["body:head", null, "head"], ["slot:helmet", null, "head"],
	["slot:main_hand", null, "sheath"],  # Shown instead of in the hand when `sheathed`.
	["slot:off_hand", null, "hand_left"], ["slot:main_hand", null, "hand_left"],
	["slot:main_hand", null, "hand_right"],
	["slot:back", null, "back"],
]

## Cleave key poses (upper body). Rotations in radians (in screen space, y down:
## positive turns a hanging limb's lower end to the left); torso_x in art pixels;
## grip = weapon angle relative to the forearm (0 = the blade continues it);
## crouch > 0 squashes the body, < 0 stretches it; front = 1 when the blade is in
## front of the character (drawn behind the body), 0 when beside it (on top).
## A frontal sweep seen from behind: the blade starts pulled back to the right, goes forward (up the screen, over the top) and ends left,
## so arm_r decreases from -1.3 through -PI (pointing forward) to -4.9.
const CLEAVE_WINDUP := {
	"arm_r": -1.3, "fore_r": -0.25, "grip": -0.3, "arm_l": 0.55,
	"torso": 0.16, "torso_x": 1.3, "head": 0.12, "crouch": 1.0, "front": 0.0,
}
const CLEAVE_STRIKE := {
	"arm_r": -4.9, "fore_r": 0.0, "grip": 0.2, "arm_l": -0.15,
	"torso": -0.2, "torso_x": -1.3, "head": -0.1, "crouch": -0.7, "front": 1.0,
}
const CLEAVE_FOLLOW := {
	"arm_r": -5.25, "fore_r": 0.15, "grip": 0.1, "arm_l": -0.1,
	"torso": -0.26, "torso_x": -1.6, "head": -0.14, "crouch": 0.4, "front": 1.0,
}
## How long the smear trail behind the blade lasts (seconds).
const SMEAR_TIME := 0.09

## Bow shot key poses (upper body): the cleave's keys plus fore_l = left forearm
## turn, bow = the bow's screen angle (0 = upright), draw = how far the string is
## pulled to the right hand (0..1), front_l = 1 to draw the bow behind the body.
## Seen from behind: the bow arm reaches forward and up-left (so it looks
## shorter) and the bow stands beside the head; the right elbow goes up and out
## to the right and the forearm slopes down to the cheek (a clear V).
const SHOT_DRAW := {
	"arm_l": PI - 0.55, "fore_l": 0.1, "bow": -0.15, "arm_r": -2.4, "fore_r": 3.6,
	"grip": 0.0, "torso": -0.08, "torso_x": -0.6, "head": -0.05, "crouch": 0.3, "draw": 1.0,
	"front": 1.0, "front_l": 1.0,
}
## Just after the release: the string hand flicks back and out, the bow jumps a little.
const SHOT_RELEASE := {
	"arm_l": PI - 0.45, "fore_l": 0.05, "bow": -0.2, "arm_r": -2.2, "fore_r": 2.9,
	"grip": 0.0, "torso": -0.04, "torso_x": -0.3, "head": -0.02, "crouch": -0.3, "draw": 0.0,
	"front": 1.0, "front_l": 1.0,
}
## Fireball cast key poses (bare hands; same keys as the cleave plus fore_l).
## Gather: the right hand comes up beside the right shoulder, palm up, where the
## fireball grows (visible beside the head); the left arm reaches forward to aim;
## body twisted right and crouched. Throw: the right arm snaps forward (up the
## screen, so it looks shorter) while the left arm pulls back down; the body
## stretches. Follow: a little further, and a small slam.
const CAST_GATHER := {
	"arm_l": PI - 0.4, "fore_l": 0.1, "arm_r": -2.3, "fore_r": -0.84, "grip": 0.0,
	"torso": 0.12, "torso_x": 1.0, "head": 0.06, "crouch": 0.5, "front": 1.0,
}
const CAST_THROW := {
	"arm_l": 0.35, "fore_l": 0.2, "arm_r": -PI, "fore_r": 0.0, "grip": 0.0,
	"torso": -0.15, "torso_x": -1.0, "head": -0.06, "crouch": -0.5, "front": 1.0,
}
const CAST_FOLLOW := {
	"arm_l": 0.45, "fore_l": 0.25, "arm_r": -PI - 0.15, "fore_r": 0.1, "grip": 0.0,
	"torso": -0.2, "torso_x": -1.3, "head": -0.1, "crouch": 0.4, "front": 1.0,
}
## The fireball in the palm (art pixels): full size while gathered.
const ORB_SIZE := 0.5  # Scale of the 16 px fireball texture.

## The bowstring and the nocked arrows (drawn live, art pixels wide).
const STRING_WIDTH := 0.6
const STRING_COLOR := Color(0.88, 0.84, 0.74)
const MAX_NOCKED := 5

var look: CharacterLook:
	set = set_look

var walking: bool = true
## The right-hand weapon is carried on the back (the equipped skill doesn't use
## it, e.g. Fireball with a sword); the right hand is free.
var sheathed: bool = false:
	set(value):
		sheathed = value
		_refresh()
## Walk cycles (two steps) per second.
var cycles_per_second: float = 1.1
## 0..1: how high the body is in its bob right now (the Player shrinks the shadow).
var lift: float = 0.0
## 0..1: squeezing through a tight gap (Player sets it): shorter, slower steps,
## shoulders hunched, arms pulled in tight, body turned a little.
var squeeze: float = 0.0

var _parts: Dictionary[String, Node2D] = {}
var _rest: Dictionary[String, Vector2] = {}
var _layers: Array[Sprite2D] = []
var _springs: Dictionary[String, Vector2] = {}  # x = value, y = velocity.
var _phase: float = 0.0  # Walk cycle position, in cycles.
var _walk_weight: float = 1.0  # Blends between walking (1) and standing (0).
var _time: float = 0.0
var _last_s: float = 0.0
var _attack: Dictionary = {}  # Timings of the running attack; empty = none.
var _attack_time: float = 0.0
var _strike_sent: bool = false
var _hit_sent: bool = false
var _smear: Polygon2D
var _weapon_sprite: Sprite2D
var _weapon_top_z: int = 0
var _carry: Dictionary = DEFAULT_CARRY
var _sheath: Dictionary = DEFAULT_SHEATH
var _bow_sprite: Sprite2D  # The main-hand layer on the left hand (bows).
var _bow_top_z: int = 0
var _left_handed: bool = false  # The main-hand weapon is held in the left hand.
var _string: Line2D
var _nocked: Array[Line2D] = []
var _nock_count: int = 0
var _release_time: float = -10.0
var _right_free: bool = true  # Nothing in the right hand (bare hands or a bow).
var _orb: Sprite2D
var _orb_glow: Sprite2D
var _smear_samples: Array = []  # [time, base, tip] in doll coordinates.
var _vault_time: float = -1.0  # Seconds into the running vault (< 0 = none).
var _vault_length: float = 0.6
var _press_time: float = -1.0  # Seconds into the running press (< 0 = none).
var _press_length: float = 0.8
var _press_left: bool = false  # Pressing with the left hand.


func _ready() -> void:
	scale = Vector2.ONE * RENDER_SCALE
	position = ART_OFFSET * RENDER_SCALE
	for part: String in RIG:
		var parent_name: String = RIG[part][0]
		var pivot: Vector2 = RIG[part][1]
		var node := Node2D.new()
		node.name = part
		if parent_name == "":
			node.position = pivot
			add_child(node)
		else:
			node.position = pivot - (RIG[parent_name][1] as Vector2)
			_parts[parent_name].add_child(node)
		_rest[part] = node.position
		_parts[part] = node

	for i in LAYERS.size():
		var source: String = LAYERS[i][0]
		var part: String = LAYERS[i][2]
		var pivot: Vector2 = RIG[part][1]
		var sprite := Sprite2D.new()
		sprite.centered = false
		sprite.z_index = i * 2  # Even numbers; odd ones are free for in-between.
		if source == "slot:main_hand":
			sprite.offset = -MAIN_GRIP  # Grip in the hand.
			if part == "hand_left":
				_bow_sprite = sprite
				_bow_top_z = sprite.z_index
			elif part == "hand_right":
				_weapon_sprite = sprite
				_weapon_top_z = sprite.z_index
		elif typeof(LAYERS[i][1]) == TYPE_NIL:
			sprite.offset = -pivot
		else:
			var cut: Rect2 = LAYERS[i][1]
			sprite.region_enabled = true
			sprite.region_rect = cut
			sprite.offset = cut.position - pivot
		_parts[part].add_child(sprite)
		_layers.append(sprite)

	_smear = Polygon2D.new()
	_smear.z_index = LAYERS.size() * 2
	add_child(_smear)

	_string = Line2D.new()
	_string.width = STRING_WIDTH
	_string.default_color = STRING_COLOR
	add_child(_string)
	var arrow_colors := Gradient.new()  # Fletching, shaft, head.
	arrow_colors.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
	arrow_colors.offsets = PackedFloat32Array([0.0, 0.18, 0.86])
	arrow_colors.colors = PackedColorArray([Color(0.6, 0.12, 0.12), Color(0.55, 0.38, 0.24), Color(0.75, 0.76, 0.8)])
	for i in MAX_NOCKED:
		var line := Line2D.new()
		line.width = STRING_WIDTH * 1.3
		line.gradient = arrow_colors
		line.visible = false
		add_child(line)
		_nocked.append(line)

	_orb_glow = Sprite2D.new()
	_orb_glow.texture = FX.glow_texture()
	_orb_glow.modulate = Color(1, 1, 1, 0.55)
	_orb_glow.z_index = LAYERS.size() * 2 + 2
	_orb_glow.visible = false
	add_child(_orb_glow)
	_orb = Sprite2D.new()
	_orb.texture = FX.fireball_texture()
	_orb.z_index = LAYERS.size() * 2 + 3
	_orb.visible = false
	add_child(_orb)
	_refresh()


func _process(delta: float) -> void:
	delta = minf(delta, 1.0 / 30.0)  # Keeps the springs stable after a hitch.
	_time += delta
	_walk_weight = move_toward(_walk_weight, 1.0 if walking else 0.0, delta * 4.0)
	if _walk_weight > 0.0:
		_phase += delta * cycles_per_second * (1.0 - 0.4 * squeeze)
	var s := sin(TAU * _phase)
	if walking and signf(s) != signf(_last_s) and _last_s != 0.0:
		footstep.emit(-1 if _last_s > 0.0 else 1)  # The lifted foot just landed.
	_last_s = s
	if not _attack.is_empty():
		_attack_time += delta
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
	_pose(delta)
	_update_smear()


## Plays a cleave on the upper body; the legs keep doing what they were doing.
## Restarts if one is already running.
func play_cleave(windup: float, strike: float, follow: float, recover: float) -> void:
	_start_attack({"kind": "cleave", "windup": windup, "strike": strike, "follow": follow,
			"recover": recover, "hit_at": 0.6})


## Plays a bare-handed fireball cast on the upper body: gather (the fireball
## grows in the right palm), throw (`attack_hit` fires at 60%: the fireball
## leaves), follow-through, recover.
func play_cast(gather: float, throw: float, follow: float, recover: float) -> void:
	_start_attack({"kind": "cast", "windup": gather, "strike": throw, "follow": follow,
			"recover": recover, "hit_at": 0.6})


## Plays a bow shot on the upper body: draw (raise the bow, pull the string to
## the cheek with `arrows` arrows nocked), hold, release (`attack_hit` fires: the
## arrows leave), the string hand flicks back, recover.
func play_shot(draw: float, hold: float, flick: float, recover: float, arrows: int) -> void:
	_nock_count = arrows
	_start_attack({"kind": "shot", "windup": draw, "strike": hold, "follow": flick,
			"recover": recover, "hit_at": 1.0})


## Plays a vault over something low on the whole body, `duration` seconds:
## crouch to spring, both legs tucked up with the arms thrown out for balance
## in the air, a crouch on landing. (Player lifts the whole sprite in an arc.)
## Attacks still play on top.
func play_vault(duration: float) -> void:
	_vault_time = 0.0
	_vault_length = duration


func is_vaulting() -> bool:
	return _vault_time >= 0.0


## Reaches out with the right hand and presses something in front (a chest's
## panel): arm up and forward, a little lean in, then back.
func play_press(duration: float, left: bool = false) -> void:
	_press_time = 0.0
	_press_length = duration
	_press_left = left


func _start_attack(timings: Dictionary) -> void:
	_attack = timings
	_attack_time = 0.0
	_strike_sent = false
	_hit_sent = false


func is_attacking() -> bool:
	return not _attack.is_empty()


func set_look(value: CharacterLook) -> void:
	if look != null and look.changed.is_connected(_refresh):
		look.changed.disconnect(_refresh)
	look = value
	if look != null:
		look.changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	if _layers.is_empty():
		return
	for i in LAYERS.size():
		var source: String = LAYERS[i][0]
		var slot := source.get_slice(":", 1)
		var visual: Texture2D = null
		if look != null:
			if source.begins_with("body:"):
				visual = look.body.get(slot)
			else:
				visual = look.slot_visual(slot)
		if source == "slot:main_hand":
			# Two main-hand layers (one per hand); only the holding hand shows it.
			var left: bool = visual != null and visual.get_meta("hand", "right") == "left"
			var on_back: bool = sheathed and visual != null and not left
			if LAYERS[i][2] == "hand_left":
				_left_handed = left
				if not left:
					visual = null
			elif LAYERS[i][2] == "sheath":
				_sheath = DEFAULT_SHEATH.merged(visual.get_meta("sheath", {}), true) if on_back else DEFAULT_SHEATH
				if not on_back:
					visual = null
			else:
				_carry = DEFAULT_CARRY.merged(visual.get_meta("carry", {}), true) if visual != null else DEFAULT_CARRY
				if left or on_back:
					visual = null
				_right_free = visual == null
		_layers[i].texture = visual


## Places every rig part. Offsets are in art pixels, rotations in radians.
## Everything scales with the walk weight, so stopping eases into the standing
## pose, where only breathing remains.
##
## Overlap: the legs lead, the torso follows a moment later, the arms later still.
## Follow-through: head, forearms and the back slot hang on springs, so they
## overshoot and settle after each step instead of stopping dead. An attack
## blends the upper body toward its own poses on top of all that.
func _pose(delta: float) -> void:
	var w := _walk_weight
	var legs_s := sin(TAU * _phase)
	var torso_s := sin(TAU * (_phase - 0.04))
	var torso_c := cos(TAU * (_phase - 0.04))
	var arms_s := sin(TAU * (_phase - 0.09))

	var attack := _attack_blend()
	var aw: float = attack[0]
	var ap: Dictionary = attack[1]
	var impact: float = attack[2]

	# Vault: vw = how tucked up (0 on the ground, 1 at the top of the jump);
	# vcrouch = the spring at take-off and the crouch on landing.
	var vw := 0.0
	var vcrouch := 0.0
	if _vault_time >= 0.0:
		var vt := clampf(_vault_time / _vault_length, 0.0, 1.0)
		vw = sin(PI * smoothstep(0.08, 0.92, vt))
		vcrouch = exp(-pow(vt / 0.1, 2.0)) + 1.3 * exp(-pow((vt - 1.0) / 0.1, 2.0))
	# Press: pw = how far the hand is out (0..1..0).
	var pw := 0.0
	if _press_time >= 0.0:
		pw = sin(PI * clampf(_press_time / _press_length, 0.0, 1.0))

	# Legs: the stepping leg lifts, the knee bends and the shin swings out and up.
	# Vaulting, both tuck up hard.
	var short := 1.0 - 0.5 * squeeze  # Squeezing: shuffling steps.
	var lift_l := lerpf(maxf(0.0, legs_s) * w * short, 1.0, vw)
	var lift_r := lerpf(maxf(0.0, -legs_s) * w * short, 0.9, vw)
	_set_part("thigh_left", Vector2(0, -1.6 * lift_l - 2.0 * vw), -0.06 * lift_l - 0.1 * vw, Vector2(1, 1.0 - 0.06 * lift_l - 0.1 * vw))
	_set_part("thigh_right", Vector2(0, -1.6 * lift_r - 2.0 * vw), 0.06 * lift_r + 0.1 * vw, Vector2(1, 1.0 - 0.06 * lift_r - 0.1 * vw))
	_set_part("shin_left", Vector2.ZERO, 0.28 * lift_l + 0.35 * vw, Vector2(1, 1.0 - 0.16 * lift_l - 0.15 * vw))
	_set_part("shin_right", Vector2.ZERO, -0.28 * lift_r - 0.35 * vw, Vector2(1, 1.0 - 0.16 * lift_r - 0.15 * vw))

	# Whole body: squash when a foot lands, a little stretch on the way up; the
	# attack crouches into the wind-up, stretches through the strike and slams
	# down on impact.
	var bob := absf(torso_s)  # 0 when a foot lands, 1 mid-step.
	var landing := pow(1.0 - bob, 4.0) * w
	var rise := maxf(0.0, signf(torso_s) * torso_c) * w  # Body moving up.
	var crouch := aw * float(ap.get("crouch", 0.0)) + impact + 1.2 * vcrouch
	_parts["body"].scale = Vector2(
		(1.0 + 0.05 * landing - 0.015 * rise + 0.04 * crouch) * (1.0 - 0.08 * squeeze),
		1.0 - 0.07 * landing + 0.03 * rise - 0.07 * crouch + 0.04 * vw)
	lift = maxf(bob * w, vw)

	# Torso: up mid-step, down on landing, sways toward the standing leg; leans
	# forward over the obstacle when vaulting.
	var breathe := sin(TAU * 0.3 * _time) * (1.0 - w)
	var torso_y := -1.6 * bob * w * short - 1.0 * vw + 1.0 * squeeze
	var torso_rot := lerpf(0.05 * torso_s * w, ap.get("torso", 0.0), aw) + 0.1 * vw + 0.07 * squeeze
	var torso_x := lerpf(0.6 * torso_s * w, ap.get("torso_x", 0.0), aw)
	_set_part("torso", Vector2(torso_x, torso_y), torso_rot, Vector2(1, 1.0 + 0.02 * breathe))

	# Arms swing opposite to the legs: forward = higher, shorter, elbow bent in.
	# The sword arm swings less: it holds the sword in a low guard. With a bow
	# (held in the left hand) or bare hands the right arm swings like the left.
	var free_r := _right_free
	var fwd_l := maxf(0.0, -arms_s) * w
	var fwd_r := maxf(0.0, arms_s) * w * (1.0 if free_r else 0.5) * (1.0 - aw)
	var arm_rot := 0.1 * arms_s * w
	arm_rot *= 1.0 - 0.7 * squeeze  # Squeezing: arms pulled in, hardly swinging.
	var arm_l_rot := lerpf(arm_rot, ap.get("arm_l", 0.0), aw) + 0.7 * vw * (1.0 - aw) - 0.14 * squeeze * (1.0 - aw)  # Thrown out for balance.
	# The sword arm: springy while walking, driven exactly during an attack.
	var arm_r_walk := _spring("arm_r", (1.0 if free_r else 0.5) * arm_rot, delta, 420.0, 22.0)
	var arm_r_rot := lerpf(arm_r_walk, ap.get("arm_r", 0.0), aw) - 0.45 * vw * (1.0 - aw) + 0.12 * squeeze * (1.0 - aw)
	# Pressing: the arm on that side reaches forward.
	var pw_r := 0.0 if _press_left else pw
	var pw_l := pw if _press_left else 0.0
	arm_r_rot = lerpf(arm_r_rot, -2.75, pw_r)
	arm_l_rot = lerpf(arm_l_rot, 2.75, pw_l)
	# Pointing forward (into the screen) an arm looks shorter.
	var reach := maxf(aw, pw_r) * maxf(0.0, -cos(arm_r_rot))
	var reach_l := maxf(aw, pw_l) * maxf(0.0, -cos(arm_l_rot))
	_set_part("arm_left", Vector2(0, -1.5 * fwd_l - 0.8 * squeeze), arm_l_rot, Vector2(1, 1.0 - 0.1 * fwd_l - 0.3 * reach_l))
	_set_part("arm_right", Vector2(0, -1.5 * fwd_r - 0.8 * squeeze), arm_r_rot, Vector2(1, 1.0 - 0.1 * fwd_r - 0.3 * reach))
	# Holding a bow, the left elbow bends in less, so the bow doesn't swing across the hips.
	var bend_l := 0.1 if _left_handed else 0.35
	var fore_l_walk := _follow("forearm_left", -bend_l * fwd_l + torso_rot + arm_l_rot, torso_rot + arm_l_rot, delta)
	var fore_l := lerpf(fore_l_walk, ap.get("fore_l", fore_l_walk), aw)
	if aw > 0.0:
		# Keep the follow spring where the attack holds the forearm, so it doesn't
		# lag behind a raised arm and swing across the body when it lets go.
		_springs["forearm_left"] = Vector2(torso_rot + arm_l_rot + fore_l, 0.0)
	var carry_fore: float = -0.35 * fwd_r if free_r else (_carry.fore as float) + 0.25 * fwd_r
	var fore_r_walk := _follow("forearm_right", carry_fore + torso_rot + arm_r_rot, torso_rot + arm_r_rot, delta)
	var fore_r := lerpf(fore_r_walk, ap.get("fore_r", 0.0), aw)
	fore_r = lerpf(fore_r, 0.1, pw_r)
	var fore_r_short := lerpf(0.0 if free_r else 0.3, 0.25 * reach, aw)  # Reaching forward in the guard.
	_set_part("forearm_left", Vector2.ZERO, fore_l, Vector2(1, 1.0 - 0.12 * fwd_l))
	_set_part("forearm_right", Vector2.ZERO, fore_r, Vector2(1, 1.0 - 0.12 * fwd_r - fore_r_short))

	# The bow (left hand): upright, hanging at the side while walking (on a soft
	# spring, so it sways), raised beside the head for a shot. Its art points up,
	# so the hand turns it to its screen angle whatever the arm does.
	var bow_walk := _spring("bow", -0.12 + 0.08 * arms_s * w, delta, BLADE_STIFFNESS, BLADE_DAMPING)
	var bow_angle := lerpf(bow_walk, ap.get("bow", bow_walk), aw)
	var left_base := torso_rot + arm_l_rot + fore_l
	_set_part("hand_left", Vector2.ZERO, bow_angle - left_base if _left_handed else 0.0, Vector2.ONE)
	if _bow_sprite != null:
		var front_l := aw * float(ap.get("front_l", 0.0))
		_bow_sprite.z_index = -1 if front_l > 0.5 else _bow_top_z

	# The sword. Walking, its screen angle springs toward the carry angle (rocking
	# a little with the steps), so it lags and settles like a heavy thing; in an
	# attack the pose sets it relative to the forearm. The art's blade points up;
	# PI turns it to continue the forearm.
	var hand_base := torso_rot + arm_r_rot + fore_r
	var carry_blade: float = _carry.blade
	var sway: float = _carry.sway
	var blade_walk := _spring("blade", carry_blade + sway * arms_s * w, delta, BLADE_STIFFNESS, BLADE_DAMPING)
	var grip := lerpf(blade_walk - hand_base, ap.get("grip", 0.0), aw)
	var blade := hand_base + grip
	# Pointing forward (up the screen) the blade looks shorter.
	var carry_short: float = _carry.short
	var blade_short := maxf(0.45 * maxf(0.0, -cos(blade)), carry_short * (1.0 - aw))
	_set_part("hand_right", Vector2.ZERO, PI + grip, Vector2(1, 1.0 - blade_short))
	# In front of the character it hides behind the body; beside it, it's on top.
	if _weapon_sprite != null:
		var front := lerpf(_carry.front, ap.get("front", 1.0), aw)
		_weapon_sprite.z_index = -1 if front > 0.5 else _weapon_top_z

	# Head: lags the torso's bob and sway, then catches up with a small wobble.
	var head_y := _follow("head_y", torso_y, torso_y, delta, 140.0, 9.0)
	var head_target := 0.3 * torso_rot + aw * float(ap.get("head", 0.0))
	var head_rot := _follow("head_rot", head_target, torso_rot, delta, 120.0, 8.0)
	_set_part("head", Vector2(0, head_y), head_rot, Vector2.ONE)

	# Wings (or a cape): slow flap, and they trail the torso's sway.
	var flap := sin(TAU * 0.7 * _time)
	var back_rot := _follow("back_rot", torso_rot, torso_rot, delta, 60.0, 5.0)
	_set_part("back", Vector2(0, -0.5 * flap), back_rot, Vector2(1.0 - 0.08 * (0.5 + 0.5 * flap), 1.0))
	# A sheathed weapon rides the torso, still.
	_set_part("sheath", (_sheath.at as Vector2) - (RIG["sheath"][1] as Vector2), _sheath.angle, Vector2.ONE)
	_update_bow(aw, ap)
	_update_orb(aw)


## The running attack as [weight 0..1, pose, impact 0..1].
## Wind-up eases in; the strike whips from the wind-up pose to the strike pose
## (slow start, fast middle); the follow-through overshoots a little further;
## recovery eases back into the walk.
func _attack_blend() -> Array:
	if _attack.is_empty():
		return [0.0, {}, 0.0]
	if _attack.kind == "shot":
		return _shot_blend()
	if _attack.kind == "cast":
		return _cast_blend()
	var t := _attack_time
	if t < _attack.windup:
		return [smoothstep(0.0, _attack.windup, t), _short_way(CLEAVE_WINDUP), 0.0]
	t -= _attack.windup
	if t < _attack.strike:
		var k: float = t / _attack.strike
		k = k * k * (3.0 - 2.0 * k)
		return [1.0, _lerp_pose(CLEAVE_WINDUP, CLEAVE_STRIKE, k), 0.0]
	t -= _attack.strike
	var impact := exp(-t * 16.0)
	if t < _attack.follow:
		var k: float = 1.0 - pow(1.0 - t / _attack.follow, 2.0)
		return [1.0, _lerp_pose(CLEAVE_STRIKE, CLEAVE_FOLLOW, k), impact]
	t -= _attack.follow
	# Same arm angle one full turn later, so the arm drops back down to the walk
	# instead of swinging back over the top.
	var settle := CLEAVE_FOLLOW.duplicate()
	settle["arm_r"] = settle["arm_r"] + TAU
	return [1.0 - smoothstep(0.0, _attack.recover, t), _short_way(settle), impact]


## The fireball cast as [weight, pose, impact]: ease into the gather, whip
## through the throw, overshoot a little, ease back into the walk.
func _cast_blend() -> Array:
	var t := _attack_time
	if t < _attack.windup:
		return [smoothstep(0.0, _attack.windup, t), CAST_GATHER, 0.0]
	t -= _attack.windup
	if t < _attack.strike:
		var k: float = t / _attack.strike
		k = k * k * (3.0 - 2.0 * k)
		return [1.0, _lerp_pose(CAST_GATHER, CAST_THROW, k), 0.0]
	t -= _attack.strike
	var impact := 0.6 * exp(-t * 16.0)
	if t < _attack.follow:
		var k: float = 1.0 - pow(1.0 - t / _attack.follow, 2.0)
		return [1.0, _lerp_pose(CAST_THROW, CAST_FOLLOW, k), impact]
	t -= _attack.follow
	return [1.0 - smoothstep(0.0, _attack.recover, t), CAST_FOLLOW, impact]


## The bow shot as [weight, pose, impact]: ease into the draw, hold with a small
## tremble, snap to the release pose, ease back into the walk.
func _shot_blend() -> Array:
	var t := _attack_time
	if t < _attack.windup:
		return [smoothstep(0.0, _attack.windup, t), SHOT_DRAW, 0.0]
	t -= _attack.windup
	if t < _attack.strike:
		var tremble := SHOT_DRAW.duplicate()
		tremble["arm_l"] = tremble["arm_l"] + 0.015 * sin(t * 90.0)
		return [1.0, tremble, 0.0]
	t -= _attack.strike
	var impact := 0.35 * exp(-t * 16.0)
	if t < _attack.follow:
		var k: float = 1.0 - pow(1.0 - t / _attack.follow, 2.0)
		return [1.0, _lerp_pose(SHOT_DRAW, SHOT_RELEASE, k), impact]
	t -= _attack.follow
	return [1.0 - smoothstep(0.0, _attack.recover, t), SHOT_RELEASE, impact]


## The pose with its grip moved by whole turns so the blade's screen angle is
## within half a turn of the carry angle: blending between the carry and the
## pose then turns the blade the short way, not round through the body.
## (The sword's forward carry needs one turn on the wind-up; the axe hanging
## down needs none.)
func _short_way(pose: Dictionary) -> Dictionary:
	var blade: float = pose.torso + pose.arm_r + pose.fore_r + pose.grip
	var turns := roundf(((_carry.blade as float) - blade) / TAU)
	if turns == 0.0:
		return pose
	var out := pose.duplicate()
	out["grip"] = pose.grip + turns * TAU
	return out


func _lerp_pose(a: Dictionary, b: Dictionary, k: float) -> Dictionary:
	var out := {}
	for key in a:
		out[key] = lerpf(a[key], b[key], k)
	return out


## A bright trail behind the blade during the strike and follow-through: a ribbon
## between the recent blade positions, fading toward the oldest.
func _update_smear() -> void:
	var t := _attack_time
	var swinging: bool = not _attack.is_empty() and _attack.kind == "cleave" and t >= _attack.windup \
			and t < _attack.windup + _attack.strike + _attack.follow
	var weapon: Texture2D = look.slot_visual("main_hand") if look != null else null
	if swinging and weapon != null:
		var hand := _parts["hand_right"]
		var base: Vector2 = weapon.get_meta("smear_base", BLADE_BASE)
		var tip: Vector2 = weapon.get_meta("smear_tip", BLADE_TIP)
		_smear_samples.append([_time, to_local(hand.to_global(base)), to_local(hand.to_global(tip))])
	while not _smear_samples.is_empty() and _time - (_smear_samples[0][0] as float) > SMEAR_TIME:
		_smear_samples.pop_front()
	if _smear_samples.size() < 2:
		_smear.polygon = PackedVector2Array()
		return
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	var n := _smear_samples.size()
	for i in n:  # Tips, oldest to newest...
		points.append(_smear_samples[i][2])
		colors.append(_smear_color(float(i) / (n - 1)))
	for i in range(n - 1, -1, -1):  # ...then the blade bases back.
		points.append(_smear_samples[i][1])
		colors.append(_smear_color(float(i) / (n - 1)) * Color(1, 1, 1, 0.4))
	_smear.polygon = points
	_smear.vertex_colors = colors


## The bowstring, drawn live: tip to tip, pulled back to the right hand while
## drawing, with a quick decaying wobble after the release. While drawing, the
## nocked arrows (fanned a little) run from the string hand past the bow.
func _update_bow(aw: float, ap: Dictionary) -> void:
	for line in _nocked:
		line.visible = false
	var weapon: Texture2D = _bow_sprite.texture if _bow_sprite != null else null
	_string.visible = weapon != null
	if weapon == null:
		return
	var hand := _parts["hand_left"]
	var top := to_local(hand.to_global(weapon.get_meta("string_top", Vector2.ZERO)))
	var bottom := to_local(hand.to_global(weapon.get_meta("string_bottom", Vector2.ZERO)))
	var drawing: bool = not _attack.is_empty() and _attack.kind == "shot" and not _hit_sent
	var pull := smoothstep(0.35, 1.0, aw) * float(ap.get("draw", 0.0)) if drawing else 0.0
	var nock := ((top + bottom) * 0.5).lerp(to_local(_parts["hand_right"].global_position), pull)
	var since := _time - _release_time
	if since < 0.4:  # Twang.
		nock += (bottom - top).orthogonal().normalized() * 1.2 * exp(-since * 10.0) * sin(since * 70.0)
	_string.points = PackedVector2Array([top, nock, bottom])
	_string.z_index = _bow_sprite.z_index + 1
	if not drawing:
		return
	var to_bow := to_local(hand.global_position) - nock
	var dir := to_bow.normalized() if to_bow.length() > 0.01 else Vector2.UP
	var length := to_bow.length() + 4.0  # The heads stick out past the bow.
	var shown := mini(_nock_count, MAX_NOCKED)
	for i in shown:
		var line := _nocked[i]
		var spread := (i - (shown - 1) * 0.5) * 0.12
		line.points = PackedVector2Array([nock, nock + dir.rotated(spread) * length])
		line.modulate.a = smoothstep(0.15, 0.5, aw)
		line.z_index = _string.z_index
		line.visible = true


## The fireball in the right palm while casting: grows through the gather,
## flickers, gone once thrown (the 3D fireball takes over).
func _update_orb(aw: float) -> void:
	var casting: bool = not _attack.is_empty() and _attack.kind == "cast" and not _hit_sent
	_orb.visible = casting and aw > 0.05
	_orb_glow.visible = _orb.visible
	if not _orb.visible:
		return
	var charge := smoothstep(0.15, 1.0, aw) if _attack_time < _attack.windup else 1.0
	var flicker := 1.0 + 0.12 * sin(_time * 37.0) + 0.06 * sin(_time * 91.0)
	var size := ORB_SIZE * (0.25 + 0.75 * charge) * flicker
	var at := to_local(_parts["hand_right"].global_position) + Vector2(0, -2.5)  # Just above the palm.
	_orb.position = at
	_orb.scale = Vector2.ONE * size
	_orb.rotation = 0.3 * sin(_time * 23.0)
	_orb_glow.position = at
	# The glow texture is 64 px; about 2.2 fireballs wide.
	_orb_glow.scale = Vector2.ONE * size * 16.0 * 2.2 / 64.0


func _smear_color(newness: float) -> Color:
	return Color(1.0, 0.95, 0.88, 0.85 * newness)


## A part that trails its parent: springs toward `target` (in the parent's
## parent's frame) and returns the offset relative to `parent_value`.
func _follow(key: String, target: float, parent_value: float, delta: float,
		stiffness: float = 160.0, damping: float = 10.0) -> float:
	return _spring(key, target, delta, stiffness, damping) - parent_value


## A damped spring (underdamped, so it overshoots a little). Returns the value.
func _spring(key: String, target: float, delta: float, stiffness: float, damping: float) -> float:
	var state: Vector2 = _springs.get(key, Vector2(target, 0.0))
	state.y += (stiffness * (target - state.x) - damping * state.y) * delta
	state.x += state.y * delta
	_springs[key] = state
	return state.x


func _set_part(part: String, offset: Vector2, rot: float, part_scale: Vector2) -> void:
	var node := _parts[part]
	node.position = _rest[part] + offset
	node.rotation = rot
	node.scale = part_scale
