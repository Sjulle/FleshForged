# Performance (Phase 5: phone performance)

Goal: the high-fidelity look on phones. Measured first, every change benched before and after on the same seed.

## Tools (debug builds only)

- **`PerfOverlay`** (`scripts/debug/perf_overlay.gd`, added by Main): **F3** (or `-- --perf`) shows FPS, frame time, the quality level, draw calls, visible objects, triangles, enemies, nodes and live particle systems. **F4** cycles the quality level (High → Medium → Low). On a phone (debug build) the readout shows from the start and tapping it cycles the quality level.
- **Bench:** `-- --seed=3 --bench=40 --bench-out=<file>` plays 40 s uncapped (vsync off), logs one line per second (FPS, worst frame, draw calls, objects, triangles, enemies, particles) and every 10 s what the visible 3D objects belong to (`SpineProp 560  EnemyBody 228 …`), then writes the summary (average FPS, the worst 1 % of frames, the worst frame) and quits. Default file `user://bench.txt`. Combine with `--quality=`.
- `-- --nomerge`: skip `MeshMerge` (to compare the look).

## What was slow and what changed

- **Draw calls:** a spine prop was ~150 separate meshes (vertebrae, hooks, wires, blobs…), so the loaded scenery was ~2,200 meshes and 500–900 draw calls. **`MeshMerge`** (`scripts/world/mesh_merge.gd`) merges a node's meshes into one mesh per material. Each vertex keeps its part's own local position (`CUSTOM0`) and scale (`CUSTOM1`), and `prop.gdshader` uses those, so noise, lumps and swell look exactly as before (checked side by side). Props call `PropBase._merge_static(keep)` at the end of `_ready` (spines keep their squeezing joints and mouth rings; machines, ruins, giant skeletons merge everything). Enemy bodies merge the parts fixed to the torso and those fixed to the head (`EnemyBody._merge_rigid`); the IK limbs stay separate.
- **Off-screen props sleep:** every merged prop gets a `VisibleOnScreenNotifier3D`; off screen it stops processing (no squeeze waves, drips, gushes or sparks). Most loaded scenery is outside the view.
- **Cell building spread over frames:** building a cell with its props took up to ~50 ms in one frame. `World` now queues the scenery (`_queue_add`) and adds it at ~3 ms per frame (`BUILD_BUDGET_MS`); on a new zone everything is built at once.
- **Painted UI cached on disk:** `UiCache` (`scripts/ui/ui_cache.gd`) saves every painted frame, ornament, icon and eye lump as a PNG in `user://ui_cache/<version>/` (~1.2 MB). Painting all of them takes ~1.5 s; loading them back takes ~35 ms. The version is a hash of the painting scripts, so changing the art repaints it on the next run (old versions are deleted); exported games use the game and engine version. Startup on PC: 2.4 s the first time, 1.5 s after that.

Bench on Jacob's PC (seed 3, 40 s, High): **before** average 317 FPS, 1 % low 204, worst frame 18.9 ms, draw calls avg 547 / max 910, 152 particle systems live. **After** average 426 FPS, 1 % low 241, worst 15.8 ms, draw calls avg 391 / max 565, 112 particle systems. The PC is limited by the CPU (~2.2 ms a frame of scripts), so the GPU savings of the lower quality levels don't show here; phones are the real test. Now and then a single 140 ms frame shows up at random times in a run (not tied to the game; likely other programs on the PC).

## Quality levels (`Quality`, `scripts/settings/quality.gd`)

| | Low | Medium | High |
|---|---|---|---|
| 3D render scale (bilinear) | 0.6 | 0.8 | 1.0 |
| Particles kept | 50 % | 75 % | 100 % |
| Character picture | 256 px, no AA | 320 px, 2x MSAA | 384 px, 4x MSAA |
| Fine shader detail | off | on | on |

- Defaults: High on PC, Medium on phones. Saved in `user://settings.cfg` (no settings menu yet). Debug: F4, `-- --quality=low|medium|high`.
- The UI is never scaled (only the 3D world).
- Fine detail: global shader uniform `detail_level` (1 / 0). At 0, `detail_fade()` returns 0 and the ground skips pebbles, grit, stone pits and grain, flesh fibres and the smallest vessels.
- Particles: every `CPUParticles3D` is thinned as it enters the tree (`node_added`).
- Frame rate: phones cap at 60 FPS (`battery_saver`: 30); a window in the background runs at 15 FPS; on PC vsync paces it.

## Android

- `export_presets.cfg` (git-ignored, local) has an **Android** preset: arm64, `build/FleshForged.apk`, immersive, package `com.fleshforged.game`. `project.godot` imports ETC2/ASTC textures (needed for Android).
- To export, this PC still needs the Godot 4.7.2 export templates, a Java JDK 17 and the Android SDK, set in Editor Settings → Export → Android (the SDK path there points to a folder that doesn't exist yet).

## Working rule (Jacob, 2026-12-07)

- **60 FPS on phones whenever possible** (30 only as the battery saver).
- **Optimize as we go:** new features use the cheap patterns from the start (merge still meshes with `MeshMerge`, cache painted textures with `UiCache`, sleep off screen, spread heavy building over frames). After each bigger feature, run the bench (`--seed=3 --bench=40`) and note it in the handoff if it got clearly worse. No fine-tuning without a phone measurement.
- **Budgets on PC (High, the bench):** draw calls on screen ≤ ~400, live particle systems ≤ ~120, average frame under ~3 ms, no hitches over ~16 ms.
- Phone test later, once more is built (Jacob: "lets test later and add more stuff").

- **Body passive screen:** layered drawing (see passives.md "Body screen"); per-frame draw cost dropped from ~72 ms to ~8 ms zoomed out.

## Not done yet / ideas

- Spine joints (one mesh each, they squeeze on the beat) could move into the shader to merge them too.
- The ground shader is the biggest cost per pixel; tune it after a phone test.
- A settings menu for the quality level and battery saver.

## Background frame rate (2026-12-10, Jacob: the game lagged a lot when the window wasn't selected)

- It was on purpose: an unfocused window dropped to `BACKGROUND_FPS` (15). Now only with `Quality.throttle_background` ("Slow in background" in the settings panel; off by default on PC, on on phones) or when the window is minimized (checked again 0.3 s after the focus goes). Saved in `user://settings.cfg` ([graphics] throttle_background).
