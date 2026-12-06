class_name Player
extends Node3D
## The marching character: a PaperDoll (body parts, gear, cosmetics; animated)
## rendered in a SubViewport and shown on a billboard sprite, plus a blob shadow
## and dust puffs at each footstep. What it looks like lives in `look` (data);
## this node only draws it.

## Emitted when the equipped skill or what's in the hands changes (the skill
## picker refreshes).
signal loadout_changed

## Emitted at the hit moment of an attack: the cleave's strike, or the bow's
## release (the arrows leave), or the fireball's throw. `skill` is &"cleave",
## &"multishot" or &"fireball".
signal attack_hit(skill: StringName)

## Dust puffs are added here so they slide away with the ground (World sets it).
var ground: Node3D

var walking: bool = true:
	set(value):
		walking = value
		if _doll != null:
			_doll.walking = value

## What the character looks like. Change it or swap it; the doll redraws.
var look: CharacterLook:
	set(value):
		look = value
		if _doll != null:
			_doll.look = value

## The character's level: opens rows in the skill trees. Fixed until levelling exists.
var level: int = 1
## The skill AutoCombat uses (a SkillCatalog id). Set with equip_skill().
var equipped_skill: StringName = &""

var _dust_mesh: QuadMesh
var _puff_mesh: QuadMesh
var _swoosh_material: ShaderMaterial
var _skill: StringName = &""  # The attack playing now.

@onready var _sprite: Sprite3D = $Sprite
@onready var _viewport: SubViewport = $DollViewport
@onready var _doll: PaperDoll = $DollViewport/PaperDoll
@onready var _shadow: MeshInstance3D = $Shadow


func _ready() -> void:
	_sprite.texture = _viewport.get_texture()
	# Pivot at the feet (bottom of the canvas), so the billboard tilts around them
	# and they stay on the ground.
	_sprite.offset = Vector2(0, _viewport.size.y * 0.5)
	_shadow.material_override = FX.blob_shadow_material()
	_dust_mesh = _make_dust_mesh(Color(0.45, 0.27, 0.22), 0.14)
	_puff_mesh = _make_dust_mesh(Color(0.95, 0.9, 0.8), 0.1)
	_doll.walking = walking
	_doll.footstep.connect(_on_footstep)
	_doll.attack_hit.connect(_on_attack_hit)
	_doll.strike_started.connect(_spawn_cleave_swoosh)
	_swoosh_material = _make_swoosh_material()
	# Debug: start with auto-attack on when launched with `-- --auto-cleave`.
	_debug_auto_cleave = OS.is_debug_build() and "--auto-cleave" in OS.get_cmdline_user_args()
	if look == null:
		look = _make_debug_look()
	else:
		_doll.look = look
	look.changed.connect(loadout_changed.emit)
	loadout_changed.connect(_update_sheath)
	if equipped_skill == &"":
		equipped_skill = _default_skill()
	_update_sheath()


func _process(delta: float) -> void:
	# The shadow tightens a little as the body rises.
	var shadow_scale := 1.0 - 0.12 * _doll.lift
	_shadow.scale = Vector3(shadow_scale, 1.0, shadow_scale)
	if _debug_auto_cleave:
		_debug_cleave_timer -= delta
		if _debug_cleave_timer <= 0.0:
			_debug_cleave_timer += DEBUG_CLEAVE_INTERVAL
			attack()


## What's in the hands, for skill requirements.
func weapon_kind() -> SkillData.Weapon:
	var weapon: Texture2D = look.slot_visual("main_hand") if look != null else null
	if weapon == null:
		return SkillData.Weapon.ANY  # Bare hands.
	if weapon.get_meta("kind", "") == "bow":
		return SkillData.Weapon.BOW
	return SkillData.Weapon.MELEE


## Can the character use this skill now? Its row must be open (level) and the
## hands must hold what it needs (nothing needed = always).
func can_use(skill: SkillData) -> bool:
	if skill == null or level < SkillCatalog.ROW_LEVELS[skill.row]:
		return false
	return skill.weapon == SkillData.Weapon.ANY or skill.weapon == weapon_kind()


func equip_skill(id: StringName) -> void:
	equipped_skill = id
	loadout_changed.emit()


## The equipped skill if it can be used right now, else &"" (no attacks, e.g.
## after swapping to a weapon the skill doesn't allow).
func active_skill() -> StringName:
	return equipped_skill if can_use(SkillCatalog.find(equipped_skill)) else &""


func attack() -> void:
	match active_skill():
		&"fireball":
			fireball()
		&"multishot":
			multishot()
		&"cleave":
			cleave()


## Fireball: the doll gathers a fireball in the right palm and throws it; at
## the throw `attack_hit(&"fireball")` fires and AutoCombat launches it.
func fireball() -> void:
	_skill = &"fireball"
	_doll.play_cast(Fireball.GATHER, Fireball.THROW, Fireball.FOLLOW, Fireball.RECOVER)


## Multishot: the doll draws with the arrows nocked; at the release
## `attack_hit(&"multishot")` fires and AutoCombat launches the arrows.
func multishot() -> void:
	_skill = &"multishot"
	_doll.play_shot(Multishot.DRAW, Multishot.HOLD, Multishot.FLICK, Multishot.RECOVER, Multishot.ARROWS)


## Where a skill's projectile leaves (arrows: the raised bow; a fireball: the
## throwing hand).
func launch_point(skill: StringName) -> Vector3:
	return global_position + (Fireball.LAUNCH_OFFSET if skill == &"fireball" else Multishot.LAUNCH_OFFSET)


## Frontal cleave: the doll swings (upper body only). When the strike starts, a
## crescent sweeps across the ground in front, right to left with the blade; at
## the hit moment `attack_hit` fires.
func cleave() -> void:
	_skill = &"cleave"
	_doll.play_cleave(Cleave.WINDUP, Cleave.STRIKE, Cleave.FOLLOW, Cleave.RECOVER)


func is_attacking() -> bool:
	return _doll.is_attacking()


func _on_attack_hit() -> void:
	if _skill == &"multishot":
		_puff(launch_point(_skill), 5)  # A little snap of dust off the string.
	attack_hit.emit(_skill)


## A crescent on the ground in front, the size of the cleave's arc. It is
## revealed from its right end to its left end as fast as the blade sweeps, then
## fades. Parented to the player so it stays with the swing.
func _spawn_cleave_swoosh() -> void:
	if _skill != &"cleave":
		return
	var plane := PlaneMesh.new()
	plane.size = Vector2(Cleave.RANGE * 2.0, Cleave.RANGE)
	var swoosh := MeshInstance3D.new()
	swoosh.mesh = plane
	var material := _swoosh_material.duplicate() as ShaderMaterial
	swoosh.material_override = material
	add_child(swoosh)
	swoosh.position = Vector3(0, 0.04, -Cleave.RANGE * 0.5)  # Its near edge sits at the feet.
	var sweep := Cleave.STRIKE + Cleave.FOLLOW * 0.5
	var tween := create_tween()
	tween.tween_method(func(v: float) -> void: material.set_shader_parameter("reveal", v), 0.0, 1.0, sweep)
	tween.tween_method(func(v: float) -> void: material.set_shader_parameter("fade", v), 1.0, 0.0, 0.2) \
			.set_ease(Tween.EASE_IN)
	tween.tween_callback(swoosh.queue_free)


## Pixel crescent: an arc of Cleave.ARC_DEGREES, brightest at its outer edge.
## The shader shows only the part the blade has passed (`reveal` 0..1, from the
## right end), with a bright leading edge, and fades it out (`fade` 1..0).
func _make_swoosh_material() -> ShaderMaterial:
	var w := 96
	var h := 48
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var half := deg_to_rad(Cleave.ARC_DEGREES * 0.5)
	for y in h:
		for x in w:
			var dx := (x + 0.5) - w * 0.5
			var dy := h - (y + 0.5)  # Up the image = away from the character.
			var r := sqrt(dx * dx + dy * dy) / h
			var angle := atan2(dx, dy)  # 0 = straight ahead, negative = left.
			var a := 0.0
			if absf(angle) <= half and r >= 0.5 and r <= 1.0:
				a = smoothstep(0.5, 0.93, r) * (1.0 - smoothstep(0.93, 1.0, r))
				a *= 1.0 - smoothstep(0.75, 1.0, absf(angle) / half)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
uniform sampler2D crescent : source_color, filter_nearest;
uniform vec4 tint : source_color = vec4(1.0, 0.9, 0.82, 1.0);
uniform float half_angle = 1.22;
uniform float reveal = 0.0;
uniform float fade = 1.0;
void fragment() {
	float a = texture(crescent, UV).a;
	vec2 d = vec2((UV.x - 0.5) * 2.0, 1.0 - UV.y);
	float pos = atan(d.x, d.y) / half_angle;  // +1 = right end, -1 = left end.
	float front = 1.0 - 2.0 * reveal;  // The blade's position along the arc.
	float shown = smoothstep(front - 0.05, front + 0.05, pos);
	float edge = 1.0 + 1.5 * (1.0 - smoothstep(0.0, 0.35, pos - front));
	ALBEDO = tint.rgb * a * shown * edge * fade;
}
"""
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("crescent", ImageTexture.create_from_image(img))
	material.set_shader_parameter("half_angle", half)
	return material


func _on_footstep(side: int) -> void:
	# Feet stand about 0.16 m either side of the centre.
	_puff(global_position + Vector3(0.16 * side, 0.05, 0.05), 6, _dust_mesh)


## A small one-shot puff, added to the ground so it slides away with it.
func _puff(at: Vector3, amount: int, mesh: QuadMesh = null) -> void:
	if ground == null:
		return
	var puff := CPUParticles3D.new()
	puff.emitting = false  # Placed first, then started (else a few bits come out at the ground's origin).
	puff.mesh = mesh if mesh != null else _puff_mesh
	puff.one_shot = true
	puff.amount = amount
	puff.lifetime = 0.6
	puff.explosiveness = 0.9
	puff.direction = Vector3(0, 1, 0)
	puff.spread = 70.0
	puff.initial_velocity_min = 0.3
	puff.initial_velocity_max = 0.8
	puff.gravity = Vector3(0, -1.0, 0)
	puff.scale_amount_min = 0.6
	puff.scale_amount_max = 1.2
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.6))
	fade.set_color(1, Color(1, 1, 1, 0))
	puff.color_ramp = fade
	puff.position = ground.to_local(at)
	ground.add_child(puff)
	puff.finished.connect(puff.queue_free)
	puff.emitting = true


func _make_dust_mesh(color: Color, size: float) -> QuadMesh:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.vertex_color_use_as_albedo = true
	material.albedo_color = color
	var mesh := QuadMesh.new()
	mesh.size = Vector2(size, size)
	mesh.material = material
	return mesh


# --- Debug: test looks and the cleave until real items and combat exist ---
# 1 = next skin tone, 2 = test gear on/off, 3 = test wings (back cosmetic) on/off,
# Space = attack (the weapon's skill), 5 = auto-attack on/off, 6 = next test
# weapon (sword, long axe, bow, bare hands). (4 = stop/start is in World.)

const DEBUG_CLEAVE_INTERVAL := 1.5

var _debug_tone: int = 0
var _debug_auto_cleave: bool = false
var _debug_cleave_timer: float = 0.0
## Debug key 6: 0 sword, 1 long axe, 2 bow, 3 bare hands (Fireball). Launch
## with `-- --axe`, `-- --bow` or `-- --bare` to start with one.
var _debug_weapon_index: int = _start_weapon()


func _make_debug_look() -> CharacterLook:
	var debug_look := CharacterLook.new()
	debug_look.set_body_parts(PlaceholderArt.body_parts(_debug_tone))
	debug_look.set_gear("main_hand", _debug_weapon())  # Something to attack with.
	return debug_look


## A melee weapon goes on the back while the equipped skill doesn't use it
## (Fireball with a sword or axe), so the casting hand is free.
func _update_sheath() -> void:
	var skill := SkillCatalog.find(equipped_skill)
	_doll.sheathed = weapon_kind() == SkillData.Weapon.MELEE and skill != null and skill.weapon != SkillData.Weapon.MELEE


## The skill that fits what's in the hands (start, and debug weapon swaps).
func _default_skill() -> StringName:
	match weapon_kind():
		SkillData.Weapon.BOW:
			return &"multishot"
		SkillData.Weapon.MELEE:
			return &"cleave"
	return &"fireball"


func _debug_weapon() -> Texture2D:
	match _debug_weapon_index:
		1:
			return PlaceholderArt.test_axe()
		2:
			return PlaceholderArt.test_bow()
		3:
			return null  # Bare hands.
	return PlaceholderArt.test_gear()["main_hand"]


static func _start_weapon() -> int:
	var args := OS.get_cmdline_user_args()
	if not OS.is_debug_build():
		return 0
	if "--bare" in args:
		return 3
	if "--bow" in args:
		return 2
	return 1 if "--axe" in args else 0


func _unhandled_input(event: InputEvent) -> void:
	if not OS.is_debug_build():
		return
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_1:
			_debug_tone = (_debug_tone + 1) % PlaceholderArt.SKIN_TONES.size()
			look.set_body_parts(PlaceholderArt.body_parts(_debug_tone))
		KEY_2:
			if look.gear.size() <= 1:  # Bare or just the sword: put on the full set.
				look.set_gear_pieces(PlaceholderArt.test_gear())
			else:
				look.clear_gear()
		KEY_3:
			if look.cosmetics.has("back"):
				look.set_cosmetic("back", null)
			else:
				look.set_cosmetic("back", PlaceholderArt.test_wings())
		KEY_SPACE:
			attack()
		KEY_5:
			_debug_auto_cleave = not _debug_auto_cleave
			_debug_cleave_timer = 0.0
		KEY_6:  # Next test weapon: sword, long axe, bow, bare hands.
			_debug_weapon_index = (_debug_weapon_index + 1) % 4
			look.set_gear("main_hand", _debug_weapon())
			if active_skill() == &"":
				equip_skill(_default_skill())  # Debug convenience: keep attacking.
