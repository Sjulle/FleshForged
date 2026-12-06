# Combat (test enemies + basic auto-combat)

Start of step 2. Enemies don't attack back yet (the character has no life). Idle pathing comes next.

## Files

- `scripts/enemies/enemy.gd` (`Enemy`): billboard sprite (pixel size 0.04, pivot at the feet), idle bob, blob shadow, health bar (shown once hurt, drawn on top), white flash (0.08 s) and knockback on hit, gory death. Doesn't walk: it sits in `World`'s scenery and slides with the ground. In group `enemies`. `setup(kind)` before adding.
- `scripts/enemies/enemy_art.gd` (`EnemyArt`): code-drawn art, front view (they face the character), same style as the character. Plus a white silhouette for the flash.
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

- Groups of 1–3, spread about 1.6 m apart around the middle of the road, every 8–15 m (`enemy_gap_min/max`). 30% Brutes (`brute_chance`).
- At start the road from 14 m ahead to the far end is pre-filled, so the first fight comes after about 5 s.

## Rules (`AutoCombat`)

- **Skill:** AutoCombat uses only `Player.active_skill()` (the equipped skill, if the weapon allows it; else nothing). Chosen in the skill picker.
- **Fireball:** same targeting as the bow with Fireball's range (10 m, 120°). At the throw one fireball flies from the hand at the target's middle (straight ahead if it's gone). It bursts on the first enemy its path crosses (flat, + its own 0.2 m), on the ground, or after 13 m: 20 to the enemy hit, 10 to every other enemy within 1.2 m (edge), each knocked away from the burst. Hit-stop and trauma +0.5 (+0.65 with a Brute) if it hurt anything. Projectiles are placed before they're added (their embers start in the right place).
- **Bow:** the nearest enemy within 9 m (+ its radius) in a 120° cone ahead → `Player.multishot()`, if not already attacking; it keeps walking. At the release, 3 arrows fan out (24°) from the bow at the target's middle (straight ahead if it's gone). Arrows live in `World`'s scenery (they line up with the enemies while the ground slides), hit the first enemy their path crosses (flat, segment vs radius), and stop unless they have pierce left. Hit: damage, the enemy's flash and knockback, a small gore burst, camera trauma +0.18 (+0.28 on a Brute), no hit-stop. A miss sticks in the ground for 1.2 s.
- **Reach (melee):** an enemy inside the cleave's arc (range 2.2 m + its radius, 140° + its radius) → cleave, if not already attacking. The hit lands on every enemy in the arc at that moment.
- **Blocking:** an enemy within 0.4 m (edge) in front and in the lane (±0.6 m + radius) → `World.blocked` → the march stops. `World.marching` = not blocked and not debug-stopped.
- **Juice on a hit:** hit-stop (time scale 0.05 for 0.06 real seconds), camera shake via `Camera3D.h_offset/v_offset` (trauma +0.45, +0.7 if a Brute was hit; strength 0.12 m × trauma²).

## Debug

`-- --brutes` at launch: only Brutes (test blocking). `-- --auto-cleave`: the Player's debug auto-attack (see `skills.md`). `-- --bow` / `-- --bare`: start with the bow / bare hands (Fireball).
