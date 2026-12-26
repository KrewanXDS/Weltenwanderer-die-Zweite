class_name Neuigkeitenseite
extends Control
## Seite Neuigkeiten wie im alten Weltenwanderer: links alle Updates nach Tagen, das neueste oben,
## rechts das gewählte mit Bildern.

const LISTE_BREIT: float = 430.0
const TEXT_BREIT: float = 860.0
const ARTFARBEN: Dictionary[String, Color] = {
	"Verbesserung": Color("a3b7b7"), "Balance": Color("ff8f7d"), "Leistung": Color("86c5f0"), "Fehlerbehebung": Color("8fdca6"),
}
const TINTE: Color = Color("06161b")
const FLIESSTEXT: Color = Color("cad6d3")

var _knoepfe: Array[Button] = []
var _gewaehlt: int = -1
var _licht: Color = Color("6fe0cf")
var _links: ScrollContainer = ScrollContainer.new()
var _rechts: ScrollContainer = ScrollContainer.new()
var _inhalt: VBoxContainer = VBoxContainer.new()


func _ready() -> void:
	var grund: ColorRect = ColorRect.new()
	grund.color = Color(0.027, 0.078, 0.102, 0.9)
	grund.set_anchors_preset(PRESET_FULL_RECT)
	add_child(grund)
	var spalten: HBoxContainer = HBoxContainer.new()
	spalten.add_theme_constant_override(&"separation", 44)
	add_child(spalten)
	spalten.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	spalten.offset_left = 66
	spalten.offset_top = 118
	spalten.offset_right = -66
	spalten.offset_bottom = -52
	_links.name = "Liste"
	_links.custom_minimum_size.x = LISTE_BREIT
	_links.follow_focus = true
	_rechts.name = "Inhalt"
	_rechts.size_flags_horizontal = SIZE_EXPAND_FILL
	for roller: ScrollContainer in [_links, _rechts]:
		roller.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		spalten.add_child(roller)
	_inhalt.custom_minimum_size.x = TEXT_BREIT
	_inhalt.add_theme_constant_override(&"separation", 14)
	_rechts.add_child(_inhalt)
	_baue_liste()


## Öffnet immer beim neuesten Update.
func oeffne() -> void:
	if _knoepfe.is_empty():
		return
	waehle(0)
	_knoepfe[0].grab_focus()
	# Der Fokus rollt erst im nächsten Bild zum Knopf, die Überschrift des Tages soll aber darüber stehen
	await get_tree().process_frame
	_links.scroll_vertical = 0


func faerbe(licht: Color) -> void:
	_licht = licht
	if _gewaehlt >= 0:
		_zeige(Neuigkeiten.alle()[_gewaehlt])


func waehle(nr: int) -> void:
	_knoepfe[nr].button_pressed = true
	if nr == _gewaehlt:
		return
	_gewaehlt = nr
	_rechts.scroll_vertical = 0
	_zeige(Neuigkeiten.alle()[nr])


func _baue_liste() -> void:
	var spalte: VBoxContainer = VBoxContainer.new()
	spalte.size_flags_horizontal = SIZE_EXPAND_FILL
	spalte.add_theme_constant_override(&"separation", 6)
	var rand: MarginContainer = MarginContainer.new()
	rand.size_flags_horizontal = SIZE_EXPAND_FILL
	rand.add_theme_constant_override(&"margin_right", 12)
	rand.add_child(spalte)
	_links.add_child(rand)
	var gruppe: ButtonGroup = ButtonGroup.new()
	var davor: String = ""
	var updates: Array[Neuigkeiten.Update] = Neuigkeiten.alle()
	for nr: int in updates.size():
		var u: Neuigkeiten.Update = updates[nr]
		if u.tag != davor:
			spalte.add_child(wort(u.tag, &"Leise"))
			davor = u.tag
		var knopf: Button = Button.new()
		knopf.theme_type_variation = &"Kachel"
		knopf.toggle_mode = true
		knopf.button_group = gruppe
		knopf.custom_minimum_size.y = 74
		var zeilen: VBoxContainer = VBoxContainer.new()
		zeilen.mouse_filter = MOUSE_FILTER_IGNORE
		zeilen.alignment = BoxContainer.ALIGNMENT_CENTER
		zeilen.add_theme_constant_override(&"separation", -2)
		knopf.add_child(zeilen)
		zeilen.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 0)
		zeilen.offset_left = 16
		zeilen.offset_right = -16
		var titel: Label = wort(u.titel)
		titel.add_theme_font_override(&"font", Anzeigestil.FETT)
		titel.add_theme_font_size_override(&"font_size", 24)
		for zeile: Label in [titel, wort(_reihe([u.version, _uhrzeit(u), u.art, u.von]), &"Leise")]:
			zeile.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			zeilen.add_child(zeile)
		# Pfeiltasten bewegen den Fokus, ein Klick auch
		knopf.focus_entered.connect(waehle.bind(nr))
		knopf.pressed.connect(waehle.bind(nr))
		spalte.add_child(knopf)
		_knoepfe.append(knopf)


func _zeige(u: Neuigkeiten.Update) -> void:
	for kind: Node in _inhalt.get_children():
		_inhalt.remove_child(kind)
		kind.queue_free()
	var titel: Label = wort(u.titel, &"Titel")
	titel.name = "Titel"
	titel.add_theme_font_size_override(&"font_size", 44)
	titel.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_inhalt.add_child(titel)
	var angaben: HBoxContainer = HBoxContainer.new()
	angaben.add_theme_constant_override(&"separation", 12)
	if u == Neuigkeiten.alle()[0]:
		angaben.add_child(neuestes(_licht))
	angaben.add_child(marke(u.art, _licht))
	angaben.add_child(wort(_reihe(["Version " + u.version if not u.version.is_empty() else "", u.tag, _uhrzeit(u), "von " + u.von]), &"Leise"))
	_inhalt.add_child(angaben)
	_zeige_bild(u, 0)
	for punkt: String in u.punkte:
		_inhalt.add_child(_punkt(punkt))
	for nr: int in range(1, u.bilder.size()):
		_zeige_bild(u, nr)


func _zeige_bild(u: Neuigkeiten.Update, nr: int) -> void:
	var bild: Texture2D = u.bild(nr)
	if bild == null:
		return
	var feld: TextureRect = TextureRect.new()
	feld.texture = bild
	feld.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	feld.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	feld.custom_minimum_size = Vector2(TEXT_BREIT, TEXT_BREIT * 9.0 / 16.0)
	feld.size_flags_horizontal = SIZE_SHRINK_BEGIN
	_inhalt.add_child(feld)


func _punkt(text: String) -> Control:
	var zeile: HBoxContainer = HBoxContainer.new()
	zeile.add_theme_constant_override(&"separation", 14)
	var zeichen: Label = wort("•")
	zeichen.add_theme_color_override(&"font_color", _licht)
	zeichen.size_flags_vertical = SIZE_SHRINK_BEGIN
	zeile.add_child(zeichen)
	var feld: RichTextLabel = RichTextLabel.new()
	feld.bbcode_enabled = true
	feld.fit_content = true
	feld.scroll_active = false
	feld.mouse_filter = MOUSE_FILTER_IGNORE
	feld.size_flags_horizontal = SIZE_EXPAND_FILL
	feld.add_theme_font_override(&"bold_font", Anzeigestil.FETT)
	feld.add_theme_color_override(&"default_color", FLIESSTEXT)
	feld.add_theme_constant_override(&"line_separation", 3)
	feld.text = bbcode(text)
	zeile.add_child(feld)
	return zeile


## **fett** wird hell und fett, eckige Klammern aus dem Text bleiben Text.
static func bbcode(text: String) -> String:
	var teile: PackedStringArray = text.replace("[", "[lb]").split("**")
	for i: int in range(1, teile.size(), 2):
		teile[i] = "[b][color=#%s]%s[/color][/b]" % [Anzeigestil.WEISS.to_html(false), teile[i]]
	return "".join(teile)


static func neuestes(licht: Color) -> Label:
	var l: Label = wort("Neuestes Update", &"Leise")
	l.add_theme_font_override(&"font", Anzeigestil.FETT)
	l.add_theme_color_override(&"font_color", licht)
	return l


## Art der Änderung auf farbigem Grund
static func marke(art: String, licht: Color) -> Label:
	var l: Label = wort(art, &"Leise")
	l.add_theme_font_override(&"font", Anzeigestil.FETT)
	l.add_theme_color_override(&"font_color", TINTE)
	var kasten: StyleBoxFlat = StyleBoxFlat.new()
	kasten.bg_color = ARTFARBEN.get(art, licht)
	kasten.set_corner_radius_all(6)
	kasten.content_margin_left = 9
	kasten.content_margin_right = 9
	l.add_theme_stylebox_override(&"normal", kasten)
	return l


static func _uhrzeit(u: Neuigkeiten.Update) -> String:
	return u.uhr + " Uhr" if not u.uhr.is_empty() else ""


static func _reihe(teile: Array[String]) -> String:
	return " · ".join(teile.filter(func(t: String) -> bool: return not t.is_empty()))


static func wort(text: String, art: StringName = &"Label") -> Label:
	var l: Label = Label.new()
	l.theme_type_variation = art
	l.text = text
	l.mouse_filter = MOUSE_FILTER_IGNORE
	return l
