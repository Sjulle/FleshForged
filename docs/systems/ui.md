# UI

Built in code (no theme resource yet). Colours live in `SkillPicker` (`BG`, `PANEL`, `PANEL_LIGHT`, `BLOOD`, `BONE`, `DIM`, `GOLD`, `GOOD`, `BAD`); the HUD buttons reuse them. Placeholder pixel icons come from `UiArt.icon(id)` (`scripts/ui/ui_art.gd`, 16×16, outlined, cached): style icons `warrior` (sword), `archer` (bow), `mage` (fireball); skill icons `cleave`, `multishot`, `fireball`; and `lock`.

## HUD (`scenes/hud.tscn`, `scripts/hud.gd`)

- Top bar: act, zone, distance.
- Bottom panel (lower quarter, thumb reach): three big buttons (200×120). **Skills** opens the skill picker; **Inventory** and **Menu** are disabled placeholders.
- `Hud.player` is set by `Main._enter_tree()` (the picker needs it before the HUD is ready).

## Skill picker (`scripts/ui/skill_picker.gd`, `SkillPicker`)

Full-screen panel over the game; **the game keeps running** behind it (Jacob: "just keep fighting").

- **Left:** one box per play style: Warrior, Archer, Mage.
- **Right:** that style's tree. There are 5 rows of 3 spots, the bottom row first. Each row's unlock level is at its left (`SkillCatalog.ROW_LEVELS` = 1, 5, 10, 20, 30, placeholders). Closed rows show locks, empty open spots show "?", and the equipped skill has a gold frame. A skill whose other needs aren't met (the weapon) is greyed out.
- **Bottom:** details of the tapped spot: name, needs (green when met, red when not), text, stats (gold), and an **Equip** button (disabled when the needs aren't met or it's already equipped).
- `open()` jumps to the equipped skill's style and spot. `close()` (the X) emits `closed`. It refreshes on `Player.loadout_changed` (equip, weapon swap).

## Debug

`-- --skills` opens the picker at start (render checks).
