# World and layout

## Files

- `project.godot`: viewport 720x1280, stretch `canvas_items` + `expand`, window override 450x800 on PC, handheld orientation portrait, Compatibility renderer, nearest texture filter.
- `scenes/main.tscn` + `scripts/main.gd`: root; wires `World.distance_changed` to `Hud.set_distance`.
- `scenes/world.tscn` + `scripts/world.gd` (`World`): the 3D march.
- `shaders/scrolling_ground.gdshader`: striped path, dark sides, distance fade; `offset` uniform = metres marched. The road is 60 m wide (`path_half_width` 30) so it fills the screen at every distance; its edges only show far off, fading into the fog. The ground plane is 160x90 m.
- `scenes/player.tscn` + `scripts/player.gd` (`Player`): the paper-doll character with a blob shadow and a walking bob. See `docs/systems/character.md`.
- `scenes/hud.tscn` + `scripts/hud.gd` (`Hud`): top bar "Act 1 · Zone 1  N m", bottom panel (bottom 25% of the screen) as a placeholder for skills/inventory/menus.

## How the march works

- The player and camera never move. `World` adds `march_speed * delta` (2.5 m/s) to `distance`, feeds it to the ground shader's `offset` (the stripes slide toward the camera), and moves every scenery prop toward +z by the same amount.
- Scenery: placeholder flesh-red pillars standing on the road as ruins, 3–9 m either side of the centre (the middle lane stays clear for enemies), a pair every `prop_spacing` (4 m) at `spawn_z` (-70), freed past `despawn_z` (+9). The road ahead is pre-filled on start.
- `World.marching` (= not `blocked` by an enemy and not `debug_stopped` by key 4) drives `Player.walking`. Enemies and effects live in `Scenery` too, so they slide with the ground. Enemy spawning: see `docs/systems/combat.md`.

## Camera

- `Camera3D` at (0, 9, 3.8), tilted 45° down (a hybrid of top-down and third-person; the road still runs to the horizon), FOV 55 with **keep width** (so the road is equally wide on every phone; taller screens just see more road).
- The player stands at the origin, feet about 72% down the screen, fully visible just above the bottom panel (which starts at 75%).
- Tuning: move the Camera node's Y for height and its X rotation for tilt; move its Z so the feet stay just above the panel.
