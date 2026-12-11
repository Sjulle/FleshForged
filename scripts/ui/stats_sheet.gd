class_name StatsSheet
extends PanelContainer
## The stats sheet (Stats button on the inventory's top bar): every stat's
## total and where it comes from, the tree points the attributes give, and
## the stats nothing reads yet. Rebuilt when the stats change while it shows.

const BONE := SkillPicker.BONE
const DIM := SkillTreeView.DIM
const GOOD := SkillTreeView.GOOD

var player: Player

var _text: RichTextLabel


func _ready() -> void:
	add_theme_stylebox_override("panel", UiFrames.style(&"panel"))
	mouse_filter = MOUSE_FILTER_STOP
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.fit_content = true
	_text.scroll_active = false
	_text.size_flags_horizontal = SIZE_EXPAND_FILL
	_text.add_theme_font_override("normal_font", UiFonts.body())
	_text.add_theme_font_override("bold_font", UiFonts.header())
	_text.add_theme_font_size_override("normal_font_size", 22)
	_text.add_theme_font_size_override("bold_font_size", 25)
	_text.add_theme_color_override("default_color", BONE)
	scroll.add_child(_text)
	visibility_changed.connect(_refresh)
	if player != null:
		player.stats.changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	if not visible or player == null or _text == null:
		return
	var stats := player.stats
	var dim := DIM.to_html(false)
	var good := GOOD.to_html(false)
	var t := ""
	var unused: Array[StringName] = []
	t += "[b]Attributes[/b]\n"
	for attribute in [&"strength", &"dexterity", &"intelligence"]:
		t += _line(attribute, "%d" % stats.total(attribute), dim)
	t += "[color=#%s]Tree points from attributes: active +%d (INT), passive +%d (DEX), support +%d (STR). One per 100.[/color]\n" % [
			good, stats.points_from(&"intelligence"), stats.points_from(&"dexterity"), stats.points_from(&"strength")]
	t += "Points free: passive %d / %d, active skill %d / %d, support %d / %d [color=#%s](level %d: a passive point each level, then active and support by turns)[/color]\n" % [
			player.passive_points_free(), player.passive_points_total(), player.tree_points_free(), player.tree_points_total(),
			player.support_points_free(), player.support_points_total(), dim, player.level]
	t += "\n[b]Resources[/b]\n"
	for stat in [&"max_life", &"max_mana", &"max_ff", &"ff_regen"]:
		t += _line(stat, ("%.1f" % stats.total(stat)) if stat == &"ff_regen" else ("%d" % stats.total(stat)), dim)
	t += "\n[b]Defence[/b]\n"
	t += _line(&"armour", "%d" % stats.total(&"armour"), dim)
	t += _line(&"evasion", "%d" % stats.total(&"evasion"), dim)
	t += "[color=#%s]Armour takes %d%% off a hit of 20; evasion dodges %d%% of hits from a level %d monster.[/color]\n" % [
			good, roundi(player.armour_reduction(20.0) * 100.0), roundi(player.evade_chance(player.level) * 100.0), player.level]
	t += "\n[b]Offence and speed[/b]\n"
	var shown := {&"strength": true, &"dexterity": true, &"intelligence": true, &"max_life": true,
			&"max_mana": true, &"max_ff": true, &"ff_regen": true, &"armour": true, &"evasion": true}
	for stat in stats.stat_ids():
		if shown.has(stat):
			continue
		if not Stats.is_used(stat):
			unused.append(stat)
			continue
		var value := (stats.scale([stat]) - 1.0) * 100.0
		t += _line(stat, "%+d%%" % roundi(value), dim)
	if not unused.is_empty():
		t += "\n[b]Not active yet[/b]\n[color=#%s]Nothing in the game reads these yet.[/color]\n" % dim
		for stat in unused:
			t += _line(stat, "", dim)
	_text.text = t


## A stat's name and total, then where it comes from, small and dim.
func _line(stat: StringName, total: String, dim: String) -> String:
	var parts := PackedStringArray()
	if Stats.BASE.has(stat) and Stats.BASE[stat] != 0.0:
		parts.append("base %d" % Stats.BASE[stat])
	var from_attributes := player.stats.from_attributes(stat)
	if from_attributes != 0.0:
		parts.append("attributes +%d" % from_attributes)
	var merged := {}  # [source, kind] -> summed value (more ones multiplied).
	for entry in player.stats.sources_of(stat):
		var m: Dictionary = entry[1]
		var key := [entry[0], m.kind]
		if not merged.has(key):
			merged[key] = 0.0 if m.kind != Stats.Kind.MORE else 1.0
		if m.kind == Stats.Kind.MORE:
			merged[key] *= 1.0 + m.value / 100.0
		else:
			merged[key] += m.value
	for key in merged:
		var value: float = merged[key]
		if key[1] == Stats.Kind.MORE:
			value = (value - 1.0) * 100.0
		parts.append("%s %s" % [key[0], Stats.describe(Stats.mod(stat, key[1], value))])
	var line := Stats.stat_name(stat) + ("   [b]%s[/b]" % total if total != "" else "") + "\n"
	if not parts.is_empty():
		line += "[font_size=18][color=#%s]   %s[/color][/font_size]\n" % [dim, " · ".join(parts)]
	return line
