# Skills

Three test skills so far, one per play style, picked in the skill picker (`docs/systems/ui.md`).

## Skill data

- `scripts/skills/skill_data.gd` (`SkillData`): id, name, style, row (0 = bottom), col, description, weapon need (`ANY`, `MELEE`, `BOW`), stat lines.
- `scripts/skills/skill_catalog.gd` (`SkillCatalog`): the styles (Warrior, Archer, Mage), a 3×5 grid per style, row unlock levels `ROW_LEVELS` = 1, 5, 10, 20, 30 (placeholders), and the skills. Cleave (Warrior, sword or axe), Multishot (Archer, bow), Fireball (Mage, no need) each sit in the middle of the bottom row. Stat lines are read from the skills' own constants.
- `Player`: `level` (1 for now), `equipped_skill`, `can_use(skill)` (row level and weapon), `equip_skill(id)`, `active_skill()` (the equipped skill if usable, else none, so no attacks), `weapon_kind()`, signal `loadout_changed`. Fireball can be cast with a sword in hand (the fireball forms in the sword hand).

## Cleave (frontal)

- `scripts/skills/cleave.gd` (`Cleave`): the numbers in one place. Wind-up 0.22 s, strike 0.09 s (hit at 60%), follow-through 0.08 s, recover 0.3 s; range 2.2 m; arc 140°; damage 20.
- `Player.cleave()` → `PaperDoll.play_cleave(...)`. Upper body only; the legs keep walking (a one-shot kill doesn't stop the march).
- **Motion** (`PaperDoll.CLEAVE_WINDUP`, `CLEAVE_STRIKE`, `CLEAVE_FOLLOW`): a frontal sweep seen from behind. Wind-up: crouch, torso twisted and shifted right, sword pulled back to the right, left arm out. Strike: whips forward (up the screen, over the top, where the arm looks shorter) and across to the left, a ~200° arc, body stretching; torso twists hard left. Follow-through: overshoots further left and slams down (squash). Recovery eases back into the low-guard carry (the arm drops down, not back over the top).
- **Hand-off with the carry:** the wind-up and recovery poses get their grip moved by whole turns (`PaperDoll._short_way`) so the blade turns the short way between the weapon's carry and the pose, never round through the body (the forward low-guard carry needs one turn on the wind-up). Each pose has `front` (1 = blade in front of the character, drawn behind the body): wind-up 0 (on top, beside the body), strike and follow-through 1 (it passes over the top and ends behind the body).
- **Blade smear** (`PaperDoll._update_smear`): a pale ribbon between recent blade positions during strike and follow-through, fading over 0.09 s. Only with a main-hand weapon. The span comes from the weapon (the long axe smears only its head; see `character.md`).
- **Weapons:** sword and long axe use the same carry and swing so far (a weapon can set its own carry, see `character.md`; the wind-up starts from it). Per-weapon-type swing feel (timing, weight) is a possible later step.
- **Ground swoosh** (`Player._spawn_cleave_swoosh`): a pixel crescent the size of the arc, starts with the strike (`PaperDoll.strike_started`) and is revealed right to left with the blade (shader `reveal`), bright leading edge, then fades in 0.2 s.
- `PaperDoll.attack_hit` → `Player.attack_hit` fires at the hit moment; `AutoCombat` deals damage there and triggers the cleave when an enemy is in reach (see `combat.md`).
- Earlier version: the sword was fixed to the forearm pointing up, so it pointed backwards in the swing and never swept an arc.

## Multishot (bow)

- `scripts/skills/multishot.gd` (`Multishot`): the numbers. Draw 0.3 s, hold 0.06 s (arrows leave at its end), flick 0.08 s, recover 0.25 s; range 9 m (edge) within a 120° cone ahead; 3 arrows fanned over 24°; pierce 0; 8 damage per arrow (Crawler: two arrows, Brute: six); arrow speed 22 m/s; `LAUNCH_OFFSET` = where the raised bow shows on screen. Arrow count and pierce are plain numbers on purpose: the skill tree will raise them (Jacob's plan).
- `Player.multishot()` → `PaperDoll.play_shot(...)` (upper body; the legs keep walking). At the release `Player.attack_hit(&"multishot")` → `AutoCombat` looses the arrows at the target (see `combat.md`).
- **Motion** (`PaperDoll.SHOT_DRAW`, `SHOT_RELEASE`): the bow arm reaches forward and up-left so the bow stands beside the head (behind the body); the right elbow goes up and out and the forearm slopes down to the cheek (a clear V); slight crouch. Hold: small tremble. Release: the string snaps back with a decaying wobble, the hand flicks out, the bow jumps, small body jolt. Recovery eases back into the carry.
- **Live string and nocked arrows** (`PaperDoll._update_bow`): Line2Ds, not art. The string runs tip to tip and is pulled to the right hand while drawing; the nocked arrows (one per arrow the shot fires, fanned) run from the string hand past the bow.
- **Juice:** pale puff at the bow on release, arrow streaks, small gore burst per arrow hit, a little camera shake per hit (no hit-stop).
- First draw pose had the right elbow level, so the forearm folded flat onto the upper arm and the arm read as straight.

## Fireball (bare hands)

- `scripts/skills/fireball.gd` (`Fireball`): the numbers. Gather 0.32 s, throw 0.08 s (leaves at 60%), follow 0.1 s, recover 0.3 s; range 10 m (edge) within a 120° cone ahead; speed 12 m/s; 20 damage to the enemy hit, 10 splash to every other enemy within 1.2 m of the burst (edge); `LAUNCH_OFFSET` = where the throwing hand shows on screen. The skill tree will change these later.
- `Player.fireball()` → `PaperDoll.play_cast(...)` (upper body; the legs keep walking). At the throw `Player.attack_hit(&"fireball")` → `AutoCombat` launches a `FireballProjectile` at the target (see `combat.md`).
- **Motion** (`PaperDoll.CAST_GATHER`, `CAST_THROW`, `CAST_FOLLOW`): gather: the right hand comes up beside the right shoulder, palm up, the left arm reaches forward to aim, body twisted right and crouched; the fireball grows in the palm (`PaperDoll._update_orb`: the 16 px fire art plus a glow, flickering, gone at the throw). Throw: the right arm snaps forward, the left pulls back down, body stretches. Follow: a little further, a small slam. Recovery eases back into the walk.
- **In flight:** flickering pixel fireball with a glow and rising embers left behind.
- **Burst** (`FX.spawn_explosion`): the fireball swells to the blast's size and fades (the big moment), fire bits, smoke, a flash in the air and on the ground, a scorch mark (the blood-splat shape tinted near-black, `FX.SCORCH_TINT`). Hit-stop and camera trauma +0.5 (+0.65 with a Brute) when it hurts something.
- **Glow rule:** additive glows draw first (`FX.glow_material`, render priority -1) and the fire on top (priority 1). Added onto the white-hot core, the colour overflowed and showed as a black dot.

## Debug keys

`Space` attack (the equipped skill) · `5` auto-attack every 1.5 s · `6` next test weapon (sword, long axe, bow, bare hands); if the equipped skill can't be used with it, the weapon's default skill is equipped. Launch with `-- --auto-cleave` to start with auto-attack on (used for render checks), `-- --axe` / `-- --bow` / `-- --bare` to start with that weapon. The debug look starts with the test sword.
