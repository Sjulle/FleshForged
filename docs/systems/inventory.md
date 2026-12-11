# Inventory

Built 2026-12-08 (Jacob: "Go ahead"). Items are rolled by `ItemGen` since loot (2026-12-10, see "Loot"); body parts are still mock (no stats yet).

## Screen (`scripts/ui/inventory_view.gd`, InventoryView)

- Opened by the HUD "Inventory" button. Full screen, Body screen look (veins background, iron panels). The game keeps running (design doc).
- Top: "Inventory", a **Gear | Body** toggle, close medallion.
- Middle (InventoryCanvas, layout units 620 x 740 scaled to fit): the paper doll of the tab on top, that tab's backpack below (10 x 4 cells, 60 units each). **Two backpacks** (Jacob, 2026-12-08): Gear shows the item backpack (black iron), Body the limb backpack (dark flesh, red seams). Body parts only go in the limb one, items only in the item one (refused with a reason). Switching tabs puts the held thing back first.
  - Gear slots: helmet, amulet, main hand, chest, off hand, gloves, 2 rings, belt, boots (Worldscar's Diablo spacing).
  - Body slots (Jacob, 2026-12-08: 6, in the same spots as the gear they match): head = helmet, torso = chest, left / right arm = main / off hand, hands = gloves (one slot), legs and feet = boots (one slot). Amulet, rings and belt have no body part; the altar tools lie in those gaps. Right arm icon mirrored.
  - Item tint = its colour; cell/slot wash and border = rarity colour (Normal white, Magic blue, Rare yellow, Unique orange). Empty slots show a dim icon of what goes there.
- Bottom: the item in hand (or last touched): name in rarity colour, rarity + type + size, description, a hint. Refused moves say why in red.
- Controls:
  - **Drag to move** (Jacob, 2026-12-08: tap-to-pick-up clashed with double-tap; a quick tap after putting an item down equipped it). Press an item and move 12 px: it is picked up and follows the finger. Let go on a cell (the item's middle, kept inside the grid) or a slot to put it there. On one other item: they swap, the other going where the dragged one came from (else the first free spot). Over more items, a wrong slot, or nowhere: refused, it goes back.
  - **Tap** an item: reads it (tooltip). Empty slot: names it.
  - Slots that take the held item glow (blood frame). Wrong slot: refused.
  - **Double-tap** (two taps within 0.35 s, same spot; a drop never counts as the first): wear it (the old one goes into the same backpack) or take it off into its backpack.
  - **Drop on the ground** (Jacob 2026-12-11: gear and body parts): while an item is held, a dark red strip with "DROP" written down it shows along the left edge (from the frame's edge to just left of the slots, down to the backpack; `InventoryView.DROP_ZONE`, anything left of the layout counts too). Let go there: the item leaves the inventory (from a backpack or a worn slot; a dropped weapon leaves bare hands), dust and sparks or blood where it fell, "Dropped <name>" below. `InventoryView.item_dropped` -> `Hud.item_dropped` -> `World.drop_item`: tossed out by the character's feet as a `LootDrop` with `dropped = true`, so it's never picked up; it fades after 90 s or when the zone ends like unpicked loot (lost).
  - Closing puts the held item back (where it came from, else the backpack, else a free slot).
  - While dragging, the grid shows where it would land (green/red).
- Debug: `-- --inventory` opens it at start; add `--inventorybody` for the Body tab.
- Code: `InventoryView` (screen, logic, tooltip), `InventoryCanvas` (drawing, layers, juice), `InventoryArt` (painted cells, frames, tools).

## Look and juice (Jacob: "give them some juice", PoE / D2; 2026-12-08)

- **Slots in whole cells, Diablo sizes** (were odd sizes that didn't match the 60-unit cells): weapons and shields 2x4, chest 2x3, helmet / gloves / boots 2x2, belt 2x1, amulet and rings 1x1; body slots are the gear slot rects (arms 1x3 sit in the 2x4 weapon spots; legs 2x2 like boots). An item sits on its own cells, centred in the slot, so it looks the same worn or carried. Layout 620 x 845, backpack at y 600.
- **Cells and items:** every backpack cell a painted recessed square; an item gets a dark rarity-tinted backing over exactly its cells and a thin rarity edge (bright when selected).
- **Icons with depth:** `shaders/inventory_icon.gdshader` bevels the flat icons from their own edge and lights them top left. Gear: metal (brushed grain, worn bright edges, rust). Body parts: wet flesh (mottled, veins, dark creases, sharp shine). Icons are resized to 160 px with mipmaps.
- **Gear tab, classic inventory:** dark stitched leather with a rune circle cut behind the doll (`shaders/inventory_backdrop.gdshader`, mode 0), riveted iron slot frames sunk round dark leather, iron corner brackets, "Backpack" carved above the grid.
- **Body tab, operation altar:** stone blocks with cracks, a carved slab under the body, blood soaked in and drips running down from the top, warm candle light flickering (backdrop mode 1); bloody stone slot frames round raw flesh; wet flesh cells in the "Limbs" tray. Props painted in `InventoryArt` (cached): four candles with live flames, two bowls of blood, a bone saw, a scalpel, forceps, a meat hook.
- **Juice** (`InventoryCanvas`): the held item pops up with a lift shadow and follows the pointer; landing squashes it and throws sparks and dust (metal) or blood drops that stain the altar for a few seconds (flesh); slots that take the held item pulse; refused moves shake and flash red; uniques smoulder with embers, rares glint now and then. Sounds: pick up `ui_press` / `flesh_hit`, put down `arrow_hit` / `gore`.
- **Tooltip:** the info panel as an ARPG tooltip: name plate in the rarity colour, type line, a rule, the text, a hint, all centred.
- **Cost:** ~1.3 ms CPU, ~0.5 ms GPU a frame with the Body tab open (PC). Painted art is cached on disk (UiCache).

## Data (`scripts/items/`)

- `ItemData` (from Worldscar): name, description, slot type, size in cells, icon (game-icons.net name), colour. Added: `Rarity` and body-part slot types (HEAD_PART, TORSO_PART, ARM_PART, HAND_PART "Hands", LEG_PART "Legs"; no foot type).
- `InventoryGrid` (from Worldscar, unchanged): entries `{item, pos}`, place/remove/find_free (column first).
- `Equipment` (from Worldscar): the slot list is now a parameter, `GEAR_SLOTS` or `BODY_SLOTS` (rects in screen layout units); `add_slot` for mutations later.
- `MockItems.fill(..., start_weapon)`: the starting kit, rolled by ItemGen: a plain weapon of the start kind worn (sword; `--axe`, `--bow`, `--bare` = none), a magic Rib Vest and Grave Treads; in the backpack a plain weapon of each other kind (sword, axe, bow, wand), a rare Iron Grips, a magic Eye Pendant, the Hollow Crown (dummy unique); 4 spare parts in the limb backpack (Jarred Skull, Stitched Arm, Iron Legs, Rune-Cut Hands), and the 6 starting body parts.
- Player holds `inventory`, `limbs`, `gear`, `body_parts`.

## Open

- What body parts do: **decided (Jacob, 2026-12-08): each faction has its own style of body-part upgrade:** one gives stats, one boosts items, one changes the passive tree. Mapping (Jacob, 2026-12-08): **Alien** = stats (mutations); **Cyber** = boosts the item in the matching gear slot (cyborg feet -> stronger boots); **Void** (was Pure) = changes the passive tree, keeps the rune tattoos, theme cold + Norse + space (name stays Void for now); **Null** (new 4th faction) = gives up limbs for unique power. Open: what Null's powers are; does Null take over the old Void idea (skill trees); body slot <-> gear slot pairing for Cyber (legs have no gear slot).
- Worn armour filling `CharacterLook.gear` (the weapon does since loot). Item drop labels overlap when several land close (PoE-style label stacking later).
- Worldscar's procedural piece code is not used.

## Loot (2026-12-10, Jacob: loot drops, items with stats, a simple filter)

Decided (Jacob): drops fly out and land on the ground; rares get a yellow light beam, uniques an orange one (the item colours); attack skills are based on the weapon's damage, spells mostly on the skill itself but raised by wands; uniques in this pass as dummies with no stats.

- **ItemGen** (`scripts/items/item_gen.gd`): base lines with 5 versions, affix tiers, prefixes / suffixes: see "Item tiers" below. Rarity: unique 1%, rare 8% (+0.1% per area level), magic 30%, else normal. Names: magic "Weeping Sinew Bow", rare two words ("Gore Spur"). Five dummy uniques (Hollow Crown, The Weeping Seam, Knucklebone Loop, Gutstring, Marrowspite), no stat lines.
- **ItemData** gained `base_name`, `item_level` (= area level of the drop), `weapon` (&"sword" / &"axe" / &"bow" / &"wand"), `damage` (range; attack weapons).
- **Weapons:** damage by base version (Item tiers). Attack skills scale with the worn weapon's average damage against `ItemGen.WEAPON_REFERENCE` 20 (`Player.weapon_damage`): Cleave and Multishot damage x average / 20. Wands have a base "+N% spell damage". Bare hands / wand = the reference.
- **The worn main hand drives the doll** (`Player._sync_weapon_look`): sword, axe or bow model; wand or nothing = bare hands (Fireball). If the equipped skill no longer fits, the weapon's default skill is equipped. Debug key 6 now swaps in a fresh plain weapon (sword, axe, bow, none).
- **Drops** (`Loot`, `LootDrop`): Items you drop from the inventory lie there the same way but are never picked up (`LootDrop.dropped`, see "Screen"). Crawler 8%, Brute 25% (placeholders). The item pops out of the corpse in an arc, lands with a bounce and a clink; on the ground: its icon (bobbing), a glow in the rarity colour, its name; rares and uniques a tall beam with a hot core rising out of it (and a chime). **Pick-up (Jacob: "i like having them laying there and only when pack is killed and you move on you pick them up"):** drops lie on the ground through the fight; once no monster within 14 m is fighting and the character walks on (`World.is_moving_on`), drops within 22 m fly into the character and go into the backpack. Backpack full: it stays, its name says "(full)". Unpicked drops fade after 90 s or when the zone ends.
- **Loot filter (simple):** the inventory top bar "Loot" button cycles All / Magic+ / Rare+; drops below it are never made. Saved in `user://settings.cfg` ([loot] filter).
- Debug: `-- --loot` every kill drops, half of them rare or unique.
- Known: the backpack (10x4) fills fast (weapons are 1x3 / 2x3); no selling or salvage yet.

## Item tiers (decided by Jacob 2026-12-10; built, waiting for Jacob's test)

- **Affix tiers:** every 10 item levels is a tier of an affix: item level 90+ is the only one that can roll Tier 1, 80–89 up to Tier 2, and so on (1–9 only Tier 10). It can roll the top tier, not guaranteed.
- **Base tiers:** item bases upgrade every 20 levels: 5 versions (1–19, 20–39, 40–59, 60–79, 80–100); the base stats grow with the version. Zones of 80+ still drop the lower bases too.
- **Armour pieces** (helmet, chest, gloves, boots, shield) each come in an **armour, evasion and force field** version.
- Item level = the area level it dropped in.

How it's built (`ItemGen`):
- **28 base lines x 5 versions** (own names each, e.g. Notched Sword > Butcher's Blade > Flensing Sword > Marrow Edge > Ossuary Blade), unlocked at item level 1 / 20 / 40 / 60 / 80. Base stats x `VERSION_SCALE` [1, 3.3, 5.7, 8.1, 10.5] (like monster life at those levels). Weapons: a damage range (no longer grows per item level); wands: "+N% spell damage" (10% x scale); armour pieces: "+N armour" / "+N evasion" / "+N maximum force field" (chest 30 / 30 / 6, shield 25 / 25 / 5, helmet 15 / 15 / 3, gloves and boots 10 / 10 / 2 at version 1; force field halved by Jacob 2026-12-10, also the "+# maximum force field" prefix: 2-4 at T10; regen untouched); jewellery: none yet. Stored in `ItemData.base_stats` (counted like stat lines), `version`, `defence`.
- **Drops:** every unlocked version of every line has the same chance (Jacob), so high zones spread over more bases.
- **Affix tiers:** `best_tier(ilvl)` = 10 - ilvl / 10 (min 1). A tier is rolled from the best allowed down to T10, each better tier 0.7x as likely (Jacob: rarer); at item level 95, ~1% of lines are T1. Each affix's values run from its T10 low to its T1 high (T10 high x 4.6; movement speed and light radius x 1.9) in 10 bands; the value is rolled in its tier's band.
- **Prefixes and suffixes:** life, mana, force field and the damage lines are prefixes; attributes, FF regen, speeds, area, light radius suffixes. Magic 1 + 1, rare 2 + 2. `ItemData.affix_info` keeps each line's prefix / tier / band.
- **Tooltip simple** (Jacob): the name plate, the base lines in white (damage / defence / wand spell damage), a rule in the rarity colour, the lines in blue, no tiers. No type line ("Rare Leather Boots"; Jacob: the name and icon are enough; empty slots still name their slot), no help text (only a refused move's reason shows), a fixed 272 px tall (Jacob: the screen moved when tapping items; sized for a rare: a base line + 4 lines; uniques fit too). Debug: `-- --inventory --details --tooltip` selects the test rare without the popup (add `--unique` for a unique). A small **Details** button next to the name opens a popup: item level (and the best tier it allows), base version x of 5 (and its level), defence type, base lines, then Prefixes and Suffixes with each line's tier and band. Tap anywhere to close. Debug: `-- --inventory --details` (adds a rare item level 92 chest).
- Uniques: their line at the best version the item level allows, base stats, no lines.
- Armour and evasion work now: combat.md "Armour and evasion".
- Open: force field bases give a pool but no regen (regen only from the affix); Jacob, 2026-12-10: not now.
