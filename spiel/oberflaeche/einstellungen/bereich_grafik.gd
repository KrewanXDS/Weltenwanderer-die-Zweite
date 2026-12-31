class_name BereichGrafik
extends Einstellungsbereich
## Grafikstufe, Bildrate und alle Werte einzeln. Nach src/ui/grafikSettings.js.

const TEXTE: Dictionary[String, String] = {
	"auto": "Beginnt mit „Hoch“, geht eine Stufe herunter, wenn das Spiel dauerhaft zu langsam läuft, und wieder herauf, wenn viel Luft ist.",
	"niedrig": "Geringere Auflösung, wenig Gras, einfache Schatten. Für ältere Rechner.",
	"mittel": "Volle Auflösung mit Umgebungsschatten und mittlerer Grasdichte.",
	"hoch": "Feinere Schatten und Kanten, dichtes Gras. Empfohlen für aktuelle Rechner.",
	"ultra": "Höhere Auflösung als der Bildschirm, feinste Schatten, dichtestes Gras. Braucht eine starke Grafikkarte.",
	"eigene": "Deine eigene Mischung. Sie bleibt gespeichert, auch wenn du zwischendurch eine andere Stufe wählst.",
}

var _stufen: Dictionary[String, Button] = {}
var _text: Label
var _stand: Label


func _init() -> void:
	super()
	var reihe: HBoxContainer = HBoxContainer.new()
	reihe.add_theme_constant_override(&"separation", 6)
	for stufe: String in Grafik.NAMEN:
		var knopf: Button = Button.new()
		knopf.name = "stufe_" + stufe
		knopf.theme_type_variation = &"Kachel"
		knopf.toggle_mode = true
		knopf.text = Grafik.NAMEN[stufe]
		knopf.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		knopf.pressed.connect(func() -> void:
			Grafik.waehle(stufe)
			oeffne())
		_stufen[stufe] = knopf
		reihe.add_child(knopf)
	add_child(reihe)
	_text = _baue_text()
	_stand = _baue_text()
	_auffrischen.append(_zeige_stufe)

	_schalter(&"vollbild", "Vollbild")
	_schalter(&"bildrate_zeigen", "Bildrate anzeigen", "Kleine Zahl oben links, im Lager und in der Runde.")
	_schalter(&"vsync", "Bildrate an den Bildschirm anpassen", "Verhindert Risse im Bild. Ohne reagiert die Maus etwas schneller.")
	_auswahl("bildgrenze", "Bildrate begrenzen", "Weniger Bilder halten den Rechner kühl.", {0: "Unbegrenzt", 30: "30", 60: "60", 75: "75", 90: "90", 120: "120", 144: "144", 165: "165", 240: "240"}, _lies_einstellung, _setze_einstellung)
	_auswahl("mindestrate", "Automatik greift unter", "Nur bei „Auto“: Unter dieser Bildrate wechselt das Spiel eine Stufe tiefer.", {30: "30 FPS", 45: "45 FPS", 55: "55 FPS", 75: "75 FPS"}, _lies_einstellung, _setze_einstellung)

	_zwischentitel("Sicht")
	_regler(&"bildwinkel", "Sichtfeld", "Senkrechter Bildwinkel", 55.0, 90.0, 1.0, func(wert: float) -> String: return "%d°" % roundi(wert))
	_schalter(&"kopfwippen", "Kopfwippen", "Das Bild bewegt sich beim Gehen leicht mit.")
	_schalter(&"tempoeffekt", "Bild weitet sich beim Laufen", "Je schneller du bist, desto weiter wird das Sichtfeld.")

	_zwischentitel("Einzeln einstellen")
	_wertregler("skala", "Auflösung im Spiel", "Unter 100 % läuft es schneller und wird weicher. Größter Einfluss auf die Bildrate.", 0.05, prozent)
	_wertwahl("msaa", "Kantenglättung", "Glättet die Ränder von Häusern, Zäunen und Waffen.", {0: "Aus", 2: "2-fach", 4: "4-fach", 8: "8-fach"})
	_wertwahl("fxaa", "Schnelle Kantenglättung", "Glättet das fertige Bild. Kostet fast nichts und macht es etwas weicher.", {0: "Aus", 1: "An"})
	_wertwahl("filter", "Texturfilter", "Hält Boden und Wände auch bei schrägem Blick scharf.", {1: "Aus", 2: "2-fach", 4: "4-fach", 8: "8-fach", 16: "16-fach"})
	_wertwahl("schatten", "Schattenauflösung", "Wie scharf die Schatten der Sonne sind.", {1024: "Sehr niedrig", 2048: "Niedrig", 3072: "Mittel", 4096: "Hoch", 8192: "Sehr hoch"})
	_wertregler("weite", "Schattenweite", "Bis zu dieser Entfernung werfen Dinge Schatten.", 10.0, meter)
	_wertwahl("ao", "Umgebungsschatten", "Weiche Schatten in Ecken und unter Möbeln.", {0: "Aus", 1: "Niedrig", 2: "Mittel", 3: "Hoch"})
	_wertwahl("spiegelung", "Spiegelungen", "Zurzeit nur im Lager zu sehen.", {0: "Aus", 1: "Niedrig", 2: "Mittel", 3: "Hoch"})
	_wertregler("gras", "Grasdichte", "Wie viele Halme auf den Wiesen stehen.", 0.05, prozent)
	_wertwahl("grasweite", "Grasweite", "Bis zu dieser Entfernung wächst sichtbares Gras.", {55: "55 m", 75: "75 m", 96: "96 m", 130: "130 m"})
	_wertwahl("detail", "Feinheit der Modelle", "Ab wann entfernte Dinge einfacher werden.", {3.0: "Sehr niedrig", 2.0: "Niedrig", 1.0: "Hoch", 0.7: "Sehr hoch"})


func _process(_dt: float) -> void:
	if is_visible_in_tree():
		var groesse: Vector2 = Vector2(get_window().size) * float(Grafik.werte.skala)
		_stand.text = "Aktiv: %s   ·   %d FPS   ·   %d × %d Bildpunkte" % [Grafik.NAMEN[Grafik.stufe()], Grafik.bildrate, groesse.x, groesse.y]


func _zeige_stufe() -> void:
	for stufe: String in _stufen:
		_stufen[stufe].set_pressed_no_signal(stufe == Einstellungen.grafikstufe)
	_text.text = TEXTE[Einstellungen.grafikstufe]


func _baue_text() -> Label:
	var l: Label = Label.new()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override(&"font_size", 17)
	l.add_theme_color_override(&"font_color", HINWEISFARBE)
	add_child(l)
	return l


func _lies_einstellung(name_wert: String) -> Variant:
	return Einstellungen.lies(StringName(name_wert))


func _setze_einstellung(name_wert: String, wert: float) -> void:
	Einstellungen.setze(StringName(name_wert), wert)


func _lies_wert(name_wert: String) -> Variant:
	return Grafik.werte[name_wert]


## Danach gilt "Eigene", das müssen auch die Knöpfe oben zeigen.
func _setze_wert(name_wert: String, wert: float) -> void:
	Grafik.setze_wert(name_wert, wert)
	_zeige_stufe()


func _wertwahl(name_wert: String, titel: String, hinweis: String, liste: Dictionary) -> void:
	_auswahl(name_wert, titel, hinweis, liste, _lies_wert, _setze_wert)


func _auswahl(name_wert: String, titel: String, hinweis: String, liste: Dictionary, lies: Callable, setze: Callable) -> void:
	var feld: OptionButton = OptionButton.new()
	feld.name = name_wert
	feld.custom_minimum_size.x = 180.0
	feld.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	feld.accessibility_name = titel
	for text: String in liste.values():
		feld.add_item(text)
	feld.item_selected.connect(func(nr: int) -> void: setze.call(name_wert, liste.keys()[nr]))
	_zeile(titel, hinweis).add_child(feld)
	_auffrischen.append(func() -> void:
		var bester: int = 0
		for nr: int in liste.size():
			if absf(liste.keys()[nr] - lies.call(name_wert)) < absf(liste.keys()[bester] - lies.call(name_wert)):
				bester = nr
		feld.select(bester))


## Teure Werte wirken erst beim Loslassen, die Zahl läuft gleich mit.
func _wertregler(name_wert: String, titel: String, hinweis: String, schritt: float, zeige: Callable) -> void:
	var zeile: HBoxContainer = _zeile(titel, hinweis)
	var regler: HSlider = _schieber(StringName(name_wert), titel, Grafik.GRENZEN[name_wert].x, Grafik.GRENZEN[name_wert].y, schritt)
	var zahl: Label = Label.new()
	zahl.custom_minimum_size.x = WERTBREITE
	zahl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var zieht: Array[bool] = [false]
	regler.drag_started.connect(func() -> void: zieht[0] = true)
	regler.drag_ended.connect(func(_anders: bool) -> void:
		zieht[0] = false
		_setze_wert(name_wert, regler.value))
	regler.value_changed.connect(func(wert: float) -> void:
		zahl.text = zeige.call(wert)
		if not zieht[0]:
			_setze_wert(name_wert, wert))
	zeile.add_child(regler)
	zeile.add_child(zahl)
	_auffrischen.append(func() -> void:
		regler.set_value_no_signal(_lies_wert(name_wert))
		zahl.text = zeige.call(regler.value))


static func meter(wert: float) -> String:
	return "%d m" % roundi(wert)
