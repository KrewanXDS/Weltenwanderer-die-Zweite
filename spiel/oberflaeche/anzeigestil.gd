class_name Anzeigestil
extends RefCounted
## Gemeinsames Aussehen der Anzeige in der Runde: Schriften, Farben und kleine Bausteine.
## Werte, die immer da sind, stehen ohne Kasten im Bild, nur mit dunklem Schatten.

const GROSS: int = 58
const MITTE: int = 40
const NORMAL: int = 21
const KLEIN: int = 18
const TITEL: Font = preload("res://assets/schriften/ArchivoBreit-800.woff2")
const FETT: Font = preload("res://assets/schriften/BarlowCondensed-600.woff2")
const WEISS: Color = Color("eef4ef")
const LEISE: Color = Color("d9e4e1")
const KNAPP: Color = Color("ffd27a")
const LEER: Color = Color("ff5a45")
const FLAECHE: Color = Color(0.027, 0.078, 0.102, 0.6)
const RINNE: Color = Color(0.02, 0.059, 0.078, 0.6)

static var _schriften: Dictionary[String, LabelSettings] = {}


static func schrift(groesse: int, titel: bool = false) -> LabelSettings:
	var schluessel: String = "%d %s" % [groesse, titel]
	if not _schriften.has(schluessel):
		var s: LabelSettings = LabelSettings.new()
		s.font = TITEL if titel else FETT
		s.font_size = groesse
		s.outline_size = 4
		s.outline_color = Color(0, 0, 0, 0.4)
		s.shadow_size = 3
		s.shadow_color = Color(0, 0, 0, 0.5)
		s.shadow_offset = Vector2(0, 1)
		_schriften[schluessel] = s
	return _schriften[schluessel]


static func wort(text: String, groesse: int = KLEIN, titel: bool = false) -> Label:
	var w: Label = Label.new()
	w.text = text
	w.label_settings = schrift(groesse, titel)
	w.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return w


static func reihe(abstand: int, senkrecht: bool = false) -> BoxContainer:
	var r: BoxContainer = VBoxContainer.new() if senkrecht else HBoxContainer.new()
	r.add_theme_constant_override(&"separation", abstand)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func bild(textur: Texture2D, groesse: Vector2) -> TextureRect:
	var b: TextureRect = TextureRect.new()
	b.texture = textur
	b.custom_minimum_size = groesse
	b.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	b.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


static func balken(groesse: Vector2) -> ProgressBar:
	var b: ProgressBar = ProgressBar.new()
	b.custom_minimum_size = groesse
	b.show_percentage = false
	b.max_value = 1.0
	b.step = 0.0
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_theme_stylebox_override(&"background", kasten(RINNE, 2))
	b.add_theme_stylebox_override(&"fill", kasten(Color.WHITE, 2))
	return b


## rand = Innenabstand waagerecht und senkrecht
static func kasten(farbe: Color, rund: int = 6, rand: Vector2 = Vector2.ZERO) -> StyleBoxFlat:
	var k: StyleBoxFlat = StyleBoxFlat.new()
	k.bg_color = farbe
	k.set_corner_radius_all(rund)
	k.content_margin_left = rand.x
	k.content_margin_right = rand.x
	k.content_margin_top = rand.y
	k.content_margin_bottom = rand.y
	return k


## Eigenes Team blau, das andere rot
static func teamfarbe(eigenes: bool) -> Color:
	return Mitspieler.FREUND if eigenes else Mitspieler.GEGNER
