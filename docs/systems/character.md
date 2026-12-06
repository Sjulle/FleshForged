# Character look (paper doll)

## Files

- `scripts/character/character_look.gd` (`CharacterLook`, Resource): pure data. `body` (part → texture), `gear` (slot → texture), `cosmetics` (slot → texture). Emits `changed` on every set.
- `scripts/character/paper_doll.gd` (`PaperDoll`, Node2D): builds a small rig (`RIG`), puts one `Sprite2D` per layer on it (`LAYERS`), redraws when the look changes, and animates the rig. Emits `footstep(side)`.
- `scripts/character/placeholder_art.gd` (`PlaceholderArt`): stand-in art generated in code (2 skin tones, test helmet/chest/boots/sword, a test long axe, a test bow, test wings). Shapes are plain fills; `_outline` adds the dark outline.
- `scenes/player.tscn` + `scripts/player.gd` (`Player`): `DollViewport` (SubViewport 384x384 = 96x96 art px at 4x, transparent) holds the `PaperDoll`; its texture is shown on `Sprite` (Sprite3D, full billboard, alpha cut, pixel size 0.01, pivot at the feet). `Shadow` is a radial-gradient plane that tightens as the body rises. Footsteps spawn dust puffs (CPUParticles3D) into `World`'s scenery, so they slide away with the ground.

## Base body

Thin and a bit creepy, but clearly flesh (an earlier, greyer version read as a skeleton): oversized bald head, narrow torso, long thin limbs with knobby knees and elbows. Shaded edges with a lighter middle make limbs read as round; the spine is a soft groove and the ribs one faint line each side. Skin details: warm blush on knees, elbows, knuckles and inner ears, faint bluish veins (arms, back, scalp), a bruise, a stitched scar and a small fleshy growth on the back. Naked except a small white hip wrap. Tones (`SKIN_TONES`: light, skin, shade, deep, blush, vein): sallow pinkish, or warm brown-grey. Outline is dark warm brown, not black.

## Rules

- **Body parts:** head, torso (incl. neck and hip wrap), arm_left, arm_right, legs. Separate so a faction upgrade can replace one part and an extra limb can add one (body inventory, see the design doc).
- **Visible gear slots:** helmet, chest, gloves, boots, main_hand, off_hand. Rings, amulet and belt aren't drawn.
- **Cosmetics** (skins: items, wings, effects): a cosmetic in a gear slot hides that gear (`CharacterLook.slot_visual`). `back` is a cosmetic-only slot (wings, capes). Only the override rule exists so far.
- **Canvas:** every layer is a full 64x64 texture so layers line up without offsets. The 32x48 body stands bottom-centre; the space above and to the sides is for crests, weapons and wings. The doll's viewport is bigger (`VIEW_SIZE` 96x96, art at `ART_OFFSET` 16,32) so a raised or extended weapon isn't cut off; feet stay at the viewport's bottom centre.
- **Weapons:** ride on hand joints (`hand_left`, `hand_right`). Main-hand art convention: blade pointing up, grip centred at canvas (43, 48) (`MAIN_GRIP`). Any weapon drawn this way uses the same carry and cleave (the test long axe does: long haft, bearded head near the top whose beard sweeps down along the haft, edge on the left so it leads the swing). A weapon texture can set where its smear goes with the metas `smear_base`/`smear_tip` (art pixels from the grip, pointing up); default is the whole sword blade. The doll turns it to continue the forearm.
- **Sword carry (walking):** a low guard. The hand sits near the right hip (the sword arm swings half as much, forearm turned in, `CARRY_FORE`), the blade points forward and out to the right (`CARRY_BLADE` = PI + 0.75 screen angle; 0 = down, PI = up) and looks shorter, as it points into the screen. The blade's screen angle follows on a soft spring (`BLADE_STIFFNESS`/`BLADE_DAMPING`), so it rocks a little with the steps and settles, like a heavy thing. Earlier version hung limp down at the side and went through the body.
- **Left-hand weapons (bows):** a main-hand texture with meta `hand` = `"left"` rides `hand_left` (there are two main-hand layers, one per hand; only the holding hand shows it). Same art convention (pointing up, grip at `MAIN_GRIP`). The right arm then swings freely like the left (also with bare hands). Meta `kind` = `"bow"` picks the bow's skill.
- **Test bow:** dark wooden recurve, limbs bulging left (toward the target), bone tips, no string in the art: the doll draws the string live between metas `string_top`/`string_bottom` (art px from the grip). Carried upright at the left side, swaying on a soft spring; the left elbow bends in less while walking so the bow doesn't swing across the hips. Shot pose: see `skills.md`.
- **Per-weapon carry:** a weapon texture can override the carry with the meta `carry` (Dictionary; keys and defaults in `PaperDoll.DEFAULT_CARRY`): `blade` angle, `fore` forearm turn, `front`, `sway`, `short` (extra foreshortening while carried, so a long weapon hanging down doesn't poke through the ground).
- **Long axe carry:** the same low guard as the sword (no `carry` meta). Tried and dropped: hanging by the neck with the handle trailing (overlapped the body), hanging head-down (looked worse). The first axe's head jutted straight out from the haft like a flag and looked crooked at the guard angle; the bearded head fixed that. No weapon uses the `carry` meta right now; it's there for weapons that need their own (spears, two-handers).
- **Sheathed on the back** (Jacob: "tuck sword away"): `PaperDoll.sheathed` moves the right-hand weapon onto the back and frees the right hand (walk and cast like bare hands). There is a third main-hand layer on the `sheath` rig part, a child of the torso that stays still, drawn over the back and head. The Player sets it whenever the weapon is melee and the equipped skill doesn't need it (Fireball with a sword or axe), and it stays there between casts. Default (`DEFAULT_SHEATH`): angle PI + 0.6, grip up over the right shoulder at canvas (37, 28), blade down to the left hip. A weapon can set its own with the meta `sheath` (`angle`, `at`). The test axe uses angle -0.5, grip at the right hip (36, 46), head up over the left shoulder. Head-down at the hip looked like a shovel. Bows don't get sheathed (they're in the left hand).
- **Weapon depth:** when the blade is in front of the character it's drawn behind the body (main-hand `z_index` -1); beside it, on top. Cleave poses set this with the `front` key (see `skills.md`). Off-hand items ride `hand_left` unturned (no convention yet).
- **Art must match the rig:** joints at the rig pivots (hips, knees, shoulders, elbows, neck), left-side pieces left of the canvas centre line (x < 32), right-side ones right of it. The doll cuts the canvas (`THIGH_L`, `SHIN_L`, `UPPER_ARM`, `FOREARM`, ...): knees at canvas y 54–55 (body y 38–39), elbows at canvas y 39–40 (body y 23–24). The lower piece overlaps the upper by one row to hide the seam. Boots must sit below the knee cut, gloves below the elbow cut.
- **Draw order** (seen from behind, set by `z_index` = layer index × 2, odd numbers free for in-between): thighs, shins, boots, upper arms, forearms, gloves, torso, chest, head, helmet, off hand, main hand, back. Weapons are whole and ride on the hand joints; the main hand drops behind everything when the blade is in front.
- **Art angle:** drawn from behind and a little above. Drawn straight-on, the figure read as lying down next to the 45° ground.

## Animation (smooth, in code)

- Drawn at 4x (`RENDER_SCALE`), so parts move in quarter-pixel steps while art pixels stay crisp. Works for any gear or skin; no animation frames needed.
- **Walk** (`cycles_per_second` 1.1 = 2.2 steps/s): the stepping leg lifts, the knee bends and the shin swings out and up; arms swing opposite, rising and bending at the elbow on the forward swing; torso rises mid-step, dips and sways toward the standing leg; the whole body squashes when a foot lands and stretches a little on the way up.
- **Overlap:** the legs lead, the torso follows 0.04 cycles later, the arms 0.09 cycles later.
- **Follow-through:** head (bob and tilt), forearms and the back slot hang on damped springs (`_follow`/`_spring`, underdamped), so they overshoot and settle after each step. Tune with the stiffness/damping arguments in `_pose`.
- Earlier version (one rigid piece per limb, everything on one curve) felt stiff.
- **Standing** (`walking = false`): eases out of the walk in 0.25 s, then slow breathing.
- **Back slot** (wings, capes): slow flap, always.
- **Juice:** dust puff per footstep, shadow tightens as the body rises.

## Debug keys (debug builds only)

`1` next skin tone · `2` test gear on/off · `3` test wings on/off · `4` stop/start the march (in `World`) · `6` next test weapon: sword, long axe, bow, bare hands (launch with `-- --axe`, `-- --bow` or `-- --bare` to start with one). The game starts with the bare body.
