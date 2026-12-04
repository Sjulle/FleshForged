# World and layout

## Files

- `project.godot`: viewport 720x1280, stretch `canvas_items` + `expand`, window override 450x800 on PC, handheld orientation portrait, Compatibility renderer, nearest texture filter.
- `scenes/main.tscn` + `scripts/main.gd`: root; wires `World.distance_changed` to `Hud.set_distance`.
- `scenes/world.tscn` + `scripts/world.gd` (`World`): the 3D march.
- `shaders/scrolling_ground.gdshader`: striped path, dark sides, distance fade; `offset` uniform = metres marched.
- `scenes/player.tscn` + `scripts/player.gd` (`Player`): `Sprite3D` (billboard fixed Y, pixel size 0.05) with a generated 24x36 placeholder texture and a walking bob.
- `scenes/hud.tscn` + `scripts/hud.gd` (`Hud`): top bar "Act 1 · Zone 1  N m", bottom panel (bottom 25% of the screen) as a placeholder for skills/inventory/menus.

## How the march works

- The player and camera never move. `World` adds `march_speed * delta` (2.5 m/s) to `distance`, feeds it to the ground shader's `offset` (the stripes slide toward the camera), and moves every scenery prop toward +z by the same amount.
- Scenery: placeholder flesh-red pillars, a pair every `prop_spacing` (4 m) at `spawn_z` (-70), freed past `despawn_z` (+9). The road ahead is pre-filled on start.
- `World.marching` / `Player.walking` stop the march (for combat stops later).

## Camera

- `Camera3D` at (0, 6.5, 6), tilted 35° down, FOV 55 with **keep width** (so the road is equally wide on every phone; taller screens just see more road).
- The player stands at the origin, about 60% down the screen, above the bottom panel.
