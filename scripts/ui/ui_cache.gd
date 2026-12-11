class_name UiCache
extends RefCounted
## Painted UI textures saved to disk (Phase 5: painting every frame, ornament,
## icon and eye lump on UiPaint took ~1.3 s on PC the first time the picker
## opened; loading them back is a small fraction of that). Each painted texture
## is a PNG in `user://ui_cache/<version>/`. The version is a hash of the
## painting scripts' source, so changing the art repaints it by itself; old
## versions are deleted. (In an exported game, where the sources can't be
## read, it's the game and engine version instead.)
## Use: `UiCache.fetch(name)` before painting (null = not cached), and
## `UiCache.keep(name, paint)` instead of `paint.texture()`.

const ROOT := "user://ui_cache"
const SOURCES := [
	"res://scripts/ui/ui_paint.gd",
	"res://scripts/ui/ui_frames.gd",
	"res://scripts/ui/ui_ornaments.gd",
	"res://scripts/ui/skill_icons.gd",
	"res://scripts/skills/rune_stone_art.gd",
	"res://scripts/ui/gore_eye.gd",
	"res://scripts/ui/inventory_art.gd",
	"res://scripts/ui/globe_art.gd",
	"res://scripts/ui/bone_art.gd",
	"res://scripts/ui/flask_art.gd",
]

static var _dir := ""


## The cached texture `name`, or null.
static func fetch(name: String) -> ImageTexture:
	var path := _path(name)
	if not FileAccess.file_exists(path):
		return null
	var img := Image.load_from_file(path)
	if img == null or img.is_empty():
		return null
	return ImageTexture.create_from_image(img)


## The texture painted on `paint`, saved as `name` for next time.
static func keep(name: String, paint: UiPaint) -> ImageTexture:
	var img := paint.image()
	img.save_png(_path(name))
	return ImageTexture.create_from_image(img)


static func _path(name: String) -> String:
	if _dir == "":
		_dir = "%s/%s" % [ROOT, _version()]
		DirAccess.make_dir_recursive_absolute(_dir)
		_clear_old()
	return "%s/%s.png" % [_dir, name.validate_filename()]


static func _version() -> String:
	var text := ""
	for src in SOURCES:
		if not FileAccess.file_exists(src):
			text = ""
			break
		text += FileAccess.get_md5(src)
	if text == "":
		text = "%s-%s" % [ProjectSettings.get_setting("application/config/version", "0"), Engine.get_version_info().string]
	return text.md5_text().substr(0, 12)


static func _clear_old() -> void:
	var keep_name := _dir.get_file()
	for old in DirAccess.get_directories_at(ROOT):
		if old == keep_name:
			continue
		var path := "%s/%s" % [ROOT, old]
		for file in DirAccess.get_files_at(path):
			DirAccess.remove_absolute("%s/%s" % [path, file])
		DirAccess.remove_absolute(path)


## Like keep(), and also saves the surface normals as `<name>_n`; returns
## [colour texture, normal texture]. fetch_lit() reads both back (null if not cached).
static func keep_lit(name: String, paint: UiPaint) -> Array:
	var img := paint.image()
	img.save_png(_path(name))
	var nimg := paint.normal_image()
	nimg.save_png(_path(name + "_n"))
	return [ImageTexture.create_from_image(img), ImageTexture.create_from_image(nimg)]


static func fetch_lit(name: String) -> Array:
	var a := fetch(name)
	var b := fetch(name + "_n")
	if a == null or b == null:
		return []
	return [a, b]
