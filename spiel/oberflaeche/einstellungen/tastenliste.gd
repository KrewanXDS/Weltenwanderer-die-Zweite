class_name Tastenliste
extends VBoxContainer
## Alle Tasten mit je zwei Feldern. Ein Klick auf ein Feld wartet auf die neue Taste, Maustaste oder Radbewegung.

const ANLEITUNG: String = "Klicke auf ein Feld und drücke dann die neue Taste. Auch Maustasten und das Mausrad gehen. Entf leert ein Feld."
const FESTE: Array[Array] = [
	["Pause", "Esc"], ["Steuerung", "F1"], ["Geräusch-Anzeige", "F2"], ["Ton", "F3"], ["Grafik", "F4"], ["Anzeige", "F7"], ["Reiter im Lager", "Q und E"],
]
const FELDBREITE: float = 158.0
const WARNUNG: Color = Color("ffb35c")

## Aktion → ihre beiden Felder
var _felder: Dictionary[StringName, Array] = {}
var _wartet: StringName = &""
var _platz: int = 0
var _meldung: Label = Label.new()
var _standard: Button = Button.new()
var _sicher: bool = false


func _init() -> void:
	add_theme_constant_override(&"separation", 6)
	var kopf: HBoxContainer = HBoxContainer.new()
	var titel: Label = _ueberschrift("Tasten")
	titel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	kopf.add_child(titel)
	_standard.name = "TastenStandard"
	_standard.pressed.connect(_druecke_standard)
	kopf.add_child(_standard)
	add_child(kopf)
	_meldung.name = "TastenMeldung"
	_meldung.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_meldung.custom_minimum_size.y = 56
	add_child(_meldung)
	for gruppe: String in Tastenbelegung.AKTIONEN:
		add_child(_ueberschrift(gruppe))
		for aktion: StringName in Tastenbelegung.AKTIONEN[gruppe]:
			if Tastenbelegung.gibt_es(aktion):
				_baue_zeile(aktion)
	add_child(_ueberschrift("Fest"))
	for eintrag: Array in FESTE:
		var zeile: HBoxContainer = _zeile(eintrag[0])
		var taste: Label = Label.new()
		taste.text = eintrag[1]
		taste.custom_minimum_size.x = FELDBREITE
		taste.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		zeile.add_child(taste)


func oeffne() -> void:
	_beruhige()
	_sage(ANLEITUNG)
	_zeige()


func brich_ab() -> void:
	_wartet = &""
	_zeige()


func wartet() -> bool:
	return _wartet != &""


## Vor dem Menü und dem Spiel: Solange ein Feld wartet, gehört jede Taste ihm.
func _input(ereignis: InputEvent) -> void:
	if not wartet() or not is_visible_in_tree():
		return
	var taste: String = Tastenbelegung.taste_aus(ereignis)
	if taste.is_empty():
		return
	get_viewport().set_input_as_handled()
	if ereignis.is_pressed() and not ereignis.is_echo():
		_nimm(taste, ereignis as InputEventKey)


func _nimm(taste: String, knopf: InputEventKey) -> void:
	if knopf != null and knopf.physical_keycode == KEY_ESCAPE:
		brich_ab()
		_sage(ANLEITUNG)
		return
	var leeren: bool = knopf != null and knopf.physical_keycode == KEY_DELETE
	if not leeren and Tastenbelegung.ist_fest(taste):
		_sage("Diese Taste ist fest vergeben. Drücke eine andere oder Esc zum Abbrechen.", true)
		return
	var aktion: StringName = _wartet
	_wartet = &""
	var folgen: Array[Tastenbelegung.Folge] = Tastenbelegung.belege(aktion, _platz, "" if leeren else taste)
	var saetze: PackedStringArray = []
	var warnung: bool = Tastenbelegung.ist_leer(aktion)
	if not leeren:
		saetze.append("„%s“ liegt jetzt auf %s." % [Tastenbelegung.titel(aktion), Tastenbelegung.tastenname(taste)])
	for folge: Tastenbelegung.Folge in folgen:
		if not folge.taste.is_empty():
			saetze.append("„%s“ liegt jetzt auf %s." % [folge.name, Tastenbelegung.tastenname(folge.taste)])
		else:
			saetze.append(("„%s“ hat jetzt keine Taste mehr." if folge.leer else "Von „%s“ wurde die Taste entfernt.") % folge.name)
			warnung = warnung or folge.leer
	if Tastenbelegung.ist_leer(aktion):
		saetze.append("„%s“ hat jetzt keine Taste mehr." % Tastenbelegung.titel(aktion))
	_sage(" ".join(saetze) if not saetze.is_empty() else "Feld geleert.", warnung)
	_zeige()


func _warte(aktion: StringName, platz: int) -> void:
	_beruhige()
	_wartet = aktion
	_platz = platz
	_zeige()
	_sage("Drücke die neue Taste. Esc bricht ab, Entf leert das Feld.")


func _druecke_standard() -> void:
	if not _sicher:
		_sicher = true
		_standard.text = "Wirklich alle zurücksetzen?"
		return
	_beruhige()
	Tastenbelegung.setze_zurueck()
	_zeige()
	_sage("Alle Tasten sind wieder auf Standard.")


func _beruhige() -> void:
	_sicher = false
	_standard.text = "Standard wiederherstellen"


func _zeige() -> void:
	for aktion: StringName in _felder:
		var tasten: PackedStringArray = Tastenbelegung.tasten_von(aktion)
		for platz: int in Tastenbelegung.PLAETZE:
			var feld: Button = _felder[aktion][platz]
			var dran: bool = aktion == _wartet and platz == _platz
			feld.text = "Taste drücken" if dran else "–" if tasten[platz].is_empty() else Tastenbelegung.tastenname(tasten[platz])
			feld.set_pressed_no_signal(dran)


func _sage(text: String, warnung: bool = false) -> void:
	_meldung.text = text
	_meldung.add_theme_color_override(&"font_color", WARNUNG if warnung else Einstellungsbereich.HINWEISFARBE)


func _baue_zeile(aktion: StringName) -> void:
	var zeile: HBoxContainer = _zeile(Tastenbelegung.titel(aktion))
	_felder[aktion] = []
	for platz: int in Tastenbelegung.PLAETZE:
		var feld: Button = Button.new()
		feld.name = "%s_%d" % [aktion, platz]
		feld.toggle_mode = true
		feld.theme_type_variation = &"Taste"
		feld.custom_minimum_size.x = FELDBREITE
		feld.accessibility_name = "%s, %s" % [Tastenbelegung.titel(aktion), "Taste" if platz == 0 else "zweite Taste"]
		feld.pressed.connect(_warte.bind(aktion, platz))
		zeile.add_child(feld)
		_felder[aktion].append(feld)


func _zeile(titel: String) -> HBoxContainer:
	var zeile: HBoxContainer = HBoxContainer.new()
	zeile.add_theme_constant_override(&"separation", 8)
	var name_feld: Label = Label.new()
	name_feld.text = titel
	name_feld.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	zeile.add_child(name_feld)
	add_child(zeile)
	return zeile


static func _ueberschrift(text: String) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.add_theme_font_override(&"font", Anzeigestil.FETT)
	l.add_theme_font_size_override(&"font_size", 24)
	return l
