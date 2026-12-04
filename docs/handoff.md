# FleshForged – Handoff

Idle ARPG for phone and PC. Godot 4.7, Compatibility renderer, portrait.
Design: "Idle ARPG – Design Doc" (Claude Doc). Body-shaped passive tree and body-part pieces get ported later from ProjectWorldscar (`scripts/passives/`, `scripts/ui/passive_tree_panel.gd`).

## State

- **Step 1 (project setup + portrait layout): built, waiting for the first test run.** See `docs/systems/world.md`.

## Next up

1. Test step 1 in Godot (portrait window, ground scrolling toward the camera, pillars passing, character bobbing, HUD top/bottom).
2. Step 2: enemies + auto-combat (stop to fight; keep walking if the hit one-shots).
3. Step 3: loot drops, loot filter, simple inventory.
4. Step 4: central stats system.
5. Step 5: port the passive tree, then the body-part pieces.

## Rules

- Plan first, wait for OK (see `CLAUDE.md`).
- Keep player data separate from visuals; stats go through one central system (so the tree and items plug in later).
