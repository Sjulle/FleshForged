class_name UiFonts
extends RefCounted
## The game's fonts (Jacob: go with Cinzel + Alegreya Sans; both SIL Open Font
## License 1.1, licences next to them in assets/fonts/):
## Cinzel, carved Roman capitals, for headers, names, labels, buttons and
## damage numbers (it sits well beside the runes; the Pure faction is Norse);
## Alegreya Sans for body text (descriptions, needs, small labels), easy to
## read on a phone.

const CINZEL := preload("res://assets/fonts/Cinzel-Variable.ttf")
const BODY := preload("res://assets/fonts/AlegreyaSans-Regular.ttf")
const BODY_BOLD := preload("res://assets/fonts/AlegreyaSans-Bold.ttf")

static var _header: FontVariation
static var _heavy: FontVariation


## Cinzel Bold (weight 700): headers, names, labels, buttons.
static func header() -> Font:
	if _header == null:
		_header = _cinzel(700)
	return _header


## Cinzel Black (weight 900): damage numbers.
static func heavy() -> Font:
	if _heavy == null:
		_heavy = _cinzel(900)
	return _heavy


static func body() -> Font:
	return BODY


static func body_bold() -> Font:
	return BODY_BOLD


static func _cinzel(weight: int) -> FontVariation:
	var font := FontVariation.new()
	font.base_font = CINZEL
	font.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
	return font
