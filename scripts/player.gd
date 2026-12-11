class_name Player
extends Node3D
## The character: a Doll3D (a 3D body drawn as pixels, turning to `facing`)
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

## Life, mana or force field went down (`ff_broke`: the force field just ran out).
## The HUD globes juice on it. `amount` is what was lost.
signal hurt(life_lost: float, ff_lost: float, ff_broke: bool)
signal mana_spent(amount: float)
## Life reached 0 (World plays the death and starts the run again).
signal died
## XP came in (`amount`); a level was reached (`new_level`).
signal xp_gained(amount: float)
signal leveled_up(new_level: int)
## A skill reached a new level (Progression.SKILL_MAX_LEVEL at most).
signal skill_leveled(skill: StringName, new_level: int)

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

## The character's level: opens rows in the skill trees; each level also gives a
## passive point. From XP (`gain_xp`, Progression).
var level: int = 1
## XP into the current level (toward Progression.xp_to_next(level)).
var xp: float = 0.0
## Down at 0 life until World starts the run again (`revive`).
var dead := false
var _hurt_flash := 0.0
## Skill slots (Jacob, 2026-12-11): four, any mix of main and support skills.
## Two are open from the start; the third opens after Act 1's boss, the fourth
## after Act 2's (for now: finishing the act's last zone; `unlock_slots_for_act`).
## Main skills in the slots take turns, one attack each (`active_skill`).
## Set with equip_skill() / unequip_skill(). Debug: `-- --slots=N` opens N.
const SLOTS := 4
const SLOTS_AT_START := 2
var slots: Array[StringName] = [&"", &"", &"", &""]
var slots_open: int = SLOTS_AT_START
var _turn := 0  # Whose turn among the main skills (counts up; wraps by modulo).
## Skill points (Jacob, 2026-12-10): no free points; every second level gives an
## active (main) skill tree point (levels 2, 4, 6 ...), the levels between a
## support point (3, 5, 7 ...). These are only debug extras on top
## (`-- --treepoints=N`); every 100 INT / STR also adds one (Stats). Nothing spends
## support points yet.
var tree_points: int = 0
var support_points: int = 0
## Skill levels (Jacob, 2026-12-11): skill id -> level (1 to
## Progression.SKILL_MAX_LEVEL) and XP toward the next. Kills' XP is shared
## evenly over the equipped skills; a skill keeps its level when taken out.
## Each level is one extra point for that skill's own tree, spent before the
## shared pool (`skill_bonus_points`, `points_free_for`).
var skill_levels: Dictionary = {}
var skill_xp: Dictionary = {}
## Everything the character's stats add up to (passive tree, gear, body parts, buffs).
var stats := Stats.new()
## Current resources (the HUD globes). Start full; capped to the stats' totals when
## those change. No life regen (Jacob); force field regenerates by the flat
## ff_regen stat; mana by the flat mana_regen stat (Jacob: skills cost mana).
var life: float = 0.0
var mana: float = 0.0
var ff: float = 0.0
var _trees: Dictionary = {}  # skill id -> SkillTree
## The body passive tree (ported from ProjectWorldscar): starts at the heart.
var passives := PassiveTree.new()
## Passive tree points: one per level after the first (design doc), no free
## points (Jacob). This is only a debug extra (`-- --passivepoints=N`); every 100
## DEX also adds one (Stats).
var passive_points: int = 0
## The two backpacks (items, limbs) and the two paper dolls (gear, body parts; ProjectWorldscar's
## inventory logic). Mock items for now (MockItems).
var inventory := InventoryGrid.new(10, 4)
## Spare body parts (the Body tab's own backpack).
var limbs := InventoryGrid.new(10, 4)
var gear := Equipment.new(Equipment.GEAR_SLOTS)
var body_parts := Equipment.new(Equipment.BODY_SLOTS)
## 0..1: squeezing through a tight gap (World sets it; the doll hunches and shuffles).
var squeeze: float = 0.0:
	set(value):
		squeeze = value
		if _doll != null:
			_doll.squeeze = value
		# The tall walls would hide the character from the camera behind; draw it on top.
		_update_on_top()
## Under something tall (the bridge's arches; World sets it): draw it on top.
var covered: bool = false:
	set(value):
		if value != covered:
			covered = value
			_update_on_top()
var _in_vault: bool = false
## Which way the character faces on the ground (flat, normalized): its walking
## direction, or toward what it attacks (World and AutoCombat set it). The doll
## turns to match (Doll3D.facing).
var facing := Vector3.FORWARD
## Shrine buffs (ShrineBuffs.Id -> seconds left); their modifiers go into `stats`.
var buffs: Dictionary = {}
## Life Flask (support): how full it is (0..1; kills fill it, World), the heal
## still landing, and the drink's buff time left. `-- --flask=0.9` starts it filled.
signal flask_changed
## The flask was drunk (HudFlask pours it into the life globe, or the mana
## globe for a mana flask); the heal starts after POUR_DELAY, as the blood lands.
signal flask_drunk(to_mana: bool)
var _flask_heal_wait := 0.0
var flask_fill := 0.0
var _flask_heal_left := 0.0
var _flask_heal_rate := 0.0
var _flask_buff_left := 0.0
## Light radius (a stat, Jacob: items and skills can raise it): metres the
## character's own light reaches before the light_radius stat scales it.
var light_radius: float = 11.0
## Multiplies the light radius for things that narrow or widen the sight for a
## while (Jacob: later, low life narrows it). 1 = normal.
var light_scale: float = 1.0
## 0..1: how likely the ground underfoot is wet flesh (World sets it; footsteps
## squelch then). The flesh is drawn by the ground shader, so this is a guess
## from the trail and the corruption.
var flesh_underfoot: float = 0.0
## Warm, like a torch carried along.
const LIGHT_COLOR := Color(1.0, 0.86, 0.68)

var _light: LightSource

var _dust_mesh: QuadMesh
var _puff_mesh: QuadMesh
var _skill: StringName = &""  # The attack playing now.
var _sprite_base_y: float = 0.0
var _vault_tween: Tween

## Vault timing: seconds in the air (with the crouches) and hop height in metres.
const VAULT_TIME := 0.6
const VAULT_HEIGHT := 0.55
## Caps on armour's damage cut and evasion's dodge chance (placeholders).
const ARMOUR_CAP := 0.9
const EVADE_CAP := 0.75

@onready var _sprite: Sprite3D = $Sprite
@onready var _viewport: SubViewport = $DollViewport
@onready var _doll: Doll3D = $DollViewport/Doll
@onready var _shadow: MeshInstance3D = $Shadow


func _ready() -> void:
	MockItems.fill(inventory, limbs, gear, body_parts, [&"sword", &"axe", &"bow", &""][_debug_weapon_index])
	passives.changed.connect(_update_stats)
	gear.changed.connect(_update_stats)
	body_parts.changed.connect(_update_stats)
	_update_stats()
	life = stats.total(&"max_life")
	mana = stats.total(&"max_mana")
	ff = stats.total(&"max_ff")
	stats.changed.connect(_cap_resources)
	var bubble := ForceFieldBubble.new()  # The force field round the character.
	bubble.player = self
	add_child(bubble)
	if OS.is_debug_build():
		_passive_debug()
	# Full detail (the game left pixel art): the doll rendered with anti-aliasing,
	# shown smooth; its size and anti-aliasing come from the quality level.
	add_to_group("quality")
	apply_quality()
	_sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	_sprite.texture = _viewport.get_texture()
	_sprite_base_y = _sprite.position.y
	_shadow.material_override = FX.blob_shadow_material()
	_light = LightSource.new()
	_light.color = LIGHT_COLOR
	_light.flicker = 0.25  # A slight breathing.
	add_child(_light)
	_dust_mesh = _make_dust_mesh(Color(0.45, 0.27, 0.22), 0.14)
	_puff_mesh = _make_dust_mesh(Color(0.95, 0.9, 0.8), 0.1)
	_doll.walking = walking
	_doll.footstep.connect(_on_footstep)
	_doll.attack_hit.connect(_on_attack_hit)
	_doll.strike_started.connect(_on_strike_started)
	# Debug: start with auto-attack on when launched with `-- --auto-cleave`.
	_debug_auto_cleave = OS.is_debug_build() and "--auto-cleave" in OS.get_cmdline_user_args()
	if look == null:
		look = _make_debug_look()
	else:
		_doll.look = look
	look.changed.connect(loadout_changed.emit)
	loadout_changed.connect(_update_sheath)
	gear.changed.connect(_sync_weapon_look)
	_sync_weapon_look()
	if OS.is_debug_build():
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--slots="):
				slots_open = clampi(int(arg.trim_prefix("--slots=")), 1, SLOTS)
	if slots.count(&"") == SLOTS:
		slots[0] = _default_skill()
	if OS.is_debug_build():
		for arg in OS.get_cmdline_user_args():
			if arg.begins_with("--mainskill="):  # Debug: this skill instead of the starting attack in slot 1.
				slots[0] = StringName(arg.trim_prefix("--mainskill="))
	_update_sheath()


## The doll's picture size and anti-aliasing for the quality level (Quality);
## the sprite keeps its size in the world.
func apply_quality() -> void:
	var res := Quality.doll_resolution()
	_viewport.size = Vector2i(res, res)
	_viewport.msaa_3d = Quality.doll_msaa()
	_sprite.pixel_size = Doll3D.SPRITE_PIXEL * Doll3D.RESOLUTION / res
	# Pivot at the feet (bottom of the canvas), so the billboard tilts around them
	# and they stay on the ground.
	_sprite.offset = Vector2(0, res * 0.5)


func _process(delta: float) -> void:
	if not dead:
		_update_flask(delta)
	if _hurt_flash > 0.0:  # Red on a hit, fading.
		_hurt_flash = maxf(0.0, _hurt_flash - delta * 5.0)
		_sprite.modulate = Color(1.0, 1.0 - 0.7 * _hurt_flash, 1.0 - 0.7 * _hurt_flash)
	if dead:
		return
	ff = minf(ff + stats.total(&"ff_regen") * delta, stats.total(&"max_ff"))
	mana = minf(mana + stats.total(&"mana_regen") * delta, stats.total(&"max_mana"))
	for id in buffs.keys():
		buffs[id] -= delta
		if buffs[id] <= 0.0:
			buffs.erase(id)
			_update_stats()
	_doll.facing = facing  # The doll turns to it smoothly.
	_light.radius = light_radius * stats.scale([&"light_radius"]) * light_scale * Mood.light_scale()
	# The shadow tightens a little as the body rises.
	var shadow_scale := 1.0 - 0.12 * _doll.lift - 0.4 * (_sprite.position.y - _sprite_base_y)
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


## Puts a skill in the first free open slot; false if it's already in or every
## open slot is full.
func equip_skill(id: StringName) -> bool:
	if id in slots or SkillCatalog.find(id) == null:
		return false
	for i in slots_open:
		if slots[i] == &"":
			slots[i] = id
			if id == &"echo_rune":
				RuneStoneArt.floor_textures()  # Painted now, not in the first fight (a hitch).
			loadout_changed.emit()
			return true
	return false


## Takes a skill out of its slot.
func unequip_skill(id: StringName) -> void:
	var i := slots.find(id)
	if i >= 0:
		slots[i] = &""
		loadout_changed.emit()


func is_equipped(id: StringName) -> bool:
	return id != &"" and slots.find(id) in range(slots_open)


## Whether a support skill is equipped and can be used right now.
func has_support(id: StringName) -> bool:
	return is_equipped(id) and can_use(SkillCatalog.find(id))


## The equipped main (non-support) skills that can be used right now, in slot order.
func main_skills() -> Array[StringName]:
	var out: Array[StringName] = []
	for i in slots_open:
		var skill := SkillCatalog.find(slots[i])
		if skill != null and not skill.support and can_use(skill):
			out.append(skill.id)
	return out


## The main skill whose turn it is (they take turns, one attack each; Jacob),
## or &"" if none can be used (e.g. after swapping to a weapon none allows).
func active_skill() -> StringName:
	var skills := main_skills()
	return skills[_turn % skills.size()] if not skills.is_empty() else &""


## The skill to use now: the one whose turn it is, or if there isn't mana for
## it the next one that can be paid for (the turn moves to it). Empty: no
## mana for any of them; the character waits for its mana to come back.
func ready_skill() -> StringName:
	var skills := main_skills()
	for step in skills.size():
		var id: StringName = skills[(_turn + step) % skills.size()]
		if can_afford(id):
			_turn += step
			return id
	return &""


## Is there mana for a skill's cost?
func can_afford(id: StringName) -> bool:
	var skill := SkillCatalog.find(id)
	return skill != null and mana >= skill.mana_cost


## Pays a skill's mana cost (false and nothing paid if there isn't enough).
func pay_for(id: StringName) -> bool:
	var skill := SkillCatalog.find(id)
	if skill == null:
		return false
	return skill.mana_cost <= 0.0 or spend_mana(skill.mana_cost)



## Blood leech (Life Flask): a kill's blood reaches the flask.
func drain_blood() -> void:
	if not has_support(&"life_flask") or flask_fill >= 1.0:
		return
	flask_fill = minf(1.0, flask_fill + float(LifeFlaskTree.numbers(skill_tree(&"life_flask")).fill))
	flask_changed.emit()


## Life Flask, each frame: drinks a full flask when life falls under half; lands
## the heal; ends the drink's buffs.
func _update_flask(delta: float) -> void:
	_flask_heal_wait = maxf(0.0, _flask_heal_wait - delta)
	if _flask_heal_left > 0.0 and _flask_heal_wait <= 0.0:
		var heal := minf(_flask_heal_left, _flask_heal_rate * delta)
		_flask_heal_left -= heal
		life = minf(life + heal, stats.total(&"max_life"))
	if _flask_buff_left > 0.0:
		_flask_buff_left -= delta
		if _flask_buff_left <= 0.0:
			stats.set_source("Life Flask", [])
	if flask_fill >= 1.0 and has_support(&"life_flask") and life < stats.total(&"max_life") * LifeFlask.DRINK_BELOW:
		drink_flask()


## Drinks the flask (full or not; debug key F): its heal and its tree's choices.
func drink_flask() -> void:
	var n := LifeFlaskTree.numbers(skill_tree(&"life_flask"))
	flask_fill = 0.0
	flask_changed.emit()
	if n.heal > 0.0:
		_flask_heal_left += n.heal
		_flask_heal_wait = LifeFlask.POUR_DELAY
		_flask_heal_rate = _flask_heal_left / float(n.heal_time)
	if not (n.mods as Array).is_empty():
		stats.set_source("Life Flask", n.mods)
		_flask_buff_left = n.duration
	if n.ff > 0.0:
		ff = minf(ff + float(n.ff), stats.total(&"max_ff"))
	if n.mana > 0.0:
		mana = minf(mana + stats.total(&"max_mana") * float(n.mana), stats.total(&"max_mana"))
	flask_drunk.emit(n.heal <= 0.0 and n.mana > 0.0)
	if is_inside_tree():
		LifeFlask.drink_fx(self)
		Sfx.play(&"spark")

## The next main skill's turn (AutoCombat, after each attack lands).
func next_turn() -> void:
	_turn += 1


## Opens the slots an act's end gives: the third after Act 1, the fourth after
## Act 2 (Jacob: after the act boss; for now the act's last zone).
func unlock_slots_for_act(act: int) -> void:
	var open := mini(SLOTS_AT_START + act, SLOTS)
	if open > slots_open:
		slots_open = open
		loadout_changed.emit()


## If no equipped main skill can be used, the weapon's default skill takes the
## first main skill's slot (or a free one), so the character keeps fighting.
func _ensure_attack() -> void:
	if not main_skills().is_empty():
		return
	var spot := -1
	for i in slots_open:
		var skill := SkillCatalog.find(slots[i])
		if skill != null and not skill.support:
			spot = i
			break
	if spot < 0:
		spot = slots.find(&"")
	if spot < 0 or spot >= slots_open:
		return
	var default := _default_skill()
	var old := slots.find(default)
	if old >= 0:
		slots[old] = &""
	slots[spot] = default
	loadout_changed.emit()


## Echo Rune: the doll carves the rune with a quick cast gesture; at the cut
## `attack_hit(&"echo_rune")` fires and AutoCombat lays the rune.
func carve_rune() -> void:
	_skill = &"echo_rune"
	var cast: float = stats.speed(&"cast_speed")
	_doll.play_carve(EchoRune.CARVE * 0.6 / cast, EchoRune.CARVE * 0.4 / cast, 0.05, EchoRune.RECOVER / cast)


func attack() -> void:
	match active_skill():
		&"fireball":
			fireball()
		&"frost_bloom":
			frost_bloom()
		&"multishot":
			multishot()
		&"cleave":
			cleave()


## Fireball: the doll gathers a fireball in the right palm and throws it; at
## the throw `attack_hit(&"fireball")` fires and AutoCombat launches it.
func fireball() -> void:
	_skill = &"fireball"
	Sfx.play(&"fire_charge", global_position + Vector3(0, 1.2, 0))
	var cast: float = skill_numbers(&"fireball").cast  # Quicker with the tree's and the stats' cast speed.
	_doll.play_cast(Fireball.GATHER / cast, Fireball.THROW / cast, Fireball.FOLLOW / cast, Fireball.RECOVER / cast)


## Frost Bloom: the doll draws a cold rune in the air (the carve gesture, no
## fireball in the palm); at the strike `attack_hit(&"frost_bloom")` fires and
## AutoCombat bursts the nova round the character.
func frost_bloom() -> void:
	_skill = &"frost_bloom"
	Sfx.play(&"spark", global_position + Vector3(0, 1.4, 0))
	var cast: float = skill_numbers(&"frost_bloom").cast
	var gather := FrostBloom.GATHER / cast
	FrostBloomFx.air_rune(ground, ground.to_local(global_position + facing * 0.2 + Vector3(0, 2.7, 0)), gather)  # Above the head.
	_doll.play_carve(gather, FrostBloom.THROW / cast, FrostBloom.FOLLOW / cast, FrostBloom.RECOVER / cast)


## Multishot: the doll draws with the arrows nocked; at the release
## `attack_hit(&"multishot")` fires and AutoCombat launches the arrows.
func multishot() -> void:
	_skill = &"multishot"
	Sfx.play(&"bow_draw", global_position + Vector3(0, 1.2, 0))
	var n := skill_numbers(&"multishot")
	var draw: float = n.draw  # Quicker with the tree's draw speed and attack speed.
	_doll.play_shot(Multishot.DRAW / draw, Multishot.HOLD, Multishot.FLICK / draw, Multishot.RECOVER / draw, int(n.arrows))


## Where a skill's projectile leaves: where the doll's right palm (fireball) or
## bow grip (arrows) shows on screen. The doll is a picture on a billboard, so
## its hand is mapped onto that picture (Doll3D.screen_point) rather than used as
## a true 3D point; the projectile starts on the billboard right over the hand.
func launch_point(skill: StringName) -> Vector3:
	var p := _doll.screen_point(_doll.launch_point(skill)) * Doll3D.WORLD_SCALE
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return global_position + Vector3(p.x, p.y, 0)
	var b := cam.global_basis
	return global_position + b.x * p.x + b.y * p.y


## Frontal cleave: the doll swings the blade (a pixel trail follows its edge);
## at the hit moment `attack_hit` fires.
func cleave() -> void:
	_skill = &"cleave"
	var speed: float = skill_numbers(&"cleave").speed  # Attack speed.
	_doll.play_cleave(Cleave.WINDUP / speed, Cleave.STRIKE / speed, Cleave.FOLLOW / speed, Cleave.RECOVER / speed)


func is_attacking() -> bool:
	return _doll.is_attacking()


## Vaults over something low lying across the road (World calls it as the thing
## reaches the feet; the march keeps its speed). The doll tucks up and the
## sprite hops `height` metres in an arc over `duration` seconds; dust at the
## take-off and the landing.
func vault(duration: float = VAULT_TIME, height: float = VAULT_HEIGHT) -> void:
	if _doll.is_vaulting():
		return
	_doll.play_vault(duration)
	# The billboard leans back toward the camera's view, so the thing being jumped
	# would cut through the legs; draw the character on top while vaulting.
	_in_vault = true
	_update_on_top()
	_puff(global_position + Vector3(0, 0.05, 0.05), 8, _dust_mesh)
	if _vault_tween != null:
		_vault_tween.kill()
	var hop := func(t: float) -> void:
		var k := smoothstep(0.08, 0.92, t)  # Stays on the ground a moment at each end (the crouches).
		_sprite.position.y = _sprite_base_y + height * 4.0 * k * (1.0 - k)
	var land := func() -> void:
		_sprite.position.y = _sprite_base_y
		_in_vault = false
		_update_on_top()
		_puff(global_position + Vector3(0, 0.05, 0.05), 10, _dust_mesh)
	_vault_tween = create_tween()
	_vault_tween.tween_method(hop, 0.0, 1.0, duration)
	_vault_tween.tween_callback(land)


func is_vaulting() -> bool:
	return _doll.is_vaulting()


## Draw the character on top of everything while vaulting, squeezing through a
## gap or under something tall (the walls, the jumped thing, the bridge's
## arches would otherwise hide or cut through it).
func _update_on_top() -> void:
	if _sprite == null:
		return
	var top := _in_vault or squeeze > 0.02 or covered
	_sprite.no_depth_test = top
	_sprite.render_priority = 10 if top else 0


## Gets a shrine buff (its modifiers in ShrineBuffs.MODS, for DURATION) and shows its icon rising over the head.
func add_buff(id: ShrineBuffs.Id) -> void:
	buffs[id] = ShrineBuffs.DURATION
	_update_stats()
	print("Buff: %s (%s) for %d s" % [ShrineBuffs.NAMES[id], ShrineBuffs.EFFECTS[id], ShrineBuffs.DURATION])
	var quad := QuadMesh.new()
	quad.size = Vector2(0.45, 0.45)
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/shrine_screen.gdshader")
	material.set_shader_parameter("popup", 1.0)
	material.set_shader_parameter("icon", int(id))
	material.set_shader_parameter("icon_color", ShrineBuffs.COLORS[id])
	material.render_priority = 11
	var icon := MeshInstance3D.new()
	icon.mesh = quad
	icon.material_override = material
	icon.position = Vector3(0, 1.5, -0.9)
	add_child(icon)
	var tween := icon.create_tween()
	tween.tween_property(icon, "position:y", 2.1, 1.6).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.parallel().tween_method(func(a: float) -> void: material.set_shader_parameter("alpha", a), 1.0, 0.0, 0.6).set_delay(1.0)
	tween.tween_callback(icon.queue_free)


## Reaches out and presses something in front (a chest's panel), with the
## hand on its side (`left` = screen left).
func press(duration: float = 0.8, left: bool = false) -> void:
	_doll.play_press(duration, left)


## A sharp knock to one side (struck by something), shaking back.
func jolt(dir_x: float) -> void:
	var tween := create_tween()
	tween.tween_property(_sprite, "position:x", dir_x * 0.12, 0.05)
	tween.tween_property(_sprite, "position:x", -dir_x * 0.04, 0.08)
	tween.tween_property(_sprite, "position:x", 0.0, 0.1)


func _on_attack_hit() -> void:
	if _skill == &"multishot":
		_puff(launch_point(_skill), 5)  # A little snap of dust off the string.
		Sfx.play(&"bow_release", global_position + Vector3(0, 1.2, 0))
	elif _skill == &"fireball":
		Sfx.play(&"fire_cast", global_position + Vector3(0, 1.2, 0))
	elif _skill == &"frost_bloom":
		Sfx.play(&"fire_burst", global_position, -6.0)  # Placeholder: no ice sound yet.
	elif _skill == &"echo_rune":
		Sfx.play(&"spark", global_position)  # The rune cut into the ground (placeholder sound).
	attack_hit.emit(_skill)


func _on_footstep(side: int) -> void:
	# Feet stand about 0.16 m either side of the centre.
	_puff(global_position + Vector3(0.16 * side, 0.05, 0.05), 6, _dust_mesh)
	Sfx.play(&"step_flesh" if randf() < flesh_underfoot else &"step", global_position + Vector3(0.16 * side, 0.0, 0.0))


## The blade starts its swing (cleave): the whoosh.
func _on_strike_started() -> void:
	if _skill == &"cleave":
		Sfx.play(&"swing", global_position + Vector3(0, 1.0, 0))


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
# 1 = next skin tone, 2 = test gear (helmet, chest, boots) on/off,
# Space = attack (the weapon's skill), 5 = auto-attack on/off, 6 = next test
# weapon (sword, long axe, bow, bare hands). (4 = stop/start is in World.)

const DEBUG_CLEAVE_INTERVAL := 1.5

var _debug_tone: int = 0
var _debug_auto_cleave: bool = false
var _debug_cleave_timer: float = 0.0
## Debug key 6: 0 sword, 1 long axe, 2 bow, 3 bare hands (Fireball). Launch
## with `-- --axe`, `-- --bow` or `-- --bare` to start with one.
var _debug_weapon_index: int = _start_weapon()
## The weapon kind the doll shows (from the worn main hand).
var _weapon_shown: StringName = &"-"


func _make_debug_look() -> CharacterLook:
	var debug_look := CharacterLook.new()
	# Launch with `-- --tone=1` for the other skin tone, `-- --gear` to start in
	# the test gear.
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--tone="):
			_debug_tone = int(arg.trim_prefix("--tone="))
	debug_look.set_body_parts(PlaceholderArt.body_parts(_debug_tone))
	if "--gear" in OS.get_cmdline_user_args():
		var pieces := PlaceholderArt.test_gear()
		for slot: String in ["helmet", "chest", "boots"]:
			debug_look.set_gear(slot, pieces[slot])
	return debug_look


## Tells the doll what to draw (from `look`): skin tone, gear models (each
## gear texture's meta "model"), the weapon. A melee weapon goes on the back
## while the equipped skill doesn't use it (Fireball with a sword or axe), so the
## casting hand is free.
func _update_sheath() -> void:
	var torso: Texture2D = look.body.get("torso") if look != null else null
	_doll.tone = torso.get_meta("tone", 0) if torso != null else 0
	var models: Dictionary[String, StringName] = {}
	for slot: String in ["helmet", "chest", "boots"]:
		var piece: Texture2D = look.slot_visual(slot) if look != null else null
		if piece != null and piece.has_meta("model"):
			models[slot] = StringName(piece.get_meta("model"))
	_doll.gear = models
	var melee := false  # Sheathed while no equipped skill swings the blade.
	for id in main_skills():
		melee = melee or SkillCatalog.find(id).weapon == SkillData.Weapon.MELEE
	_doll.sheathed = weapon_kind() == SkillData.Weapon.MELEE and not melee
	match weapon_kind():
		SkillData.Weapon.MELEE:
			var hand: Texture2D = look.slot_visual("main_hand")
			_doll.weapon = &"axe" if hand.get_meta("model", "") == "axe" else &"sword"
		SkillData.Weapon.BOW:
			_doll.weapon = &"bow"
		_:
			_doll.weapon = &""


## The skill that fits what's in the hands (start, and debug weapon swaps).
func _default_skill() -> StringName:
	match weapon_kind():
		SkillData.Weapon.BOW:
			return &"multishot"
		SkillData.Weapon.MELEE:
			return &"cleave"
	return &"fireball"


## The worn main-hand item shows on the doll (Jacob: loot, 2026-12-10): a sword,
## axe or bow model; a wand or nothing = bare hands (casting). If the equipped
## skill no longer fits the hands, the weapon's default skill is equipped (so
## the character keeps fighting).
func _sync_weapon_look() -> void:
	var item := gear.get_item("main_hand")
	var kind: StringName = item.weapon if item != null else &""
	if kind != _weapon_shown or look.slot_visual("main_hand") == null and kind in [&"sword", &"axe", &"bow"]:
		_weapon_shown = kind
		match kind:
			&"sword":
				look.set_gear("main_hand", PlaceholderArt.test_gear()["main_hand"])
			&"axe":
				look.set_gear("main_hand", PlaceholderArt.test_axe())
			&"bow":
				look.set_gear("main_hand", PlaceholderArt.test_bow())
			_:
				look.set_gear("main_hand", null)
	_ensure_attack()


## The worn weapon's average damage (attack skills scale with it against
## ItemGen.WEAPON_REFERENCE); bare hands or a wand count as the reference.
func weapon_damage() -> float:
	var item := gear.get_item("main_hand")
	if item == null or item.damage == Vector2.ZERO:
		return ItemGen.WEAPON_REFERENCE
	return item.average_damage()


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
			# Helmet, chest and boots on or off; the weapon stays.
			var on := not look.gear.has("helmet")
			var pieces := PlaceholderArt.test_gear()
			for slot: String in ["helmet", "chest", "boots"]:
				look.set_gear(slot, pieces[slot] if on else null)
		KEY_SPACE:
			attack()
		KEY_5:
			_debug_auto_cleave = not _debug_auto_cleave
			_debug_cleave_timer = 0.0
		KEY_8:  # Debug: take a hit (FF first, then life) and spend some mana.
			take_damage(18.0)
			spend_mana(12.0)
		KEY_F:  # Debug: drink the Life Flask now.
			drink_flask()
		KEY_9:  # Debug: fill life and mana.
			life = stats.total(&"max_life")
			mana = stats.total(&"max_mana")
		KEY_6:  # Next test weapon: sword, long axe, bow, bare hands.
			_debug_weapon_index = (_debug_weapon_index + 1) % 4
			var kind: StringName = [&"sword", &"axe", &"bow", &""][_debug_weapon_index]
			if kind == &"":
				gear.unequip("main_hand")
			else:
				gear.equip("main_hand", ItemGen.make(ItemGen.weapon_line(kind), 0, ItemData.Rarity.NORMAL, 1))


## A skill's own tree (built on first use), or null if it has none yet.
func skill_tree(skill: StringName) -> SkillTree:
	if not _trees.has(skill):
		match skill:
			&"fireball":
				_trees[skill] = FireballTree.build()
			&"multishot":
				_trees[skill] = MultishotTree.build()
			&"echo_rune":
				_trees[skill] = EchoRuneTree.build()
			&"life_flask":
				_trees[skill] = LifeFlaskTree.build()
			&"frost_bloom":
				_trees[skill] = FrostBloomTree.build()
			_:
				_trees[skill] = null
		if OS.is_debug_build():
			for arg in OS.get_cmdline_user_args():
				if arg.begins_with("--treepoints="):
					tree_points = int(arg.trim_prefix("--treepoints="))
				if arg.begins_with("--supportpoints="):
					support_points = int(arg.trim_prefix("--supportpoints="))
				if arg.begins_with("--treepath=") and _trees[skill] != null:  # Debug: spend points along a path.
					for id in arg.trim_prefix("--treepath=").split(","):
						if (_trees[skill] as SkillTree).can_add(StringName(id), points_free_for(skill)):
							(_trees[skill] as SkillTree).add_point(StringName(id))
	return _trees[skill]


## Active (main) skill tree points not spent yet (shared by every main skill's
## tree): levels, one per 100 INT, debug extras.
func tree_points_free() -> int:
	return tree_points_total() - _spent_in(false)


## Support skill points not spent yet (shared by every support skill's tree,
## Echo Rune's): levels, one per 100 STR, debug extras.
func support_points_free() -> int:
	return support_points_total() - _spent_in(true)


## Pool points spent in the main skills' trees, or the support skills': what
## each tree spent beyond its own skill-level points.
func _spent_in(support: bool) -> int:
	var spent := 0
	for skill in _trees:
		var data := SkillCatalog.find(skill)
		if _trees[skill] != null and data != null and data.support == support:
			spent += maxi(0, (_trees[skill] as SkillTree).spent() - skill_bonus_points(skill))
	return spent


## Points a skill's tree can still spend: its own skill-level points not used
## yet, then the pool it shares (support points for support skills, else the main pool).
func points_free_for(skill: StringName) -> int:
	var data := SkillCatalog.find(skill)
	var pool := support_points_free() if data != null and data.support else tree_points_free()
	var tree := skill_tree(skill)
	return pool + maxi(0, skill_bonus_points(skill) - (tree.spent() if tree != null else 0))


func points_total_for(skill: StringName) -> int:
	var data := SkillCatalog.find(skill)
	return (support_points_total() if data != null and data.support else tree_points_total()) + skill_bonus_points(skill)


## A skill's level: 0 (new) to Progression.SKILL_MAX_LEVEL.
func skill_level(skill: StringName) -> int:
	return skill_levels.get(skill, 0)


## A skill's own tree points: one per skill level (the design doc's gem level bonus).
func skill_bonus_points(skill: StringName) -> int:
	return skill_level(skill)


## How far a skill is toward its next level (0..1; 1 at the top level).
func skill_xp_ratio(skill: StringName) -> float:
	if skill_level(skill) >= Progression.SKILL_MAX_LEVEL:
		return 1.0
	return float(skill_xp.get(skill, 0.0)) / Progression.skill_xp_to_next(skill_level(skill) + 1)


## Kills' XP shared evenly over the equipped skills (Jacob: supports too).
func _share_skill_xp(amount: float) -> void:
	var equipped: Array[StringName] = []
	for i in slots_open:
		if slots[i] != &"":
			equipped.append(slots[i])
	for skill in equipped:
		gain_skill_xp(skill, amount / equipped.size())


## Gives a skill XP; it levels up (more than once if enough) to the top level.
func gain_skill_xp(skill: StringName, amount: float) -> void:
	var lv := skill_level(skill)
	if lv >= Progression.SKILL_MAX_LEVEL or amount <= 0.0:
		return
	var have: float = skill_xp.get(skill, 0.0) + amount
	while lv < Progression.SKILL_MAX_LEVEL and have >= Progression.skill_xp_to_next(lv + 1):
		have -= Progression.skill_xp_to_next(lv + 1)
		lv += 1
		skill_levels[skill] = lv
		skill_leveled.emit(skill, lv)
	skill_xp[skill] = 0.0 if lv >= Progression.SKILL_MAX_LEVEL else have


## Passive points not spent yet: the pool plus one per 100 DEX.
func passive_points_free() -> int:
	return passive_points_total() - passives.get_spent()


## Every point each pool has had: from levels, attributes and debug extras.
func passive_points_total() -> int:
	return Progression.passive_points(level) + passive_points + stats.points_from(&"dexterity")


func tree_points_total() -> int:
	return Progression.active_points(level) + tree_points + stats.points_from(&"intelligence")


func support_points_total() -> int:
	return Progression.support_points(level) + support_points + stats.points_from(&"strength")


## Hands every source's modifiers to `stats` again (passive tree, gear, body parts, buffs).
func _update_stats() -> void:
	stats.set_source("Passive tree", passives.get_modifiers())
	stats.set_source("Gear", _item_modifiers(gear))
	stats.set_source("Body parts", _item_modifiers(body_parts))
	var buff_mods := []
	for id in buffs:
		buff_mods.append_array(ShrineBuffs.modifiers(id))
	stats.set_source("Shrine buffs", buff_mods)


static func _item_modifiers(worn: Equipment) -> Array:
	var mods := []
	for slot in worn.slots:
		var item: ItemData = worn.get_item(slot.id)
		if item != null:
			for line in item.base_stats:  # The base's armour / evasion / force field, a wand's spell damage.
				mods.append_array(StatText.parse(line))
			for line in item.stats:
				mods.append_array(StatText.parse(line))
	return mods


## A skill's numbers (its tree's, FireballTree / MultishotTree.numbers) with the
## character's stats on top: damage by the skill's damage stats, attack or cast
## speed, projectile speed, area. Cleave has no tree: its numbers come from its constants.
func skill_numbers(skill: StringName) -> Dictionary:
	var n := {}
	match skill:
		&"fireball":
			n = FireballTree.numbers(skill_tree(skill))
			var mult := stats.scale([&"damage", &"spell_damage", &"projectile_damage", &"fire_damage"])
			n.damage *= mult
			n.splash_damage *= mult
			n.splash_radius *= stats.scale([&"area_of_effect"])
			n.speed *= stats.scale([&"projectile_speed"])
			n.cast *= stats.speed(&"cast_speed")
			n["extra"] = roundi(stats.sum(&"projectiles", Stats.Kind.FLAT))  # More fireballs, fanned.
		&"frost_bloom":
			n = FrostBloomTree.numbers(skill_tree(skill))
			n.damage *= stats.scale([&"damage", &"spell_damage", &"cold_damage"])
			n.radius *= stats.scale([&"area_of_effect"])
			n.cast *= stats.speed(&"cast_speed")
		&"multishot":
			n = MultishotTree.numbers(skill_tree(skill))
			n.damage *= weapon_damage() / ItemGen.WEAPON_REFERENCE  # Attack: the bow's damage.
			n.damage *= stats.scale([&"damage", &"ranged_damage", &"projectile_damage", &"bow_damage",
					&"arrow_damage", &"physical_damage"])
			n.speed *= stats.scale([&"projectile_speed"])
			n.draw *= stats.speed(&"attack_speed")
			n.arrows += roundi(stats.sum(&"projectiles", Stats.Kind.FLAT))  # Splitting Draught (Life Flask).
		&"cleave":
			n = {"damage": Cleave.DAMAGE * weapon_damage() / ItemGen.WEAPON_REFERENCE * stats.scale([&"damage", &"melee_damage", &"physical_damage"]),
					"speed": stats.speed(&"attack_speed")}
	return n


## Debug: `-- --passivepoints=N` sets the pool; `-- --passivefill=N` takes N
## nodes at start, always the free one nearest the heart (for render checks).
func _passive_debug() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--passivepoints="):
			passive_points = int(arg.trim_prefix("--passivepoints="))
		if arg.begins_with("--supportpoints="):
			support_points = int(arg.trim_prefix("--supportpoints="))
		if arg.begins_with("--flask="):  # Debug: the Life Flask this full at start.
			flask_fill = float(arg.trim_prefix("--flask="))
		if arg.begins_with("--equip="):  # Debug: skills in the slots at start (comma list).
			for id in arg.trim_prefix("--equip=").split(","):
				equip_skill.call_deferred(StringName(id))
		if arg.begins_with("--support="):  # Debug: a support skill at start.
			equip_skill.call_deferred(StringName(arg.trim_prefix("--support=")))
		if arg.begins_with("--skilllevel="):  # Debug: a skill's level at start (`frost_bloom:5`).
			var parts := arg.trim_prefix("--skilllevel=").split(":")
			skill_levels[StringName(parts[0])] = clampi(int(parts[1]), 0, Progression.SKILL_MAX_LEVEL)
		if arg.begins_with("--xp="):  # Debug: XP at start (levels up, shows the banner).
			gain_xp.call_deferred(float(arg.trim_prefix("--xp=")))
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--passivefill="):
			for i in mini(int(arg.trim_prefix("--passivefill=")), passive_points_free()):
				var best := -1
				var heart: Vector2 = passives.nodes[PassiveTree.HEART].pos
				for node in passives.nodes:
					if passives.can_allocate(node.id) and (best < 0 or node.pos.distance_to(heart) < passives.nodes[best].pos.distance_to(heart)):
						best = node.id
				if best >= 0:
					passives.allocate(best)
	for arg in OS.get_cmdline_user_args():  # `-- --passiveclusters=eye,brain`: take the way there and the whole cluster(s).
		if arg.begins_with("--passiveclusters="):
			for want in arg.trim_prefix("--passiveclusters=").split(","):
				for cluster in passives.clusters:
					if String(cluster.id) == want:
						_take_cluster(cluster)


## Debug: takes the shortest way from the taken nodes to `cluster`, then all of it.
func _take_cluster(cluster: Dictionary) -> void:
	var came := {}
	var open: Array = passives.allocated.keys()
	for id in open:
		came[id] = -1
	var reached := -1
	while not open.is_empty() and reached < 0:
		var id: int = open.pop_front()
		for other in passives.links[id]:
			if not came.has(other):
				came[other] = id
				if other in cluster.nodes:
					reached = other
					break
				open.append(other)
	var path: Array[int] = []
	while reached >= 0 and not passives.allocated.has(reached):
		path.push_front(reached)
		reached = came[reached]
	for id in path:
		if passive_points_free() > 0:
			passives.allocate(id)
	var more := true
	while more:
		more = false
		for id in cluster.nodes:
			if passives.can_allocate(id) and passive_points_free() > 0:
				passives.allocate(id)
				more = true


## A hit: the force field takes it first, the rest goes to life (Jacob: FF is
## hit before life). Nothing kills yet (life stops at 0).
func take_damage(amount: float, attacker_level: int = 0) -> void:
	if dead:
		return
	# Evasion (Jacob: armour and evasion work now): a chance to dodge a
	# monster's hit completely, against its level.
	if attacker_level > 0 and randf() < evade_chance(attacker_level):
		if is_inside_tree() and get_parent() is Node3D:
			DamageNumber.spawn_text(get_parent(), position + Vector3(randf_range(-0.3, 0.3), 1.9, 0), "Evade", DamageNumber.Style.EVADE)
		return
	amount *= 1.0 - armour_reduction(amount)
	var ff_lost := minf(ff, amount)
	var had_ff := ff > 0.0
	ff -= ff_lost
	var life_lost := minf(life, amount - ff_lost)
	life -= life_lost
	hurt.emit(life_lost, ff_lost, had_ff and ff <= 0.0)
	if is_inside_tree():
		_show_hurt(life_lost, ff_lost)
	if life <= 0.0:
		dead = true
		died.emit()



## Armour (PoE style): the share of a physical hit taken off: armour / (armour +
## 10 x the hit), up to ARMOUR_CAP. Better against small hits than big ones.
func armour_reduction(hit: float) -> float:
	var armour := stats.total(&"armour")
	if armour <= 0.0 or hit <= 0.0:
		return 0.0
	return minf(armour / (armour + 10.0 * hit), ARMOUR_CAP)


## Evasion: the chance to dodge a hit from a monster of `attacker_level`:
## evasion / (evasion + 50 x its level), up to EVADE_CAP.
func evade_chance(attacker_level: int) -> float:
	var evasion := stats.total(&"evasion")
	if evasion <= 0.0:
		return 0.0
	return minf(evasion / (evasion + 50.0 * maxi(attacker_level, 1)), EVADE_CAP)


## The hit on the character: it flashes red, numbers pop over its head (red
## for life, blue for force field), a wet thud.
func _show_hurt(life_lost: float, ff_lost: float) -> void:
	if life_lost > 0.0:
		_hurt_flash = 1.0
		Sfx.play(&"flesh_hit", global_position + Vector3(0, 0.8, 0))
	var parent := get_parent() as Node3D
	if parent == null:
		return
	var side := randf_range(-0.3, 0.3)
	if ff_lost > 0.0:
		DamageNumber.spawn(parent, position + Vector3(side - 0.25, 2.1, 0), ff_lost, DamageNumber.Style.SHIELD)
	if life_lost > 0.0:
		DamageNumber.spawn(parent, position + Vector3(side + 0.25, 1.9, 0), life_lost, DamageNumber.Style.HURT)


## Down: it slumps to the ground, dark with blood, which spills round it.
func play_death() -> void:
	var tween := create_tween().set_parallel()
	tween.tween_property(_sprite, "scale", Vector3(1.2, 0.3, 1.0), 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(_sprite, "modulate", Color(0.45, 0.08, 0.06), 0.6)
	var parent := get_parent() as Node3D
	if parent != null:
		FX.spawn_blood_splat(parent, global_position, 1.6)
		FX.spawn_gore(parent, global_position + Vector3(0, 0.6, 0), 1.0)
	Sfx.play(&"gore", global_position + Vector3(0, 0.6, 0))


## A level: a burst of warm sparks up round the character and its light swells.
func _level_burst() -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.8
	p.amount = 60
	p.lifetime = 1.3
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	p.emission_ring_axis = Vector3.UP
	p.emission_ring_radius = 0.8
	p.emission_ring_inner_radius = 0.5
	p.emission_ring_height = 0.1
	p.direction = Vector3.UP
	p.spread = 15.0
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 4.5
	p.gravity = Vector3(0, -1.5, 0)
	p.damping_min = 1.0
	p.damping_max = 2.0
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	var quad := QuadMesh.new()
	quad.size = Vector2(0.16, 0.16)
	quad.material = FX.glow_material(true)
	(quad.material as StandardMaterial3D).vertex_color_use_as_albedo = true
	p.mesh = quad
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.9, 0.6))
	ramp.set_color(1, Color(1.0, 0.35, 0.1, 0.0))
	p.color_ramp = ramp
	p.position = Vector3(0, 0.1, 0)
	add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)
	var base := light_scale
	var tween := create_tween()
	tween.tween_property(self, "light_scale", base * 1.8, 0.15)
	tween.tween_property(self, "light_scale", base, 0.9)
	Sfx.play(&"ui_confirm")


## Back on its feet with everything full (World, after a death).
func revive() -> void:
	dead = false
	_hurt_flash = 0.0
	_sprite.modulate = Color.WHITE
	_sprite.scale = Vector3.ONE
	life = stats.total(&"max_life")
	mana = stats.total(&"max_mana")
	ff = stats.total(&"max_ff")


## XP in: levels up as often as it fills (the points come from the level, see
## Progression.passive_points; rows in the skill trees open by level).
func gain_xp(amount: float) -> void:
	_share_skill_xp(amount)  # Skills level on the same XP, shared (even at the top character level).
	if level >= Progression.MAX_LEVEL or amount <= 0.0:
		return
	xp += amount
	xp_gained.emit(amount)
	while level < Progression.MAX_LEVEL and xp >= Progression.xp_to_next(level):
		xp -= Progression.xp_to_next(level)
		level += 1
		leveled_up.emit(level)
		if is_inside_tree():
			_level_burst()
		loadout_changed.emit()  # Skill rows may have opened.
	if level >= Progression.MAX_LEVEL:
		xp = 0.0


## Spends mana if there is enough; false if not.
func spend_mana(amount: float) -> bool:
	if mana < amount:
		return false
	mana -= amount
	mana_spent.emit(amount)
	return true


## Keeps the current resources within the totals when the stats change.
func _cap_resources() -> void:
	life = minf(life, stats.total(&"max_life"))
	mana = minf(mana, stats.total(&"max_mana"))
	ff = minf(ff, stats.total(&"max_ff"))
