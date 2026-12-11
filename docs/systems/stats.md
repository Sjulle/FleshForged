# Stats

Built 2026-12-08 (Jacob: "Go ahead"); waiting for Jacob's test.

## Decided (Jacob)

- Attributes give their resource **every 10 points**: STR +1 max Force Field, DEX +4 max life, INT +2 max mana (Jacob: per 10, life and mana doubled from the first idea; to tune).
- Passive tree travel nodes give **+10** of their attribute (were +1).
- Every 100 of an attribute gives a tree point:
  - 100 INT = +1 active (main) skill tree point.
  - 100 DEX = +1 passive tree point.
  - 100 STR = +1 support skill tree point.
- No "1% damage per point" (the old placeholder text on the passive tree is gone).
- No life regen; flat FF regen only.

## How it works

- `scripts/stats/stats.gd` (`Stats`, one on the Player as `player.stats`): sources hand in modifiers with `set_source(name, mods)`; a modifier is `{stat, kind, value, text}`, kind FLAT / INCREASED / MORE (PoE style, values in percent).
  - `total(stat)` = (base + flat + from attributes) x (1 + sum increased) x product of more. For resources and attributes.
  - `scale([stats])` = (1 + increased of all listed) x their more. For multiplier-only stats (damage, area, projectile speed, light radius).
  - `speed(stat)` = `scale([stat, action_speed])`.
  - `points_from(attribute)` = total / 100.
  - `changed` signal; totals are cached until a source changes.
- `scripts/stats/stat_text.gd` (`StatText`): reads stat lines. "+N%" = increased, "+N" = flat, "N% more ..." = more; parts joined with ";". Conditional parts ("while", "after", "with", "for", "when", "on", "if", brackets) and other wording are skipped; `unread()` lists them.
  - Words become the stat id (`"cold damage"` -> `cold_damage`); aliases for maximum life / mana / force field, FF regen and the attributes.
  - Passive tree: 1,261 cluster stat parts read, 246 skipped (conditional or special).
- Sources (`Player._update_stats`, on any change):
  - **Passive tree** (`PassiveTree.get_modifiers`): attribute values of taken travel and piece nodes, plus the stat text of taken cluster nodes.
  - **Gear** and **Body parts**: each worn item's `ItemData.stats` lines.
  - **Shrine buffs** (`ShrineBuffs.EFFECTS`, read as stat lines): Rage 20% more damage, Frenzy +25% attack and cast speed, Mend +5 FF regen per second (placeholders).
- Base values (placeholders): life 50, mana 40, FF 0, FF regen 0, mana regen 2 per second (`mana_regen`, flat; "mana regeneration" % passives raise it; Jacob 2026-12-11 with skill mana costs).

## What reads it

- `Player.skill_numbers(skill)`: the skill tree's numbers with stats on top.
  - Fireball: damage and splash x `damage, spell, projectile, fire`; splash radius x area; speed x projectile speed; cast x cast speed.
  - Multishot: damage x `damage, ranged, projectile, bow, arrow, physical`; arrow speed x projectile speed; draw x attack speed.
  - Cleave: damage x `damage, melee, physical`; its animation times / attack speed.
- World walk speed x movement speed. Light radius x the light_radius stat.
- Tree points: `tree_points_free` (active) + INT/100, `passive_points_free` + DEX/100, `support_points_free` (support skill trees: Echo Rune, Life Flask) + STR/100.
- Weapon damage (since loot): Cleave and Multishot damage also x the worn weapon's average / 20 (inventory.md "Loot").
- Armour and evasion (since item tiers): read by `Player.armour_reduction` / `evade_chance` (combat.md "Armour and evasion"); the stats sheet shows them under Defence.
- Not read yet (the stats sheet lists them under "Not active yet"): armour, evasion, dodge, block, resistances, crit, flasks, weapon-type damage, durations and the rest. Life, mana and FF have totals but no bars or use until enemies hit back.

## Screens

- Passive tree node text: travel nodes say "+10 Strength (every 10: ...; every 100: ...)"; cluster nodes add "(Not active yet: ...)" for skipped parts.
- Inventory tooltip: stat lines in mod blue under the type line ("(not active yet)" on unread ones).
- Inventory top bar **Stats** button: the stats sheet (attributes and the tree points they give, resources with base / attributes / per-source parts, offence and speed, not active yet). Debug: `-- --stats`.

## Placeholders to tune

- Base life / mana, buff numbers, mock item lines (`MockItems`: magic 2 lines, rare 4, unique 3).
- Puzzle piece node values went x10 with the travel nodes (20 / 50 / 100); not confirmed.
- Skill tree damage multiplies with the stats (not added to the same increased pool).

## Current resources (2026-12-08)

- `Player.life`, `mana`, `ff`: start full, capped when the totals drop (`_cap_resources`). FF regenerates by the flat `ff_regen` stat. No life regen; mana regenerates by `mana_regen` (base 2 per second).
- `Player.take_damage(amount)`: FF takes it first, the rest goes to life; at 0 life the Player is `dead` and emits `died` (see "Levels and XP" and combat.md "Enemy attacks"). `spend_mana(amount)`. Signals `hurt(life_lost, ff_lost, ff_broke)` and `mana_spent(amount)` for the HUD globes (ui.md "Globes"). Monsters hurt you now (combat.md); skills cost mana (skills.md "Mana cost").
- **FF on the character:** `ForceFieldBubble` (`scripts/fx/force_field_bubble.gd`, `shaders/force_field.gdshader`), a see-through blue bubble on the Player as strong as FF is full; hits ripple from the nearest enemy's side and flash; at 0 it breaks (cells flare, shards) and sweeps back in from the ground when FF regenerates. Uses blend_mix: with blend_add + cull_disabled the mood filter's screen read came out zoomed 1.6x and the globes vanished in renders (Compatibility).

## Levels and XP (2026-12-08, Jacob: "make mobs actually hurt me and also add xp")

Decided (Jacob): each level needs about 20% more XP; after act 6 an average build is about level 70; dying starts the run again at zone 1 (level and XP are kept).

- `scripts/stats/progression.gd` (`Progression`, static):
  - `xp_to_next(level)` = 50 x 1.2^(level - 1) (level 2 at 50, level 10 needs 258, level 70 needs ~14.5 M). Max level 100.
  - `area_level(zone)`: zones counted from the start of the run; climbs evenly from 1 (zone 1) to 70 (last zone of act 6). An act is `ZONES_PER_ACT` = 10 zones (**placeholder**, acts aren't designed yet). `act_and_zone(zone)` for the zone line.
  - `kill_xp(kind, area, level)`: Crawler 5, Brute 15 at area level 1, x 1.2^(area - 1), so a level takes about the same number of kills all game.
  - **Over-level cut (my addition, to land near 70):** more than 1 level over the area: 45% less per extra level, down to 2%. Simulated: 20 to 160 crawlers per zone all end acts 1-6 at levels ~15 / 26 / 38 / 50 / 61 / 73. So the kill rate barely matters; a better build only gets there faster.
- `Player.gain_xp(amount)`: levels up as often as it fills; the points come from the level (no free points, Jacob 2026-12-10): +1 passive point every level after the first, and by turns an active skill tree point (even levels, first at level 2) or a support point (odd levels); by level 100: 99 passive, 50 active, 49 support. The level banner says what the level gave ("+1 passive point   +1 skill point"). The stats sheet shows points free / total per pool. Debug: `-- --xp=N` gives XP at start, signals `xp_gained` / `leveled_up`, a level-up burst on the character (spark ring, light swell, sound).
- `World`: a killed monster sends an XP wisp (a glow that flies along a curve into the character, then `gain_xp`). `zone_started(number)` signal; `area_level` set per zone.
- **Monster scaling** (Jacob: "try those"): `monster_life(area)` = 1 + 12% per area level above 1, `monster_damage(area)` = 1 + 8% per level, added up (not compounding while the character's damage doesn't grow with level; revisit with item stats). `Enemy.setup(kind, area)` applies them (`max_hp`, `hit_damage`). **Difficulty down 20%** (Jacob 2026-12-10): `MONSTER_STRENGTH` 0.8 multiplies both at every level. A Brute: zone 1 36 life / 9.6 damage, zone 10 (lv 12) 83 / 18, zone 60 (lv 70) 334 / 62 (was 45 / 12, 104 / 23, 418 / 78). No level shown on monsters (Jacob).
- **Acts** (Jacob): an act ~1 hour on a normal build, 10 zones of ~6 min. For testing, act 1 is our zone 10 times (new random layout each). After the last zone of an act comes a boss (later; `World._finish_zone` marks the spot), then the next act; for now it goes straight on.
- Placeholders: all numbers above.
