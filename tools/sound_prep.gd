extends SceneTree
## Makes the game's sound files from the Sonniss GDC bundle downloads (Jacob's
## picks, see docs/systems/audio.md). Cuts the pieces listed in CUTS out of the
## original recordings (96 kHz, 24 bit, often several takes in one file),
## converts them to 48 kHz 16 bit (mono unless `stereo`), adds short fades,
## evens out the level, makes loops seamless (`loop`: the tail is crossfaded
## into the start), and writes `assets/sounds/<slot>/<slot>_<n>.wav` plus
## `assets/sounds/SOURCES.md` (which original each file came from).
## Run (replaces what's there):
##   godot --headless --path . -s tools/sound_prep.gd -- "<Downloads folder>"

const OUT := "res://assets/sounds"
const RATE := 48000
const PREROLL := 0.012  # Seconds kept before a cut's start (the attack).
const FADE_IN := 0.004
const FADE_OUT := 0.05
const PEAK := 0.89  # -1 dB.

## [slot, part of the file name, [[start, end] seconds ...], options]
## Options: stereo, loop (crossfade seconds), peak, fade_out.
const CUTS := [
	# Cleave: the blade's swing.
	["swing", "SWSH_Swing 3 Large 03", [[0.10, 0.62]], {}],
	["swing", "Fast Action Swish_HW 05", [[0.12, 0.50], [0.59, 0.98], [1.10, 1.50], [1.58, 1.98]], {}],
	["swing", "Whoosh_Cloth_Leather_Fight_174", [[0.14, 0.80]], {}],
	["swing", "gore - metal knife swing - 5", [[0.36, 0.80]], {}],
	["swing", "gore - metal knife swing - 4", [[0.18, 0.55]], {}],
	["swing", "Action Swish_HW 02", [[0.14, 0.75], [1.05, 1.65]], {}],
	# A blade (or arrow) biting into an enemy.
	["flesh_hit", "wet stab slash and remove from flesh - hard - 1", [[0.07, 1.2]], {}],
	["flesh_hit", "wet stab slash and remove from flesh - hard - 4", [[0.10, 1.3]], {}],
	["flesh_hit", "wet stab slash and remove from flesh - medium - 14", [[0.02, 0.8]], {}],
	["flesh_hit", "medium metal blade wet impact in to flesh", [[0.09, 1.0]], {}],
	["flesh_hit", "crunchy flesh impact and blood squirt", [[0.04, 0.85]], {}],
	["flesh_hit", "SWSH_Sword Slash Impact V2 Assorted 18", [[0.05, 0.95]], {}],
	["flesh_hit", "Long Two-Handed Axe Flesh Hit", [[0.0, 1.6], [2.42, 4.0], [4.82, 6.4]], {}],
	["flesh_hit", "GORE Impact stab dagger in bodyparts", [[1.26, 1.7], [2.38, 2.9], [3.91, 4.5]], {}],
	# An enemy dying: bones and guts.
	["gore", "flesh and bone crunch wet - hard - 4", [[0.45, 1.6]], {}],
	["gore", "flesh and bone crunch - hard - 5", [[0.10, 1.2]], {}],
	["gore", "bone break wet juicy - hard - 2", [[0.28, 1.05]], {}],
	["gore", "blood squirt wet - hard - 49", [[0.04, 1.6]], {}],
	["gore", "blood squirt wet - medium - 104", [[0.09, 1.3]], {}],
	["gore", "bone break and flesh tear dry - soft - 5", [[0.27, 1.2]], {}],
	["gore", "flesh guts gore movements wet - 22", [[0.12, 1.6]], {}],
	["gore", "GORE Crack bones crush and break", [[3.19, 3.9], [4.14, 4.9], [7.42, 8.2]], {}],
	# Multishot.
	["bow_draw", "string,functions,bolt", [[0.80, 1.40], [2.45, 3.1]], {}],
	["bow_release", "loose,crossbow1,carbonbolt", [[0.07, 0.62]], {}],
	["bow_release", "Pinakabow", [[0.25, 0.92]], {}],
	["bow_release", "Vaeyanbow", [[0.12, 0.82]], {}],
	["bow_release", "Hawk's Arrow Flies", [[0.40, 1.6]], {}],
	["bow_release", "PARTICLES_WHOOSH_Arrow 01", [[0.20, 1.2]], {}],
	["arrow_hit", "BOW Arrow Hit 05", [[0.12, 1.2]], {}],
	["arrow_hit", "wood beating flesh wet blood splat - soft - 4", [[0.04, 0.6]], {}],
	["arrow_hit", "wood beating flesh wet blood splat - medium - 11", [[0.04, 0.6]], {}],
	["arrow_hit", "wood beating flesh wet blood splat - soft - 14", [[0.04, 0.7]], {}],
	# Fireball.
	["fire_charge", "casting_charge_matter_grow_04", [[0.28, 0.7]], {"fade_out": 0.15}],  # Short: the gather is 0.32 s.
	["fire_cast", "WHOOSH Ball Crackle Small 02", [[0.28, 1.3]], {"fade_out": 0.25}],  # Only the short cast (Jacob: too loud, sounds piling up).
	["fire_burst", "Designed Fire - Impacts - Large, ignition", [[0.0, 1.4]], {"fade_out": 0.5}],
	["fire_burst", "Designed Fire - Swooshes - Burst", [[5.1, 6.5]], {"fade_out": 0.5}],
	["torch", "sm-fire-firewood-small-03", [[2.0, 14.0]], {"loop": 1.0}],
	# Footsteps: stone and dirt on the trail, wet flesh off it.
	["step", "PM_SDNG_Single_Step_Footstep_19", [[0.10, 0.62]], {}],
	["step", "PM_SDNG_Single_Step_Footstep_46", [[0.0, 0.6]], {}],
	["step", "PM_SDNG_Stereo_Walk_Seamless_Loop_1", [[0.15, 0.6], [0.7, 1.18], [1.26, 1.74], [1.87, 2.35], [2.45, 2.92], [2.98, 3.5], [3.64, 4.1], [4.23, 4.7]], {"fade_out": 0.1}],
	["step", "FS Ground Civilian Walk N03", [[0.0, 0.45]], {"fade_out": 0.1}],
	["step", "FS Ground Civilian Walk N05", [[0.0, 0.45]], {"fade_out": 0.1}],
	# No metal-plate steps: they boomed like a loud metal drum (Jacob, removed).
	["step_flesh", "Borax,Impact,Slime,Gore,Various16", [[0.02, 0.5]], {}],
	["step_flesh", "Borax,Impact,Slime,Gore,Various05", [[0.14, 0.7]], {}],
	["step_flesh", "Borax,Impact,Slime,Gore,Various22", [[1.2, 1.7]], {}],
	["step_flesh", "Borax,Impact,Slime,Gore,Various63", [[0.18, 0.6], [1.0, 1.5]], {}],
	["step_flesh", "Short,Movement,Various56", [[0.02, 0.22], [0.24, 0.52], [0.55, 0.85]], {}],
	["step_flesh", "Short,Movement,Various45", [[0.28, 0.75]], {}],
	["step_flesh", "Short,Movement,Various13", [[0.18, 0.95]], {}],
	# Enemies noticing the character.
	["growl", "EFX SD Rage Monster 13 B", [[0.40, 1.2], [1.55, 3.42]], {}],
	["growl", "EFX SD Aggressive Zombie 32 C", [[0.2, 1.3], [3.15, 4.55], [4.88, 6.4]], {}],
	["chitter", "CorpseInsect_01", [[0.08, 1.7]], {}],
	# Background.
	["drone", "amb_JD_drone_pulsing_darkness", [[1.0, 25.0]], {"stereo": true, "loop": 2.0, "peak": 0.7}],
	["drone", "Drone_DungeonRumble_01", [[4.6, 26.0]], {"stereo": true, "loop": 2.0, "peak": 0.7}],
	["drone", "amb_doomdrones_statiq_01", [[2.0, 26.0]], {"stereo": true, "loop": 2.0, "peak": 0.7}],
	["drone", "Drone,Cyber,Deep,Pulse,Disturbing", [[0.0, 23.8]], {"stereo": true, "loop": 2.0, "peak": 0.7}],
	# The clattering drone sits on the machine props instead (Jacob: the clanking
	# rumble must come from something you can see).
	["machine", "amb_JD_drone_clattering_machine", [[5.0, 29.0]], {"loop": 2.0, "peak": 0.8}],
	# Sparks from cut cables (Jacob): short snaps cut from steady electric crackles.
	["spark", "electric_crackling_001", [[1.0, 1.3], [4.2, 4.45], [7.5, 7.85], [11.0, 11.25], [15.3, 15.6], [19.8, 20.1], [24.1, 24.35]], {"fade_out": 0.08}],
	["spark", "arc_crackling_002_01", [[0.06, 0.5], [1.1, 1.45], [2.2, 2.55]], {"fade_out": 0.1}],
	["spark", "sizzling_crackling_006", [[0.3, 0.6], [1.4, 1.7]], {"fade_out": 0.08}],
	["spark", "Zap Short 14", [[0.0, 0.45]], {"fade_out": 0.12}],
	["drip", "BloodDrips", [[0.13, 0.85], [0.87, 1.6], [2.92, 4.1], [6.35, 7.0], [8.82, 9.4], [10.46, 11.1]], {}],
	["drip", "Blood-Squeeze_Drip_045", [[0.25, 1.4]], {}],
	["heart_lub", "Heartbeat,Sound Design,Pulse", [[1.62, 1.99], [6.53, 6.92]], {}],
	["heart_dub", "Heartbeat,Sound Design,Pulse", [[2.00, 2.6], [6.91, 7.5]], {}],
	# UI (flat, on the Ui bus; Jacob: one sound for every button): knuckle / bone
	# cracks on any press, a crunchy squish on equip.
	["ui_press", "Crepitus,knuckles", [[0.0, 0.42], [0.5, 0.8]], {}],
	["ui_press", "Crepitus,fingers", [[0.14, 0.42], [0.53, 0.81], [0.86, 1.14], [1.19, 1.47], [1.53, 1.8]], {}],
	["ui_press", "Bone Cracking 18", [[0.0, 0.5]], {}],
	["ui_press", "Bone Cracking 34", [[0.24, 0.8]], {}],
	["ui_confirm", "crunchy flesh impact and blood squirt - hard -  8", [[0.05, 0.9]], {"fade_out": 0.25}],
]


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		push_error("sound_prep: give the Downloads folder")
		quit(1)
		return
	var files := _wavs(args[0])
	var sources := PackedStringArray(["# Sound sources", "",
			"Cut from the Sonniss GDC Game Audio Bundles (royalty free, commercial use, no credit needed; the raw files may not be shared as a sound library). Made by `tools/sound_prep.gd`.", "",
			"| File | Original | Seconds |", "|---|---|---|"])
	var counts := {}
	var cache := {}
	for cut in CUTS:
		var slot: String = cut[0]
		var path := _find(files, cut[1])
		if path == "":
			push_error("sound_prep: no file matching %s" % cut[1])
			continue
		var opts: Dictionary = cut[3]
		var stereo: bool = opts.get("stereo", false)
		var key := path + str(stereo)
		if not cache.has(key):
			cache[key] = AudioStreamWAV.load_from_file(path, {"force/mono": not stereo, "force/max_rate": true,
					"force/max_rate_hz": RATE, "compress/mode": 0})
		var src: AudioStreamWAV = cache[key]
		if counts.is_empty() or not counts.has(slot):
			DirAccess.make_dir_recursive_absolute(OUT + "/" + slot)
			for old in DirAccess.get_files_at(OUT + "/" + slot):
				if not counts.has(slot) and old.ends_with(".wav"):
					DirAccess.remove_absolute(OUT + "/" + slot + "/" + old)
			counts[slot] = 0
		for seg in cut[2]:
			counts[slot] += 1
			var out := _cut(src, seg[0], seg[1], opts)
			var name := "%s_%d.wav" % [slot, counts[slot]]
			out.save_to_wav(OUT + "/" + slot + "/" + name)
			sources.append("| %s/%s | %s (%s) | %.2f–%.2f |" % [slot, name, path.get_file(), path.get_base_dir().get_file(), seg[0], seg[1]])
	var f := FileAccess.open(OUT + "/SOURCES.md", FileAccess.WRITE)
	f.store_string("\n".join(sources) + "\n")
	print("sound_prep: ", counts)
	quit()


## Every WAV under `dir`.
func _wavs(dir: String) -> PackedStringArray:
	var out := PackedStringArray()
	for sub in DirAccess.get_directories_at(dir):
		out.append_array(_wavs(dir.path_join(sub)))
	for file in DirAccess.get_files_at(dir):
		if file.to_lower().ends_with(".wav"):
			out.append(dir.path_join(file))
	return out


func _find(files: PackedStringArray, part: String) -> String:
	for f in files:
		if part in f.get_file():
			return f
	return ""


## One piece of `src` (16 bit) from `a` to `b` seconds, faded, levelled, maybe looped.
func _cut(src: AudioStreamWAV, a: float, b: float, opts: Dictionary) -> AudioStreamWAV:
	var ch := 2 if src.stereo else 1
	var bytes := src.data  # Once: every `src.data` read copies the whole sound.
	var rate := src.mix_rate
	var total := bytes.size() / (2 * ch)
	var loop: float = opts.get("loop", 0.0)
	var x := int(loop * rate)  # Crossfade frames (loops).
	var start := maxi(0, int((a - (0.0 if loop > 0.0 else PREROLL)) * rate))
	var end := mini(total - x, int(b * rate))
	var frames := end - start
	var samples := PackedFloat32Array()
	samples.resize(frames * ch)
	for i in frames * ch:
		samples[i] = bytes.decode_s16((start * ch + i) * 2) / 32768.0
	if x > 0:  # The tail (just past the end) fades out over the start: the loop point is seamless.
		for i in mini(x, frames):
			var t := float(i) / x
			var w_in := sin(t * PI * 0.5)
			var w_out := cos(t * PI * 0.5)
			for c in ch:
				var tail := bytes.decode_s16(((end + i) * ch + c) * 2) / 32768.0
				samples[i * ch + c] = samples[i * ch + c] * w_in + tail * w_out
	else:
		var fin := int(FADE_IN * rate)
		var fout := int(float(opts.get("fade_out", FADE_OUT)) * rate)
		for i in frames:
			var g := 1.0
			if i < fin:
				g = float(i) / fin
			if i > frames - fout:
				g = minf(g, float(frames - i) / fout)
			for c in ch:
				samples[i * ch + c] *= g
	var peak := 0.0
	for s in samples:
		peak = maxf(peak, absf(s))
	var gain: float = float(opts.get("peak", PEAK)) / maxf(peak, 0.0001)
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, clampi(roundi(samples[i] * gain * 32767.0), -32768, 32767))
	var out := AudioStreamWAV.new()
	out.format = AudioStreamWAV.FORMAT_16_BITS
	out.mix_rate = rate
	out.stereo = ch == 2
	out.data = data
	return out
