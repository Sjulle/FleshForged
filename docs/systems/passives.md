# Passive tree (body)

Design doc: one passive point per level (cap 100); the INT area holds the combined life/mana pool choice; the Pure faction adds more to the tree later. Ported from ProjectWorldscar (zip unpacked at `Documents\ProjectWorldscar\ProjectWorldscar-main`, its `docs/handoff.md` "Passive tree" and "Puzzle pieces" have the full history).

## Tree (`scripts/passives/`, copied as is)

- `passive_tree.gd` (`PassiveTree`, on `Player.passives`): a muscular body (9-head proportions, arms hanging, palms forward). Heart (id 0, always taken) in the chest; arteries after a real cardiovascular diagram carry 92 nodes out: neck and three veins over the head (INT), aorta and two internal thoracic loops in the torso (STR), subclavian and one artery down each arm (STR) to the palm (DEX), iliac and one artery down each leg (DEX) to the foot. About 40 points reach a hand or a foot.
- Every base node is +1 to its attribute. Effects are only text for now (`get_attribute_effect`: 1% melee / ranged / spell damage); nothing in combat reads them yet (waits for the central stats system).
- `can_allocate` (linked to a taken node), `can_refund` (the rest still reaches the heart), `allocate`, `refund`, `reset` (added here), `get_spent`, `get_attribute`, signal `changed`. Body shape: `get_body_outline`, `get_body_details` (muscle lines, dashed seams between body parts).
- `puzzle_piece.gd`, `piece_builder.gd`, `organ_templates.gd`: the puzzle pieces (a piece is a whole body part, 10 sockets; organs inside grow clusters of bigger nodes). Copied but not used yet: next step.

## Player

- Points (Jacob 2026-12-10: no free points): one per level after the first (`Progression.passive_points(level)`), plus one per 100 DEX. `Player.passive_points` is only a debug extra (`-- --passivepoints=N`); `passive_points_total()`, `passive_points_free()`. Separate from the skill tree points.
- Debug: `-- --passivefill=N` takes N nodes at start (always the free one nearest the heart).

## Body screen (`scripts/ui/body_tree_view.gd`, `BodyTreeView`)

- From the HUD's **Body** button (`-- --body` opens it at start). Full screen, portrait, in the skill tree screen's style.
- Top: "Body", points free / total, Heart (back to the chest at the start zoom), Reset, close. Middle: the body in an iron frame. Bottom: the tapped node (name, kind, "+1 Strength (each: ...)", hint), a Refund button on taken nodes, and the STR / DEX / INT totals.
- Drag to move; pinch, trackpad pinch or the mouse wheel to zoom (0.9x whole body .. 12x). Tap a node to read it, tap again to take it.
- Kept from Worldscar: dark body with muscle lines and seams, veins (open ones brighter than locked), taken veins filled with dark blood that surges out from the heart on every beat (lub-dub, 1 s), the anatomical beating heart, nodes coloured STR red / DEX green / INT blue (taken: lit with a pale rim, flushing as a surge passes; takeable: pulsing rim).
- Changed for phones: nodes never smaller than 6 px, taps pick a node within 26 px, no hover tooltips (the bottom panel instead), no right-click refund (the Refund button), opens at zoom 2.6 on the heart.
- **Drawn in layers** (2026-12-08, Jacob: zooming lagged at ~1,600 nodes): still layers (the body; untaken veins and untaken, closed small nodes) are drawn once and only moved and scaled while you pan and zoom, redrawn when the taken nodes change or 0.15 s after zooming stops; live layers (cluster art; the blood in taken veins, taken, open and big nodes, the heart, splats, selection) redraw every frame and skip what is off-screen. Still veins go out in a few big batched draws (one per width). Draw time per frame: about 72 ms -> 8 ms zoomed out, 38 ms -> under 1 ms zoomed in; one still redraw is about 35 ms. The layers are Node2Ds: as Controls (empty rect) Godot hid them once panned off their spot, so the body vanished while moving.

## Not yet

- Puzzle pieces (sockets, picker, organ drawings), notables with real effects, attributes doing anything in combat, real points from XP, saving.

## Head, made by hand (Jacob's sketches, 2026-12-07)

Jacob didn't like the generated pieces (they blur together). Wanted: PoE-clear travel nodes, clusters that feel like clusters and are shaped like what they are (PoE 2), clusters making up the organs, big nodes at the end of each cluster, art backlighting each cluster, game-icons.net icons. Second pass (Jacob): more clusters themed to the INT playstyle, some shaped like the bones, the brain as several clusters (his PoE screenshot: arms curling into a middle), the third eye in a triangle, links that feel like blood vessels, everything smaller inside the head with much deeper zoom so the nodes feel big. Head only for now, to get the look.

- `scripts/passives/head_layout.gd` (`HeadLayout.build(tree)`, called from `PassiveTree._build_base_net` in place of the old head veins). Body units, real proportions.
  - **Highway** (travel nodes +1 INT; half as many as at first, Jacob, 8 body units apart): up the neck, splitting at the chin into a diamond round the face that meets at the crown. A hub on the bridge of the nose with thin veins to both sides of the diamond and up to the third eye.
  - **Clusters** (`PassiveTree.clusters`: id, name, center, radius, art, tint, flip, nodes, end), each ending in a big node, themed to the INT character (design doc Archivist):
    - Brain, all one purple (Jacob) with one brain drawn behind it (`PassiveTree.backdrops`). The Cerebrum is one big spiral filling the top of the skull (Jacob: "Big spiral sounds cool"; PoE 2's spirals): four arms, each entered from a different side (left and right highway, the crown, the third eye), curling the same way into the Overmind keystone in the middle (placeholder: life and mana become one pool, spells cost more); a notable halfway along each arm (Frontal Surge, Cold Logic, Rot of Thought, Deep Thought); arm nodes spread out so the arms read as lines. It replaced the frontal whorl, parietal fans and hindbrain lattice. The highway diamond's top is wider and the crown higher (y -271) to make room. Then Occipital rings (round the big node, which hangs off the far side; cold), Temporal hubs with spokes (runes: duration, one more trap or turret), Hindbrain a diamond lattice on top (mana, big node: life and mana become one pool).
    - Third Eye: a triangle (corners and side middles) round the big eye; the vein from the hub comes in at its bottom side, the frontal lobe hangs off its top corner.
    - Bones: Eye Sockets (a ring of bone round each eye, no art so the eye shows; big node at the bottom: crit), Cheekbones (bone chains under the eyes: life), Jawbones (chains along the jaw line, outside the highway: damage over time).
    - Molars (tooth art Jacob liked): a block of teeth, two rows of three, beside the mouth (life leech, Bite).
    - Filling the space (Jacob: fill it out, each looking like what it is): Tome (an open book: spine and two pages, left of the third eye; rune effect), Wand (a shaft with a sparkling tip, right of the third eye; cast speed, spell crit), Chaos (an S of two curls with a big node in each, high on the skull sides; corruption), Rime (icicles hanging under the cheekbones; chill and freeze), Mana (a drop) and Life (a heart) either side of the neck artery. Force Field (FF; a hexagon shell round the big node, on each temple between the temporal lobe and the ear; teal, honeycomb-shield art). Jacob: regen in this game is flat per second, never "recharge".
    - Eyes (ring round the pupil, PoE 2's eye: light radius), Ears (cochlea spirals: area of effect), Nose (chain: item rarity), Sinuses (triangle webs: cold breath), Mouth (lips round Hungry Maw: damage) with the Tongue (spoken runes: rune cast speed), Throat (short chains: Voice Box cast speed, Windpipe mana).
  - Stats are placeholder text (`node.stat`), nothing reads them.
- Node fields added: `kind` ("travel" / "cluster"), `cluster`, `icon`, `stat`.
- **Look** (`BodyTreeView.BodyCanvas`):
  - Travel nodes small and plain (dark, red rim). Cluster nodes: untaken dark grey with a dim icon, ones you can take get a lit rim in the cluster colour, taken ones the cluster colour, a bright icon and a halo (Jacob: it must be clear what is picked). Big nodes with a slowly turning ring of bone teeth.
  - Behind each cluster a soft glow and its organ art (game-icons.net, mirrored on the left), nearly dark until you take nodes there, brighter the more is taken, beating with the heart when complete. Backdrops (the brain) light up over all their clusters the same way.
  - **Every link is a blood vessel:** one line, a dark wall round the body; a slight fixed wiggle per link (`_link_points`, cached); untaken ones thin (cluster links tinted by their cluster), taken ones swollen with the blood surges. Rings bow outward, so ring links never run beside spokes. (Pass 3 removed the highlight line and the capillaries: Jacob said links looked doubled.)
  - Zoom 0.9x .. 45x; opens at 8x on the face (`center_on_head`). Nodes are real size in the tree (never under 4.5 px), so they grow as you zoom in.
- **Juice:** taking a node swells it and flicks blood drops off it with a ring; completing a cluster flashes its art, sends a ring out and plays a wet hit.
- **Icons:** `assets/icons/game_icons/` (27 SVGs, CC BY 3.0, credits in `CREDITS.md`: Lorc, Delapouite, Skoll; must go in the game's credits).
- Debug: `-- --body --passiveclusters=eye,frontal,mouth` takes the way to those clusters and all of them (as far as points go); `--bodyzoom=20 --bodyat=-7.5,-241` opens zoomed on a spot (body units). `--bodygrid` draws a body-unit grid (lines every 5, labels every 10) for laying out clusters.

## Arm, made by hand (2026-12-07)

Jacob: fill out an arm like the head, PoE-style weapon-shaped clusters (sword-shaped for swords and so on) plus anatomy; the upper arm STR (two-handers, two-handed sword and axe, shield, force field, life), the elbow armour, the forearm attack speed and DEX weapons (design doc Predator: Ashwalker fire, Flayer dual wielding, Spinehunter bow). Plan OK'd ("Go ahead"): the same layout mirrored on both arms, stopping at the wrist (the hand comes later).

- `scripts/passives/arm_layout.gd` (`ArmLayout.build(tree, side, shoulder)`, called from `PassiveTree._build_base_net` after the subclavian, in place of the old brachial artery; returns the wrist). Shares HeadLayout's shape helpers: `HeadLayout.attribute` / `region` (static vars) set what new cluster nodes are; `HeadLayout._info` finds a kind in either INFO table.
- Placed in arm space along `PassiveTree.ARM_AXIS`: `s` down the axis from the shoulder, `u` across (positive outward); offsets inside a shape mirror to whichever side of the highway it hangs on.
- **Highway** down the middle of the arm, 16 units apart: STR to the elbow (s 106), DEX on to the wrist. The hand artery (DEX) carries on from the wrist as before.
- **Upper arm, STR:** Shoulder Joint (ball-and-socket ring with the socket's arc; armour), Force Field (the head's hexagon), Deltoid (fibres in a V; max life), Shield (heater outline round the boss; block, flat FF regen), Biceps (two heads into a belly diamond, tendon to the big node; melee damage), Two-Hander grip (haft with two hands as rungs), Greatsword (pommel, wide crossguard, two-edged blade to the tip), Greataxe (long haft, crescent head).
- **Elbow:** a ring of plates with a spike (armour).
- **Forearm and wrist, DEX:** Tendons (three strands with rungs; attack speed), Twin Daggers (crossed, a big node at each tip; Flayer), Ash Flame (flame outline, tallest tongue the big node; Ashwalker), Bow (limbs, string, arrow out past the grip; Spinehunter), Flaying Hooks (two hooks from a bar curling away from the highway; bleed), Wrist (a bracelet round the wrist, the highway through it, a gem on the outside; accuracy, crit).
- About 170 nodes per arm. 24 more game-icons (credits updated).

## Torso, made by hand (2026-12-08)
`scripts/passives/torso_layout.gd` (`TorsoLayout`, built from `PassiveTree._build_base_net` after the side loop). Jacob: mostly defensive; chest = weapons, organs, flanks = evasion/dodge, bones (spine, ribs), FF regen and flasks welcome (placeholder; no flask system yet). **No life regen in this game** (only flat FF regen).
- **Highway:** the internal thoracic arteries (x ±24, spacing 14) from the subclavian down to the iliac. The aorta is gone: below the heart the **spine** (vertebra column with processes, armour) is the way down into the **intestine coil** round the navel (like the brain spiral, four arms: spine, both thoracic arteries, the pelvis node at (0,-40); keystone Iron Gut). The legs' iliac arteries start at the pelvis node.
- **Chest (weapons), outside the arteries:** character's right: one-hand sword, spear; left: mace, dual wield (crossed swords). Then lungs (max life) and three ribs a side (armour).
- **Organs inside the arteries:** flask right of the heart, liver (char's right, chaos res), stomach (left, flasks), kidneys (elemental res).
- **Flanks (DEX):** serratus (evasion), force field hexagon, obliques (dodge), hip (movement speed).
- Shapes use a local frame (`_frame`: x outward, mirrored per side, tilt, scale 1.3). About 310 torso nodes (19 travel, 267 small, 23 big).
- **Overlap check:** scratchpad `overlap.gd` reports nodes closer than 1.6 body units and links that cross; the torso has none.

## Hands and feet, made by hand (2026-12-08)
`scripts/passives/hand_layout.gd` (`HandLayout`) and `foot_layout.gd` (`FootLayout`), mirrored on both sides, DEX.
- **Shapes:** the fingers and toes are now one shared table each, `PassiveTree.FINGERS` / `TOES` ([knuckle, angle, length, half width]); `_digits()` draws the outline from them, and the puzzle-piece organ templates use the same tables. Jacob: longer, spread fingers so clusters can follow them. `PassiveTree.hand_point()` / `foot_point()` map hand/foot coordinates to body units (HAND_SCALE is gone).
- **Hand (attack speed, bows):** the wrist artery runs into the palm and splits into the palmar arch; one cluster per finger, running down it (knuckle pairs at the joints, big node at the tip): thumb Draw Weight (bow damage), index Aim (accuracy, bow crit), middle Bowstring (attack speed), ring Fletching (pierce), little Nock (projectile speed). Palm: Grip (thumb muscle oval, attack speed) and a Quiver (tube with three arrows). About 88 nodes per hand.
- **Foot (movement speed, action speed):** artery down the top of the foot; ankle bone ring (action speed, weaker slows), Achilles tendon to the heel and the arch on the inner edge (movement), footprints on the outer half (movement), toes: a row across the ball of the foot and a chain up each toe, big toe's tip the Push-off big node (action speed). About 52 nodes per foot.
- Overlap check (`overlap.gd -- hand foot`): no crossing links; the toe chains are a hair under the 1.6 spacing.

## Legs, made by hand (2026-12-08)
`scripts/passives/leg_layout.gd` (`LegLayout`), mirrored on both legs, DEX, in leg space like the arm (`s` down `LEG_AXIS` from the hip, `u` across, + outward). The artery (highway, spacing 14) runs from the groin down the inner thigh, behind the knee (inner side, so the kneecap has the front) and down the shin, ending where `FootLayout` starts.
- **Thigh, outer:** Hip Joint (ball and socket; dodge) with the Femur hanging from the ball down the outer thigh to its knobbed end (evasion); Quadriceps: four bands bulging in the middle, drawing into the tendon over the knee (damage after moving).
- **Thigh, inner:** Adductors: a fan from the groin (dodge); Hamstrings: two strands with rungs (attack speed after a dodge).
- **Knee:** Kneecap plate round the big node, the quads tendon in at the top, the ligament on below (armour, stun threshold).
- **Lower leg:** outer: Snare (noose on a rope, knot = big node; traps, slows) and Ash Trail (burning footprints, Ashwalker; fire, burning ground); inner: Calf (two heads into a diamond, tendon down; movement speed) and Shin Bone (evasion).
- About 194 nodes per leg (with the groin's iliac). Overlap check: none close, no crossings.
