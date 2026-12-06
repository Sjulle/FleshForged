# FleshForged – Handoff

Idle ARPG for phone and PC. Godot 4.7, Compatibility renderer, portrait.
Design: "Idle ARPG – Design Doc" (Claude Doc). Body-shaped passive tree and body-part pieces get ported later from ProjectWorldscar (`scripts/passives/`, `scripts/ui/passive_tree_panel.gd`).
Local clone: `~/Desktop/FleshForged`. Godot is at `~/Desktop/Godot.app`; Claude can run it headless to check scripts and render frames with `--write-movie` (run `--headless --import` first after adding a new `class_name`).

## State

- **Step 1 (world + portrait layout): done.** Camera 9 m up at 45°, 60 m wide road filling the screen, pillars as ruins. See `docs/systems/world.md`.
- **Step 1b (character paper doll + animation): built and rendered; waiting for Jacob's test.** Thin bony base body with a white hip wrap; body parts + gear + cosmetic layers on a rig; test long axe (key 6, same swing, head-only smear, bearded head, carried like the sword; weapons can set their own carry); smooth walk cycle with a low-guard sword carry (blade forward, weighty spring, hidden behind the body when in front), breathing when stopped, wing flap, footstep dust, shadow pulse; debug keys 1–4. See `docs/systems/character.md`.
- **First skill: frontal cleave** (upper-body attack while walking: wind-up, ~200° whip with blade smear, follow-through; ground swoosh revealed with the blade; `attack_hit` signal; Space / 5). See `docs/systems/skills.md`.
- **Bow + first bow skill: Multishot** (built and rendered; waiting for Jacob's test). Test bow in the left hand with a live string; draw/hold/release animation with 3 nocked arrows; 3 arrows fanned at the nearest enemy within 9 m, no pierce (the skill tree will add arrows/pierce later); picked in the skill picker. See `docs/systems/skills.md` and `combat.md`.
- **Fireball (bare hands)** (built and rendered; waiting for Jacob's test). Fireball grows in the right palm, thrown at the nearest enemy within 10 m; bursts with 20 damage + 10 splash within 1.2 m; bloom, fire bits, smoke, flash, scorch. See `docs/systems/skills.md` and `combat.md`.
- **First UI: skill picker** (built and rendered; waiting for Jacob's test). HUD bottom buttons (Skills works; Inventory/Menu placeholders). Full-screen picker: Warrior/Archer/Mage on the left, 3×5 tree per style (bottom row open, rows open with level), details + Equip; weapon needs grey skills out; game keeps running. A sword/axe goes on the back while Fireball is equipped. See `docs/systems/ui.md` and `skills.md`.
- **Step 2 started: test enemies + basic auto-combat, built and rendered; waiting for Jacob's test.** Crawler (one-shot, walk through) and Brute (blocks, three hits); auto-cleave in reach; hit flash, knockback, hit-stop, camera shake, gore and blood splats. Enemies don't attack yet. See `docs/systems/combat.md`.

## In progress: skill theme brainstorm (nothing decided)

Jacob wants the skills to start from the theme and steer away from the usual warrior/archer/mage stereotypes: a post-apocalyptic world where some tech remains, and most "magic" is lost tech that's used but not understood. Ideas so far (not confirmed, keep out of the design doc):

- **Rule idea:** every power has a physical source (canister, implant, relic, graft from the tree). People give it folk names and rituals, so skills could have two names, the folk name and the real one. Example: Fireball = "The Burning Word", a palm ignition cell with a voice trigger that still works.
- **Style ideas:** Scrapper (melee, salvaged industrial gear), Rigger (homemade ranged: nail guns, harpoons, tripwires), Liturgist (relic tech used through half-remembered command phrases sung like hymns), Grafter (grows weapons from biomass; Alien), Echo (calls back your past reborn selves; maybe Void), Martyr (spends their own body, since they come back).
- **Open questions:** keep the rule? Which styles, and how many? Two names? The current three skills get re-skinned to fit.
- **Before this:** I proposed XP/leveling, then a small Last Epoch-style tree per skill. That's parked until the theme is set.

## Next up

1. Test the paper doll (keys 1–4, 6 cycles sword/axe/bow/bare hands), the skill picker (HUD Skills button), the cleave, Multishot and Fireball (Space, 5) and the enemy fights.
2. Step 2 continued: **idle pathing** (drift slightly sideways toward enemies and points of interest; in the design doc), then enemies attacking back (needs player life).
3. Step 3: loot drops, loot filter, simple inventory (fills `CharacterLook.gear`).
4. Step 4: central stats system.
5. Step 5: port the passive tree, then the body-part pieces.

## Rules

- Plan first, wait for OK (see `CLAUDE.md`).
- Keep player data separate from visuals; stats go through one central system (so the tree and items plug in later). Looks go through `CharacterLook`.
