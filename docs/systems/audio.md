# Audio

Sounds from the Sonniss GDC Game Audio Bundles: royalty free, commercial use, no credit needed. The raw files may not be shared as a sound library. `assets/sounds/SOURCES.md` lists the original behind every file.

## Pipeline

- Source files: only the 67 needed files were downloaded (qBittorrent, into `C:\Users\Jacob\Downloads`).
- `tools/sound_prep.gd` cuts them. Run:
  `godot --headless --path . -s tools/sound_prep.gd -- "C:/Users/Jacob/Downloads"` (about 4 s).
  - `CUTS` in the tool: slot, file name part, segments (seconds), options (stereo, loop crossfade, peak, fade out).
  - Output is 48 kHz 16-bit mono (drones stereo), with 12 ms pre-roll, short fades, peak -1 dB (drones -3 dB) and seamless loop crossfades.
  - It writes `assets/sounds/<slot>/<slot>_<n>.wav` and SOURCES.md. Old files in a slot are replaced.
- Godot imports them as QOA (compressed), about 29 MB of WAV on disk.
- `tools/*` is left out of the export.
- The sound files are in git (Jacob's call: free to use; the repo is public).

## Playing: `Sfx` (`scripts/audio/sfx.gd`)

- `Sfx.play(&"slot", where)` plays at a point in 3D. Without a point it plays flat.
- `BANK` sets each slot's volume, pitch spread, max voices, cooldown, bus and distance.
- Every play is a random variant, never the same twice in a row, with a slight pitch change.
- Pools: 24 3D players and 6 flat players. The oldest voice of a slot is cut when its limit is hit.
- The listener sits on the character (+1 m), turned like the camera. Panning is gentle (0.6) because of the portrait view.
- Buses: Sfx, Ambience and Ui under Master, for a volume menu later. UI sounds play flat on Ui, and still play while the game is paused.
- `Sfx.looped(slot)` gives a looping copy (torches, drones).

## Background: `Ambience` (`scripts/audio/ambience.gd`)

- A drone per zone (4, none with clanks), picked by the zone seed, crossfading over 3 s, low (-19 dB).
- Heartbeat: lub and dub on the world's pulse (`Heartbeat`), timed to land on the shaders' throb.

## Sounds on things: `SoundSpot` (`scripts/audio/sound_spot.gd`)

Jacob: background sounds that don't come from anything you can see are just noise, so each must come from a thing in the world, and be heard only close by.

- `SoundSpot.add(prop, slot, where, every)` makes either a loop or a one-shot repeated at random intervals. It plays only within the slot's distance (`Sfx.hears`).
- It pauses with its prop, since props sleep off screen, so you only hear things you can see.
- Machines (not barrels): the clattering machine loop, very low (-30 dB, 14 m; Jacob: "still quieter"). Jacob: the "iron drum" clanking, kept quiet in the background.
- Oil leaks (machines, road obstacles) and the bridge girders drip, heard within 14 m.
- Sparks: every spark from a cut cable (`PropBase._tick_sparks`) plays a short electric crackle within 12 m (13 snaps; Jacob asked for spark sounds).

## Hooks

| Slot | Where |
|---|---|
| swing | cleave strike start (player) |
| bow_draw, bow_release | Multishot draw and release (player) |
| arrow_hit | arrow hits an enemy |
| fire_charge, fire_cast | Fireball (player): one charge, one cast (the WHOOSH Ball Crackle); fire_charge -15 dB, fire_cast -12 dB, one voice each |
| fire_burst | fireball burst: 2 cuts of 1.4 s with a 0.5 s fade, -9 dB, 2 voices, 0.15 s cooldown (Jacob: very loud, like several sounds clipping over each other) |
| step, step_flesh | footsteps: stone on the trail (12 dirt and gravel steps; the metal-plate steps were removed, Jacob: they sounded like a loud metal drum; steps lowered to -29 dB, flesh steps -27 dB, Jacob: "less loud", then "still lower"); off it, wet flesh with chance `corruption * 0.5` (World sets `flesh_underfoot`) |
| flesh_hit | enemy hit (not fire) |
| gore | enemy death |
| growl, chitter | enemy notices the character (Brute / Crawler) |
| torch | crackle loop on each torch (12 m) |
| drone, heart_lub, heart_dub | Ambience |
| machine, drip, spark | props, via SoundSpot / `_tick_sparks` (see above) |
| ui_press | every button: HUD Skills, picker style tabs, skill spots, Info, closes, Equip when it can't equip (knuckle and bone cracks; Jacob: one sound for all buttons) |
| ui_confirm | equipping a skill (instead of the crack), with the blood burst (crunchy squish) |

## Sound board (debug)

- F2 (or `-- --sounds`) opens it, and the game pauses.
- Each slot has a button per variant file, played at the slot's volume.
- To drop or swap a variant: edit `CUTS` in the prep tool and run it again.

## Open

- UI: no hover sound for now (gets tiring); the gore eyes are silent (Jacob may want a faint wet blink).
- Jacob's listen: which variants to keep, and the volume balance.
- A volume menu (the buses are ready).
- Phone check: voice counts and CPU.

## Loudness

- A hard limiter on Master (`Sfx._make_buses`: ceiling -1 dB, release 0.12 s) squeezes many sounds at once (a burst killing a pack) instead of clipping. Added with the fireball fix: its sounds were long, loud and overlapped at the cast rate (~0.8 s), so they are now shorter, quieter and voice-limited (see the hooks table).

## Volume (2026-12-10, Jacob: a setting to turn the sound down)

- `SoundSettings` (`scripts/settings/sound_settings.gd`): one volume per bus (Master, Sfx "Effects", Ambience, Ui "Interface"), 0..1, saved in `user://settings.cfg` ([sound] master / sfx / ambience / ui), applied by `Sfx.setup` right after the buses are made. The bus gets volume² in dB (the slider feels even to the ear); 0 mutes the bus. Set from the settings panel (ui.md "Settings").
