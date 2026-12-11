# Skills

Three test skills so far, one per play style, picked in the skill picker (`docs/systems/ui.md`).

## Skill data

- `scripts/skills/skill_data.gd` (`SkillData`): id, name, style, row (0 = bottom), col, description, weapon need (`ANY`, `MELEE`, `BOW`), stat lines.
- `scripts/skills/skill_catalog.gd` (`SkillCatalog`): the attribute tabs STR, DEX, INT (ids `str`, `dex`, `int`; were Warrior, Archer, Mage; Jacob, after the class design in the design doc: you start classless, skills go by attribute, fire is DEX), a 3×5 grid per attribute, row unlock levels `ROW_LEVELS` = 1, 5, 10, 20, 30 (placeholders), and the skills. Bottom row: Cleave (STR, sword or axe) in the middle; Multishot (DEX, bow) in the middle and Fireball (DEX, no need) to its right; INT has no skills yet. Stat lines are read from the skills' own constants.
- `Player`: `level` (1 for now), `equipped_skill`, `can_use(skill)` (row level and weapon), `equip_skill(id)`, `active_skill()` (the equipped skill if usable, else none, so no attacks), `weapon_kind()`, signal `loadout_changed`. Fireball can be cast with a sword in hand (the fireball forms in the sword hand).

## Cleave (frontal)

- `scripts/skills/cleave.gd` (`Cleave`): the numbers in one place. Wind-up 0.22 s, strike 0.09 s (hit at 60%), follow-through 0.08 s, recover 0.3 s; range 2.2 m; arc 140°; damage 20.
- `Player.cleave()` → `PaperDoll.play_cleave(...)`. Upper body only; the legs keep walking (a one-shot kill doesn't stop the march).
- **Motion** (`PaperDoll.CLEAVE_WINDUP`, `CLEAVE_STRIKE`, `CLEAVE_FOLLOW`): a frontal sweep seen from behind. Wind-up: crouch, torso twisted and shifted right, sword pulled back to the right, left arm out. Strike: whips forward (up the screen, over the top, where the arm looks shorter) and across to the left, a ~200° arc, body stretching; torso twists hard left. Follow-through: overshoots further left and slams down (squash). Recovery eases back into the low-guard carry (the arm drops down, not back over the top).
- **Hand-off with the carry:** the wind-up and recovery poses get their grip moved by whole turns (`PaperDoll._short_way`) so the blade turns the short way between the weapon's carry and the pose, never round through the body (the forward low-guard carry needs one turn on the wind-up). Each pose has `front` (1 = blade in front of the character, drawn behind the body): wind-up 0 (on top, beside the body), strike and follow-through 1 (it passes over the top and ends behind the body).
- **Blade smear** (`PaperDoll._update_smear`): a pale ribbon between recent blade positions during strike and follow-through, fading over 0.09 s. Only with a main-hand weapon. The span comes from the weapon (the long axe smears only its head; see `character.md`).
- **Weapons:** sword and long axe use the same carry and swing so far (a weapon can set its own carry, see `character.md`; the wind-up starts from it). Per-weapon-type swing feel (timing, weight) is a possible later step.
- **Now on the 3D doll (`Doll3D`):** a real swing: wind-up (hips and chest turned right, sword high behind the right shoulder, held at 80% for weight), strike (hips then chest whip left, a small step in and drop, the blade sweeps across), follow-through overshoots with ease-out. **Blade trail** (`Doll3D._update_trail`, `shaders/doll_trail.gdshader`): a ribbon along the blade edge, sampled every 1/240 s by posing the arm at in-between times so it stays a smooth arc, fading over 0.11 s as an ordered dither (whole pixels, no soft alpha). The ground crescent (`_spawn_cleave_swoosh`) was dropped (Jacob: the cleave looked like it came out of the character, not the sword).
- `PaperDoll.attack_hit` → `Player.attack_hit` fires at the hit moment; `AutoCombat` deals damage there and triggers the cleave when an enemy is in reach (see `combat.md`).
- Earlier version: the sword was fixed to the forearm pointing up, so it pointed backwards in the swing and never swept an arc.

## Multishot (bow)

- `scripts/skills/multishot.gd` (`Multishot`): the numbers. Draw 0.3 s, hold 0.06 s (arrows leave at its end), flick 0.08 s, recover 0.25 s; range 9 m (edge) within a 120° cone ahead; 3 arrows fanned over 24°; pierce 0; 8 damage per arrow (Crawler: two arrows, Brute: six); arrow speed 22 m/s; the arrows leave from the bow grip (`Player.launch_point` → `Doll3D.launch_point`, mapped onto the billboard picture by `Doll3D.screen_point`). Arrow count and pierce are plain numbers on purpose: the skill tree will raise them (Jacob's plan).
- `Player.multishot()` → `PaperDoll.play_shot(...)` (upper body; the legs keep walking). At the release `Player.attack_hit(&"multishot")` → `AutoCombat` looses the arrows at the target (see `combat.md`).
- **Motion** (`PaperDoll.SHOT_DRAW`, `SHOT_RELEASE`): the bow arm reaches forward and up-left so the bow stands beside the head (behind the body); the right elbow goes up and out and the forearm slopes down to the cheek (a clear V); slight crouch. Hold: small tremble. Release: the string snaps back with a decaying wobble, the hand flicks out, the bow jumps, small body jolt. Recovery eases back into the carry.
- **Live string and nocked arrows** (`PaperDoll._update_bow`): Line2Ds, not art. The string runs tip to tip and is pulled to the right hand while drawing; the nocked arrows (one per arrow the shot fires, fanned) run from the string hand past the bow.
- **On the 3D doll:** the string and nocked arrows are 3D lines (`Doll3D._update_lines`, ImmediateMesh) from tip to tip and pulled to the right hand while drawing.
- **Shot pose on the 3D doll** (`Doll3D.SHOT_DRAW`, `SHOT_FLICK`): side-on like a real archer. Hips and chest turn right (together 1.2 rad) so the left shoulder points at the target, the bow arm straight out at shoulder height toward it, the right elbow out behind on the arrow's line and the string hand at the jaw. Release: the string hand flies back past the ear along that line, the bow arm jumps a little. The first 3D version kept the chest square, so both arms reached out in front and the string hand ended in front of the chest.
- **Juice:** pale puff at the bow on release, arrow streaks, small gore burst per arrow hit, a little camera shake per hit (no hit-stop).
- First draw pose had the right elbow level, so the forearm folded flat onto the upper arm and the arm read as straight.

## Fireball (bare hands)

- `scripts/skills/fireball.gd` (`Fireball`): the numbers. Gather 0.32 s, throw 0.08 s (leaves at 60%), follow 0.1 s, recover 0.3 s; range 10 m (edge) within a 120° cone ahead; speed 12 m/s; 20 damage to the enemy hit, 10 splash to every other enemy within 1.2 m of the burst (edge); it leaves from the right palm (`Player.launch_point` → `Doll3D.launch_point`, mapped onto the billboard picture). The skill tree will change these later.
- `Player.fireball()` → `PaperDoll.play_cast(...)` (upper body; the legs keep walking). At the throw `Player.attack_hit(&"fireball")` → `AutoCombat` launches a `FireballProjectile` at the target (see `combat.md`).
- **Motion** (`PaperDoll.CAST_GATHER`, `CAST_THROW`, `CAST_FOLLOW`): gather: the right hand comes up beside the right shoulder, palm up, the left arm reaches forward to aim, body twisted right and crouched; the fireball grows in the palm (`PaperDoll._update_orb`: the 16 px fire art plus a glow, flickering, gone at the throw). Throw: the right arm snaps forward, the left pulls back down, body stretches. Follow: a little further, a small slam. Recovery eases back into the walk.
- **Runes and tech** (decision, Jacob: a bit of both; some skills are runes, like the Archivist drawing a rune in the air, others tech like Fireball).
- **Tech magic** (decision, Jacob: magic comes from tech, not mysticism; the fireball geometric, panes like coloured glass, a trail, a bit Cyberpunk 2077-like; colours: fire with cyan edges). Effects in `TechFX` (`scripts/fx/tech_fx.gd`): pane meshes for `shaders/plasma_glass.gdshader` (amber glass panes, glowing deep-cyan edges, additive; `fill` 0 = wireframe).
- **On the 3D doll:** while gathering, a faceted plasma core turns in the right palm, and round it a cyan wireframe lattice (`TechFX.lattice_mesh`, 1-pixel lines, solid so it survives the doll's alpha cut) snaps together in four steps (`Doll3D._update_orb`). The core flickers like a flame (its colours swing between yellow-hot and deep orange-red). Both are gone at the throw.
- **In flight** (Jacob's sketch: a cracked glass ball with a tail of glass pieces in an outline; each piece in a glow and a bit of fire): a churning flame (`FX.fireball_texture`, ~0.3 m, turning and licking) and a white-hot core inside one ball of hot glass cracked into panes (an icosahedron, slowly turning), a soft amber halo, and a `GlassTail` (`scripts/fx/glass_tail.gd`): a comet shape 1.5 m long (shorter just after the throw), as wide as the ball where it starts and narrowing to a point, drawn as a glowing hot outline with faint heat inside, filled with glass pieces (two staggered rows of rectangles, some slanted, a few triangles; one row near the tip; random per fireball). Each piece sits on a ragged fire glow and sheds small flames that rise and stay behind. Glass panes use `plasma_glass.gdshader` (`rect` mode for rectangles). Cyan stays on the pane edges, the cast lattice and the hex ring. It carries a flickering `LightSource` (radius 4.5 m, orange) that lights the ground and the haze as it flies; the burst flashes a light of 8 m that fades over 0.45 s (`LightSource.flash`, see world.md "Mood").
- **Fire trail** (Godot 4.8 `Trail3D`; Jacob: try the new trail on the fireball): under the glass tail a ribbon turned to the camera records the path the ball flew and fades behind it (0.3 s, ~3.5 m at 12 m/s; width 0.42 m at the ball thinning to a point; 0.65x for Split/Chain fireballs). Colour from a gradient (white-hot, orange, deep red, dark, gone); `shaders/fire_trail.gdshader` adds the glow, flame noise streaming back along it and thin cyan edges near the ball. On the burst it stops growing and the last stretch hangs and fades (the node lives 0.6 s or the trail time + 0.1 s).
- **Burst** (`TechFX.spawn_plasma_burst`; Jacob: same style as the ball, smaller; the hexagon is the AoE): the ball shatters into 10–14 glass pieces (triangles and rectangles, `TechFX.shard_mesh`, each on a fire glow) spinning away and fading; a small fire bloom and a few flames; a cyan hex shockwave races out and ends exactly on the splash radius (the hexagon's flat sides), lighting a faint hex grid behind it (`shaders/hex_shock.gdshader`), with flames riding its edge (Jacob: keep the flames; `_ring_flames`, a ring emitter growing with it); a scorch mark (the blood-splat shape tinted near-black, `FX.SCORCH_TINT`) with 3–5 small flames burning on it for 1–2 s. Hit-stop and camera trauma +0.5 (+0.65 with a Brute) when it hurts something.
- **Particle quirk:** a continuous `CPUParticles3D` draws its not-yet-born particles as black discs at the emitter, and particles that die after `emitting = false` stay drawn where they were. So the fire emitters use `preprocess = lifetime` and fade out through `color` before being freed.
- **Glow rule:** additive glows draw first (`FX.glow_material`, render priority -1) and the fire on top (priority 1). Added onto the white-hot core, the colour overflowed and showed as a black dot.

## Debug keys

`Space` attack (the equipped skill) · `5` auto-attack every 1.5 s · `6` next test weapon (sword, long axe, bow, bare hands); if the equipped skill can't be used with it, the weapon's default skill is equipped. Launch with `-- --auto-cleave` to start with auto-attack on (used for render checks), `-- --axe` / `-- --bow` / `-- --bare` to start with that weapon. The debug look starts with the test sword.

## Skill trees (Fireball, Multishot)

Design doc: each skill has its own tree (like Last Epoch). Jacob: the tree is shaped like the skill.

- `scripts/skills/skill_tree.gd` (`SkillTree`): nodes (start, small, big) at positions in tree space, links, points per node. A node can take a point if it links to a taken node (the start counts as taken). Small nodes take several points, each adding `stats`; big nodes take one and switch on a `flag`. `reset()` takes all points back. Signal `changed`.
- `Player.skill_tree(id)` builds a skill's tree on first use (Fireball, Multishot, Echo Rune, Life Flask and Frost Bloom have one). Points (Jacob 2026-12-10: no free points) are shared by all trees: an active skill point every even level (2, 4, 6 ...; `Progression.active_points`), plus one per 100 INT; `Player.tree_points` is only a debug extra (`-- --treepoints=N`); `tree_points_total()`, `tree_points_free()`. Odd levels (3, 5 ...) give a support point instead (`Progression.support_points`, plus one per 100 STR); support skills' trees spend those (Echo Rune). Debug: `-- --treepath=id,id,...` spends points along a path at start.
- **Fireball's tree** (`scripts/skills/fireball_tree.gd`, `FireballTree`), after Jacob's sketch:
  - **Start** ("Ignition Cell") at the tip of the tail, bottom right.
  - **Tail:** three strands (2 nodes each, 3 points each) climb into the ball, joining it at the bottom, the lower right and the right.
  - **Ring:** 8 nodes in a rounded square, 3 points each.
  - **Spikes:** 10 round the ball from the right over the top to the lower left. Each spike has a 1-point base node on each side, shared with the next spike and linked to the nearest ring node, and a big node at its tip.
  - **Strength:** tips farther from where the strands come in are stronger. Near: Jet, Heat Trail, Afterburn, Pierce. Middle: Fragmentation, Burning Ground, Split, Implosion. Far: Overcharge, Chain. Reaching Chain takes about 8 points.
  - **Small node stats** (per point): damage +8%, splash damage +12%, blast radius +8%, cast speed +6%, fireball speed +10%, burning damage +15%. Spike bases give +5% to +8%.
  - **Big nodes:**
    - Jet: 40% faster, 15% more damage.
    - Heat Trail: the tail scorches enemies it passes, once each (15% of damage).
    - Afterburn: enemies hurt burn for half the hit again over 3 s.
    - Pierce: burns through the first enemy, then bursts on the next.
    - Fragmentation: 4 glass pieces hit enemies near the burst for 25% each.
    - Burning Ground: enemies in the blast area take 10% every 0.5 s for 2 s.
    - Split: the burst throws 2 smaller fireballs onward at ±35°, half damage, up to 5 m.
    - Implosion: enemies within twice the radius are pulled in and caught in the burst.
    - Overcharge: a 1.5× ball, 30% slower, double damage, 30% wider blast.
    - Chain: each burst kill throws a full fireball at the nearest unhurt enemy within 8 m, up to 3 in a row.
  - Burst-thrown fireballs are smaller and don't split again.
  - `FireballTree.numbers(tree)` gives the numbers and flags: `AutoCombat._throw_fireball` passes them to `FireballProjectile.mods`, and `Player.fireball()` speeds up the cast.
- Enemies: `Enemy.ignite(dps, seconds)` (burning; ticks every 0.5 s with small flames; the stronger burn wins) and `Enemy.pull(point, gap, seconds)`.
- **Multishot's tree** (`scripts/skills/multishot_tree.gd`, `MultishotTree`), shaped like a drawn bow with three arrows:
  - **Start** ("Nock") at the bottom, where the three arrows sit on the string. Two fletching nodes beside it: draw speed +6% and arrow speed +10% per point.
  - **Shafts:** the middle arrow has 3 small nodes (tighter spread, damage, damage); each side arrow has 2 (left: damage, range; right: damage, draw speed). All take 3 points. Lashings tie the side shafts' second node to the middle one's.
  - **Heads:** each arrow ends in two barbs (big nodes), then the tip (big, needs a barb first). The middle arrow is longest, so its tip is the far payoff (5 points).
  - **Spurs:** a big node off each side arrow's first node (2 points away).
  - **Big nodes:**
    - Point Blank (left spur): up to 40% more damage the closer the enemy (none at full range).
    - Pinning (right spur): a hit enemy moves at half speed for 1 s.
    - Barbed (left barb): the enemy bleeds 40% of the hit over 3 s.
    - Fire Arrows (left barb): half the hit again as fire over 3 s.
    - Piercing (right barb): arrows pass through one more enemy.
    - Bone Splinters (right barb): a kill bursts, hitting enemies within 2 m for half the arrow's damage.
    - Volley (left tip): 2 more arrows, a 60% wider fan.
    - Ricochet (right tip): an arrow that stops in an enemy bounces once to the nearest enemy within 6 m.
    - Barrage (middle barb): a second volley 0.15 s later at 60% damage.
    - Homing (middle barb): arrows turn toward the nearest enemy ahead (8 m, 60° either side).
    - Rain of Arrows (middle tip): each shot, 6 arrows fall from the sky within 1.8 m of the target at 60% damage.
  - `MultishotTree.numbers(tree)`: `AutoCombat._loose_arrows` uses it (arrows, spread, damage, speed, pierce, range) and hands it to each `Arrow.mods`; `Player.multishot()` speeds up the draw; the auto-attack reach follows the range.
- Enemies: `Enemy.bleed(dps, seconds)` (like burning, quiet ticks with a little gore) and `Enemy.slow(factor, seconds)`.
- Each tree carries its own stat wording (`SkillTree.stat_text`, `stat_line`) and its shape (`SkillTree.shapes`, filled; `bands`, lines like the fireball's ring or the bow), so the tree screen draws any tree.
- **Tree screen** (`scripts/ui/skill_tree_view.gd`, `SkillTreeView`), from the picker's "Skill tree" button (greyed out for skills without a tree):
  - The tree is drawn in its shape: a dark iron silhouette (spikes, the ball with a heavy iron ring, the tail round the strands); Multishot: a bow with three arrows on the string.
  - Links are grooves that glow orange once both ends are taken. Nodes are iron studs: taken ones glow hot with a cyan glass rim and flicker; nodes you can take have a pulsing rim; small nodes show `points/max` under them.
  - Tap a node to read it in the panel below; tap again to spend a point (squish sound, the node swells).
  - Top: the name, "Points free / total", Reset, close.
  - Debug: `-- --skills --skilltree` opens on the equipped skill's tree.
- Not yet: gem levels, the support-conversion node, a tree for Cleave, and the tree's numbers on the Info overlay (it still shows the base numbers).

## Echo Rune (support skill, Archivist theme; Jacob 2026-12-10)

Jacob picked it from a brainstorm (one support idea per class) and changed it: you carve it on the ground, it does its thing where it is; a big node on its tree will make it follow you. Numbers OK'd: 50% damage, 8 s, 5 echoes.
- **Support skills:** `SkillData.support`; they sit in the skill slots like any skill (see "Skill slots"); `Player.has_support(id)`. Picker: on the INT tab (row 0, col 1). Debug: `-- --equip=echo_rune` (or `--support=echo_rune`), `-- --skills --skillsint` opens the picker on the INT tab.
- **Carving** (`AutoCombat._wants_rune`): when the character turns to attack and no rune is taking echoes, it carves one first (`Player.carve_rune`, the cast gesture without the fireball: `Doll3D.play_carve`, 0.35 s + 0.2 s, quicker with cast speed; placeholder `spark` sound). Laid between the character and its target (halfway, up to 2.5 m), in the scenery's space: it stays where it was carved and is left behind when the march goes on.
- **Echo** (`EchoRune`, `scripts/skills/echo_rune.gd`; `AutoCombat._echo`): 0.18 s after each main skill hit, the rune repeats it from where it lies at the living enemy nearest it within 10 m, at 50% damage: Fireball throws a fireball, Multishot a fan of arrows (no Barrage / Rain), Cleave sweeps all round the rune. No enemy in range: no echo used. It lasts 8 s or 5 echoes, then fades.
- **Look** (Jacob 2026-12-10: carved into the floor as stone, a faint blue glow from the cracks, lighting up when it casts; when spent it crumbles, leaves a faint impression and scrolls away): `RuneStoneArt` (`scripts/skills/rune_stone_art.gd`) paints a round, chipped flagstone on UiPaint with jera cut deep into it and 7 hairline cracks (some forked) running from the rune to the rim; the floor version (192 px, about 75 ms, painted when the support is equipped so the first fight doesn't hitch) also gets a mask (glow, carve order, impression, crumble noise). `shaders/rune_stone.gdshader`: the stone lit like the world (sits in the dark with the ground), only the cuts and cracks glow. Life: dust and chips as it's cut, the cuts light in stroke by stroke (0.45 s), a faint glow at rest throbbing with the heartbeat; on each echo the cuts flare bright (hot core), a light flashes and blue sparks rise; when spent the glow dies (0.35 s), the stone crumbles in patches with a burst of grit (0.7 s, rim last) and a faint dark impression of the rim and cuts stays for 40 s (gone sooner when the zone ends). A cyan `LightSource` while it glows. The echoes themselves still look like the normal skill. Debug: `-- --runedemo --speed=0` lays one at the character's feet and spends its five echoes.
- **Picker icon** (`SkillIcons._echo_rune`, juiced like the other skill icons): the same stone, tilted a little, the cuts lit cyan from inside with a cold sheen round them, two broken rings rippling out (the echo), soft drop shadow.
- **Tree** (`EchoRuneTree`, `scripts/skills/echo_rune_tree.gd`; Jacob 2026-12-10), shaped like the rune stone: start where jera's two chevrons meet in the middle; an X of cracks runs out to the rim; spends **support points** (`Player.support_points_free()`, `points_free_for(skill)`: a support skill's tree uses the support pool, the tree screen says "Support points"). The echo starts at 50% of the main skill's damage (Jacob: 50% less from the start) and the tree wins it back. Paths mix (Jacob: yes), points permitting. All numbers placeholders.
  - Core, on the rune: Deeper Cut ×2 (+5% of the main hit per point, 3 each: up to 80%), Lasting Mark (+1 s, 3), Second Echo (+1 echo, 3).
  - **Melee, big AoE** (up-left): Wide Fracture (+15% echo sweep/shockwave area), Heavy Echo (+10% melee echo damage); **Shatter Ring** (a Cleave echo is a shockwave twice as wide), **Aftershock** (every echo sends a shockwave 0.4 s later, 3 m, half damage).
  - **Spell, projectiles** (down-right): Swift Glyph (+12% echo projectile speed), Arcane Echo (+10% spell echo damage); **Twin Echo** (each echo fires twice, fanned 12° each side), **Rune Volley** (the last echo bursts into 6 projectiles all round; with Cleave a double-wide shockwave).
  - **Ranged, attack speed** (down-left, off Second Echo): Quick Hands (+5% increased attack speed within 4 m of the rune), Short Delay (echoes 15% sooner); **Quickening Glyph** (20% more attack speed within 4 m), **Resonance** (+5% attack speed per echo for 4 s, up to 5). Given to the stats as the "Echo Rune" source (`AutoCombat._update_rune`).
  - **Bound Rune** (upper right, off Lasting Mark through 5 one-point nodes: Drifting Mark +10% range, Lingering Light +1 s): the farthest node (8 deep; Jacob: doesn't have to end a path, must be farthest). The rune slides along at the character's side instead of staying put.
  - Shockwaves: `EchoRune.shockwave()` (a cyan ring sweeping out over the ground, light flash; `RuneStoneArt.ring_texture()`), damage in `AutoCombat._shockwave`. Cleave's echo now always shows one.
  - Debug: `-- --skills --skillsint --runetree` opens the tree; `-- --supportpoints=N`; `--treepath=` works for it. `-- --runedemo` now fires real echoes of the equipped skill (aimed where the character faces), so the paths can be watched.
- **Not yet:** A ghostly look for the echoes. With Cleave the pack often dies before the echo, so it's not used (by the rule: no enemy in range, no echo).

## Frost Bloom (INT, Archivist level 1; Jacob 2026-12-11)

Jacob's sketch: an ice nova round the character split into sections, each bursting up as icy spikes leaning outward with a cold mist at their feet. Cold damage. Archivist tab, level-1 row, left of Echo Rune; any weapon; spell mana cost (6).

- **Numbers** (`FrostBloom`, `scripts/skills/frost_bloom.gd`; placeholders): 4 sections, 3.5 m radius (to an enemy's edge; it casts when an enemy is that close), 18 cold damage to each enemy in it, cast like Fireball's (0.34 s gather, burst at 60%). Scales with damage, spell damage, cold damage, area of effect, cast speed (`Player.skill_numbers`).
- **Hits** (`AutoCombat._frost_bloom` → `_bloom_layer` → `_bloom_done`): every enemy in a layer is hit once, even across a border (Fault Lines: once per section it touches). The first section is centred on where the character faces. `FrostBloom.touched` / `border_point` / `reach` / `ring` do the geometry (round and Glacier Line). Which sections touched an enemy (any layer) ends up in `AutoCombat.bloom_hits`. Echoes don't touch the Unspent Verses store.
- **Tree** (`FrostBloomTree`, `scripts/skills/frost_bloom_tree.gd`; Jacob 2026-12-11, names confirmed), shaped like the skill: a round centre (iron ring band) with the start "Cold Script" in the middle, four spiky ice wedges round it with seams between (rounded ends). Hubs on the centre's edge (3 points each): Cold Core (damage +8%) into Sections and Frost, Quick Script (cast speed +6%) into Waves and Reach.
  - **Sections** (top left): Fracture (+1 section per point, 4 points: 4 → 8), then **Fault Lines** (the shotgun: an enemy across a border is hit by every section it touches), then **Event Horizon** (needs Fault Lines: just before the burst, enemies are pulled onto the nearest border of the layer they stand in, 0.12 s; the burst waits).
  - **Waves** (top right): Second Verse (+1 layer per point, 2 points: a ring 0.55 × radius wide just outside the last, 0.15 s later, 60% damage), then **Unspent Verses** (every section that hit nothing in any layer comes back as an extra section on the next cast; that empowered cast's misses don't carry over; a faint rune bobs over each missed section and flares on the empowered cast; the extra sections also count for the reach).
  - **Frost** (bottom right): Rime (5% freeze chance per point, 3), Bite (damage +8% per point, 3), then **Absolute Zero** (+10% freeze chance; a frozen enemy that is hit shatters: 50% more damage, the ice breaks, and shards hit every enemy in the sections beside it for 50%).
  - **Reach** (bottom left): Spread (radius +8% per point, 3), Chill (enemies hit 10% slower per point for 2 s, 3), then **Glacier Line** (the sections are boxes in a row ahead, 1.6 m long and 2.4 m wide each (scale with radius), starting 0.3 m ahead; more sections, a longer line; layers carry the line on past its end; it combines with Fault Lines and Event Horizon (pulled onto the cross borders)).
  - Freezing: `Enemy.freeze(seconds)` (1 s: no moving, no attacking, a wind-up is cut off, a glassy ice overlay, `EnemyBody.ice`), `is_frozen()`, `thaw()`.
  - Defaults Jacob didn't pick (2026-12-11): Absolute Zero as the freeze big node, layers at 60%, Glacier Line combining with Event Horizon.
  - Debug: `--treepoints=40 --treepath=hub_sections,fracture,...` (an id per point).
- **Cast:** the carve gesture (no fireball in the palm); a cold Ansuz rune is drawn stroke by stroke in the air above the head (`FrostBloomFx.air_rune`, `shaders/air_rune.gdshader`), flares at the burst and fades.
- **Burst** (`FrostBloomFx.burst`, one call per layer): spikes by area (one per 0.6 m², 3 to 24 per section, at most 160; more sections = the same area cut finer); Glacier Line: boxes in a row, bursting one after another along it, scattered over each wedge and kept off the borders, leaning outward, taller farther out; the outer ones rise a moment later so it opens like a bloom (one MultiMesh, `shaders/ice_spike.gdshader`: glassy, dark void core, bright cold edges and tips; up 0.12 s, hold 0.45 s, sink 0.3 s). Glowing seams on the ground mark the borders; a cold mist rolls out (`shaders/frost_mist.gdshader`, three low layers); a frost ring, a few ice shards, a cold light flash. Damage numbers are pale ice-blue (`DamageNumber.Style.COLD`, `Enemy.take_hit(..., cold = true)`).
- **Echo Rune:** echoes it from the rune's spot (spell share), its first section towards the target.
- **Sound:** placeholders (spark while drawing, a quieter fire burst on the burst); no ice sound in the project yet.
- **Icon:** the nova from above: four wedges of three ice crystals, dark seams, cold glow, a rune glint in the middle (`SkillIcons._frost_bloom`).
- Debug: `--mainskill=frost_bloom`.

## Skill levels (Jacob 2026-12-11)

The design doc's gem level bonus: skills gain XP and levels, and each level gives that skill one extra point for its own tree.

- **XP:** every kill's XP (the character's) is shared evenly over the equipped skills, supports included (`Player._share_skill_xp`, from `gain_xp`; it still runs at the top character level). Unequipped skills keep their level and XP.
- **Levels:** 0 (new; Jacob: start at 0, so level 10 = 10 points and no free points) to 10 (`Progression.SKILL_MAX_LEVEL`). XP to the next level: 100, then twice as much a level (`skill_xp_to_next`; 51,100 in all to level 10, around character level 35 with two skills equipped; Jacob 2026-12-11: the pace sounds good).
- **Points:** one per level for that skill's tree only (`Player.skill_bonus_points`). A tree spends its own points first, then the shared pool (`_spent_in` counts only what a tree spent beyond its own points; `points_free_for` / `points_total_for` include them).
- `Player.skill_levels`, `skill_xp`, `skill_level(id)`, `skill_xp_ratio(id)`, `gain_skill_xp(id, amount)`, signal `skill_leveled(skill, level)`.
- **Shown:** the level in the top right corner of each skill's spot and equipped square (nothing at level 0); the details show "Level N · +N tree points" with a thin gold XP bar; each equipped square has an XP bar along its bottom; the tree screen's header reads "Lv N · Points free / total"; a level-up shows a gold note on the HUD under the character's banner ("Frost Bloom  Level 3", "+1 point in its tree each level"), one per skill (it raises the number if it's still up), several skills stack. The picker refreshes when a skill levels.
- No save game yet: skill levels reset on restart, like the character's level.
- Debug: `--skilllevel=frost_bloom:5` (repeatable).

## Skill slots (Jacob 2026-12-11)

- Four slots, any mix of main and support skills (`Player.slots`, `slots_open`). Two open at the start; the third opens after Act 1's boss, the fourth after Act 2's. No bosses yet: for now `World._finish_zone` opens them at the end of the act's last zone (`Player.unlock_slots_for_act`; Jacob OK'd this until bosses exist).
- `equip_skill(id)` puts a skill in the first free open slot (false if full); `unequip_skill(id)`; `is_equipped`, `has_support`, `main_skills()`.
- **Main skills take turns** (Jacob): `active_skill()` is the one whose turn it is, `next_turn()` after each attack lands (AutoCombat). Echo Rune echoes every attack. With none usable (wrong weapon), `_ensure_attack()` puts the weapon's default skill in (so the character keeps fighting). The blade is sheathed while no equipped skill swings it.
- Picker: see ui.md "Skill picker" (the four squares). Debug: `-- --slots=N` opens N slots, `-- --equip=a,b` equips skills at start., `-- --mainskill=<id>` puts that skill in slot 1 instead of the starting attack (e.g. `--mainskill=fireball --xp=200000`; fireball needs level 10; with `--equip=echo_rune --runedemo --speed=0` it throws fireballs in one spot).

## Life Flask (support skill, DEX; Jacob 2026-12-11)

- **Blood leech** (Jacob: not a cooldown, not spammable): every kill sends a stream of blood from the corpse up to the HUD flask (`World.blood_drained` -> `Hud.blood_stream` -> `HudFlask.stream_from`); when it lands the flask fills 10% (`Player.drain_blood`, `flask_fill`). Only a full flask can be drunk; the character drinks it when life falls under 50% (`Player._update_flask`, `drink_flask`). Blood leech always works while it's equipped.
- **Base effect:** deliberately weak: heals 20 life over 2 s. Drinking: the HUD flask pours itself into the life globe (ui.md "HUD flask"); the heal starts as the blood lands (`LifeFlask.POUR_DELAY` 0.45 s, `Player.flask_drunk`); in the world a red ring of blood mist pulls into the character with a red light flash (`LifeFlask.drink_fx`), `spark` sound (placeholder). Debug: key F drinks now, `-- --flask=0.9` starts it filled.
- Code: `LifeFlask` (`scripts/skills/life_flask.gd`, constants), `LifeFlaskTree` (`scripts/skills/life_flask_tree.gd`). Picker: DEX tab row 0, col 0; painted icon (`SkillIcons._life_flask`: a round glass flask of glowing blood, corked, a drip down the neck); its loadout square fills with blood as the flask fills.
- **Tree** (support points), shaped like the flask: start at the cork; three generic small nodes down the neck (Potency +10% flask effect, Blood Leech +15% fill per kill, Thin Blood: the heal lands 25% faster; 3 points each). In the body it splits two ways (two small nodes each: duration / effect on the left, effect / fill on the right) to a choice of four big nodes per side; **one per side** (`SkillTree.TreeNode.group`, `blocked()`; the screen says "Only one choice on this side"), so with the points you get one defensive and one offensive (Jacob).
  - Wording (Jacob): "Remove base flask effect. While drinking: ..." Defensive: 40% increased armour, 40% increased evasion, +30 force field; **Life** is the only node that adds to the base: +20 heal, kept even when the other side removes the base (Jacob: Life alone heals 20 + 20; Life + a removing choice keeps Life's 20). Offensive: +1 projectile (new stat `projectiles`: more arrows, fanned extra fireballs), 25% increased area of effect, 30% increased damage, Mana (restores 40% of maximum mana).
  - Buffs last 4 s, scaled by flask effect (values) and buff duration; they go to the stats as the "Life Flask" source. All numbers placeholders.
  - Debug: `-- --skills --skillsint --opentree=life_flask` opens its tree.

## Mana cost

- Jacob (2026-12-11): every skill costs mana, spells about double. `SkillData.mana_cost`; `SkillCatalog.ATTACK_COST` 3 (Cleave, Multishot), `SPELL_COST` 6 (Fireball, Echo Rune). Placeholders. The Life Flask costs nothing (it runs on blood from kills).
- Paid when the skill starts (`Player.pay_for`; `AutoCombat._process`). Echoes, extra projectiles, Split / Chain fireballs are free.
- Out of mana: `Player.ready_skill()` takes the skill whose turn it is, or the next equipped main skill there's mana for (the turn moves to it); none: the character waits until mana comes back. If there's no mana for the Echo Rune, the main skill goes ahead without it.
- Shown in the picker: "6 mana · Needs: ..." beside the name, a "Costs N mana" summary line and "Mana cost" first in Info.
- With the base 40 mana and 2 regen: about 6 fireballs, then one every 3 s.
