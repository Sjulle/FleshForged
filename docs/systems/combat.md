# Combat (test enemies + basic auto-combat)

Start of step 2. Enemies don't attack back yet (the character has no life). Idle pathing comes next.

## Files

- `scripts/enemies/enemy.gd` (`Enemy`): a 3D body (`EnemyBody`, was a pixel billboard sprite), blob shadow, health bar above the head (shown once hurt, drawn on top), white flash (0.08 s), flinch and knockback on hit, gory death. Turns to face the character once it charges or is in a fight. Doesn't walk: it sits in `World`'s scenery and slides with the ground. In group `enemies`. `setup(kind)` before adding.
- `scripts/enemies/enemy_body.gd` (`EnemyBody`, high fidelity Phase 3): the body built from shapes in code (scaled balls, swept segments, `PropMesh.horn`) and drawn in the world with the prop shader, so it is lit by the real lights. Leans back toward the camera (`LEAN` 0.3) to read standing up. Legs and arms: two segments placed every frame by a two-bone IK toward a foot or hand target that cycles with the gait. Own materials (`_mat`): near-black wet chitin, a pale grey-pink dead "hide" (Scorn), PropBase's flesh, bone, wound, raw and throat; all with `real_scale` 2.5 (noise follows each part's real size), thin veins (`vein_cut` 0.95) and soft bulges on flesh (`lumpy` 0.04 m). Flash = a white overlay on every part.
  - **Crawler** (0.8 m): red flesh abdomen with chitin plates, chitin thorax and head, red eyes, bone jaws, five bone spikes, six legs in a scuttling tripod gait (idle twitching 1.2 to 6.5 steps/s running).
  - **Brute** (1.85 m): pale hide; pelvis, belly, big chest leaning forward, open wet cavity behind four ribs and a breastbone, small raw head with sunk eyes between huge shoulders with bone horns; short thick legs, long heavy arms with fists swinging against the legs; breathing and head turns when idle.
- `scripts/combat/auto_combat.gd` (`AutoCombat`): created by `World`. Triggers the cleave, applies hits, blocks the march, hit-stop and camera shake.
- `scripts/combat/arrow.gd` (`Arrow`): one arrow in flight (see Bow below). `Arrow.flat_distance` (ground-plane distance from a point to a path) is shared with the fireball.
- `scripts/combat/fireball_projectile.gd` (`FireballProjectile`): one fireball in flight (see Fireball below).
- `scripts/fx/fx.gd` (`FX`): shared blob shadow material, fire art/glow/explosion/scorch (see `skills.md`), gore burst (CPUParticles3D, bits fall through the ground), blood splat (fades after 3 s + 2 s). Particle emitters are placed before they're added and started after (set after adding, a few bits came out at the parent's origin, right under the character).

## Enemies

| Kind | HP | Radius | Look |
| --- | --- | --- | --- |
| Crawler | 15 | 0.5 m | small, hunched, spidery legs, bone spikes, 32x24 px |
| Brute | 45 | 0.75 m | big torso, exposed ribs, heavy arms, small sunk head, 40x44 px |

Cleave does 20: a Crawler dies in one hit (the march carries on), a Brute takes three (the march stops).

## Spawning (`World`)

- Packs come from the zone (`ZoneLayout`, see `world.md` "Zones"): 2–5 monsters every 14–24 m along the main path, on it, off to the sides, or lurking further out (ambushes). 30% Brutes (`brute_chance`).
- **Swarming** (`Enemy`, Jacob: monsters come in from the sides and swarm the character): a monster waits until the character is within its `aggro` range (Crawler 9 m, Brute 8 m; ambushes 1.8×) or it is hit; then its whole pack charges (Crawler 3.2 m/s, faster than the character; Brute 1.9 m/s), stops when touching the character, and pushes away from other monsters so they crowd round it. Runs in its full gait (the Crawler scuttles, the Brute lumbers; the old `bob` stats are unused).

## Rules (`AutoCombat`)

- **Skill:** AutoCombat uses only `Player.active_skill()` (the equipped skill, if the weapon allows it; else nothing). Chosen in the skill picker.
- **Targeting:** the nearest enemy (edge) within the skill's reach, from any side; the character turns to it (`Player.facing`) and attacks, if not already attacking. Melee keeps the arc round the facing; the cleave's swing turns with it.
- **Fireball:** range 10 m. At the throw one fireball flies from the hand at the target's middle (straight ahead if it's gone). It bursts on the first enemy its path crosses (flat, + its own 0.2 m), on the ground, or after 13 m: 20 to the enemy hit, 10 to every other enemy within 1.2 m (edge), each knocked away from the burst. Hit-stop and trauma +0.5 (+0.65 with a Brute) if it hurt anything. Projectiles are placed before they're added (their embers start in the right place).
- **Bow:** range 9 m (edge) → `Player.multishot()`; it keeps walking. At the release, 3 arrows fan out (24°) from the bow at the target's middle (straight ahead if it's gone). Arrows live in `World`'s scenery (they line up with the enemies while the ground slides), hit the first enemy their path crosses (flat, segment vs radius), and stop unless they have pierce left. Hit: damage, the enemy's flash and knockback, a small gore burst, camera trauma +0.18 (+0.28 on a Brute), no hit-stop. A miss sticks in the ground for 1.2 s.
- **Reach (melee):** an enemy within 2.2 m (edge) → it turns to it and cleaves. The hit lands on every enemy inside the arc (2.2 m + radius, 140° + radius, round the facing) at that moment.
- **Blocking:** an enemy touching the character from any side (within 0.4 m of its 0.35 m radius) → `World.blocked` → it stops walking and fights. `World.marching` = not blocked and not debug-stopped.
- **Juice on a hit:** hit-stop (time scale 0.05 for 0.06 real seconds), camera shake via `Camera3D.h_offset/v_offset` (trauma +0.45, +0.7 if a Brute was hit; strength 0.12 m × trauma²).
- **Damage numbers** (`scripts/fx/damage_number.gd` `DamageNumber`, a `Label3D` since Phase 4: Cinzel Black (`UiFonts.heavy`), thick dark outline, no depth test; was pixel digits on `shaders/damage_number.gdshader`, now deleted; Jacob: add damage numbers): every `Enemy.take_hit` shows the damage (rounded) above the enemy's head. Pixel digits (3x5 made in code, bottom row a shade darker, dark outline) on a billboard drawn over everything; it pops up with a small sideways drift, overshoots in size and settles, floats up and dithers out after 0.75 s. Bone white for physical hits, orange for fire (`take_hit(..., fire = true)` from the fireball), a killing blow red and a bit bigger. Hits on the same enemy within 0.25 s stack up (higher, alternating sides). Size: 0.065 m per digit pixel, 0.085 for a kill (first try at 0.08/0.12 was far too big at the normal camera). No crits yet (they come with stats).

## Enemy attacks (2026-12-08, Jacob: "make mobs actually hurt me")

- `Enemy._attack` (after `_chase`): when touching the character (gap < 0.3 m) and its wait has run out, a monster winds up (pulls back and swells, chitter / growl), then strikes (a quick lunge) and calls `Player.take_damage` if still within 0.6 m. A cut-off wind-up (it dies, the player dies, it loses aggro) settles back.
- Placeholder numbers (Jacob: keep for now): Crawler 4 damage, wind-up 0.35 s, every 1.1 s; Brute 12, 0.6 s, every 2.0 s (x0.9–1.15 random). Base life 50 (77 with the test passive points). These grow with the area level (stats.md "Levels and XP", Monster scaling).
- A hit on the character: red flash on the sprite, numbers over its head (red life, blue FF; `DamageNumber.Style.HURT` / `SHIELD`), wet thud, camera shake (`World._on_player_hurt`).
- **Death** (Jacob: restart from zone 1 for now): `Player.died` -> `World._on_player_died`: the march stops (`dying`), AutoCombat stops, the body slumps dark with a blood splat and gore; the HUD fades to red with "You died"; after 3 s the run starts again at zone 1 (`zone_number = 0`, `_start_zone()`), `Player.revive()` refills life, mana and FF. Level and XP are kept.

## Loot

A kill can drop an item (Crawler 8%, Brute 25%); see inventory.md "Loot".

## Debug

`-- --brutes` at launch: only Brutes (test blocking). `-- --auto-cleave`: the Player's debug auto-attack (see `skills.md`). `-- --bow` / `-- --bare`: start with the bow / bare hands (Fireball).

## Armour and evasion (2026-12-10, Jacob: "yes that is fine for now")

- `Player.take_damage(amount, attacker_level)`: monsters pass their level (`Enemy.level` = area level).
- **Evasion:** chance to dodge a monster's hit completely = evasion / (evasion + 50 x its level), max 75%. A dodge shows "Evade" (pale grey-green, smaller) over the character. Starting kit (~30 evasion): 38% vs level 1, 5% vs level 12.
- **Armour:** cuts each hit by armour / (armour + 10 x the hit), max 90% (PoE style: better against small hits). 30 armour: 43% off a 4 hit, 20% off a 12 hit.
- Then force field, then life, as before. All monster hits count as physical for now. Numbers are placeholders.
- The stats sheet has a Defence section (armour, evasion, what they do against a hit of 20 and a monster of your level).
