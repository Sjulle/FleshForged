class_name LifeFlask
extends RefCounted
## Life Flask (support skill, DEX; Jacob 2026-12-11): no cooldown, no spamming.
## Blood leech: every kill drains the enemy's blood into the flask (a red wisp
## flies in; World) and fills FILL_PER_KILL of it. Only a full flask can be
## drunk; the character drinks it when life falls under DRINK_BELOW (Player).
## Deliberately poor at healing; its tree (LifeFlaskTree) grows it or swaps the
## heal for a buff. Numbers are placeholders.

const FILL_PER_KILL := 0.1  # 10 kills to fill.
const DRINK_BELOW := 0.5  # Of maximum life.
const HEAL := 20.0
const HEAL_TIME := 2.0  # The heal lands over this long.
const BUFF_TIME := 4.0  # A choice's buff lasts this long.
const COLOR := Color(0.85, 0.08, 0.06)
## The HUD flask tips over and pours; the heal starts as the blood lands.
const POUR_DELAY := 0.45


## The drink: a red flash of light and a ring of blood mist round the character.
static func drink_fx(player: Node3D) -> void:
	var parent := player.get_parent() as Node3D
	if parent == null:
		return
	LightSource.flash(parent, player.position + Vector3(0, 1.0, 0), 4.0, COLOR, 0.5)
	var mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(2.0, 2.0)
	mesh.mesh = plane
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_texture = RuneStoneArt.ring_texture()
	mat.albedo_color = COLOR
	mesh.material_override = mat
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.position = player.position + Vector3(0, 0.05, 0)
	mesh.scale = Vector3.ONE * 1.6
	parent.add_child(mesh)
	var tween := mesh.create_tween().set_parallel()
	tween.tween_property(mesh, "scale", Vector3.ONE * 0.3, 0.45).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(mat, "albedo_color", Color(COLOR, 0.0), 0.45).set_delay(0.1)
	tween.chain().tween_callback(mesh.queue_free)
