class_name Auswertung
extends VBoxContainer
## Die eigene Runde in Zahlen, nach dem Vorbild aus Version 3.0. Steht am Rundenende und danach unter Karriere.

const AKZENT: Color = Color("6fe0cf")
const DAUER: float = 0.8
const ABSTAND: float = 0.12

## Letzte Runde seit dem Spielstart: bilanz (siehe Rundenwerte), rekorde (siehe Rekorde), spielart, karte. Leer = noch keine.
static var letzte: Dictionary = {}

var _zahlen: GridContainer = GridContainer.new()
var _zeilen: VBoxContainer = VBoxContainer.new()
var _ort: Label = _label(&"Leise")
## Je Zahl: Label, Wert, Anhang
var _felder: Array[Array] = []


func _init() -> void:
	add_theme_constant_override(&"separation", 16)
	var titel: Label = _label(&"Ueberschrift")
	titel.text = "Deine Runde"
	var kopf: VBoxContainer = VBoxContainer.new()
	kopf.add_theme_constant_override(&"separation", 0)
	kopf.add_child(titel)
	kopf.add_child(_ort)
	_zahlen.columns = 3
	_zahlen.add_theme_constant_override(&"h_separation", 12)
	_zahlen.add_theme_constant_override(&"v_separation", 12)
	_zeilen.add_theme_constant_override(&"separation", 8)
	for teil: Control in [kopf, _zahlen, HSeparator.new(), _zeilen]:
		add_child(teil)


## Wer nur dabeistand, bekommt keine Auswertung.
static func lohnt_sich(bilanz: Dictionary) -> bool:
	return bilanz.schuesse + bilanz.schaden + bilanz.erlitten + bilanz.abschuesse > 0


func fuelle(runde: Dictionary) -> void:
	for kind: Node in _zahlen.get_children() + _zeilen.get_children():
		kind.free()
	_felder.clear()
	var b: Dictionary = runde.bilanz
	var art: Spielart = Spielart.finde(runde.spielart)
	var karte: Kartenliste.Eintrag = Kartenliste.finde(runde.karte)
	_ort.text = ", ".join([karte.anzeigename if karte != null else "", art.anzeigename if art != null else ""].filter(func(t: String) -> bool: return not t.is_empty()))
	_schreibe_zahl(b.abschuesse, "Abschuss" if b.abschuesse == 1 else "Abschüsse", "", runde.rekorde, &"abschuesse")
	_schreibe_zahl(b.schaden, "Schaden", "", runde.rekorde, &"schaden")
	if b.weitester > 0:
		_schreibe_zahl(b.weitester, "Weitester Abschuss", " m", runde.rekorde, &"weitester")
	if b.schuesse > 0:
		_schreibe_zahl(anteil(b.treffer, b.schuesse), "Treffer, %s von %s" % [zahl(b.treffer), zahl(b.schuesse)], " %")
		_schreibe_zahl(b.kopftreffer, "Kopftreffer")
	_schreibe_zahl(b.tode, "Tod" if b.tode == 1 else "Tode")
	_schreibe_zahl(b.erlitten, "Schaden erlitten")
	if b.geheilt > 0:
		_schreibe_zahl(b.geheilt, "geheilt")
	# Ab einem Kilometer in Zehnteln, sonst wird die Zahl zu breit
	_schreibe_zahl(b.weg, "zu Fuß", " m" if b.weg < 1000 else " km")
	if not b.waffe.is_empty():
		var w: Dictionary = b.waffe
		var text: String = _abschuesse(w.abschuesse)
		if w.schuesse > 0:
			text += ", %d %% Treffer" % anteil(w.treffer, w.schuesse)
		_schreibe_zeile("Stärkste Waffe", Waffenregel.WAFFEN[clampi(w.nummer, 0, Waffenregel.WAFFEN.size() - 1)].anzeigename, text)
	for eintrag: Array in [["Lieblingsgegner", b.liebling], ["Härtester Gegner", b.haertester]]:
		var g: Dictionary = eintrag[1]
		if not g.is_empty():
			var taten: String = "%s Schaden" % zahl(g.schaden)
			_schreibe_zeile(eintrag[0], g.name, "%s, %s" % [_abschuesse(g.anzahl), taten] if g.anzahl > 0 else taten)


## Die Zahlen laufen nacheinander hoch.
func zaehle_hoch() -> void:
	var lauf: Tween = create_tween().set_parallel()
	for i: int in _felder.size():
		var feld: Array = _felder[i]
		_setze(0.0, feld)
		lauf.tween_method(_setze.bind(feld), 0.0, float(feld[1]), DAUER).set_delay(ABSTAND * i).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _setze(wert: float, feld: Array) -> void:
	(feld[0] as Label).text = ("%.1f" % (wert / 1000.0)).replace(".", ",") + feld[2] if feld[2] == " km" else zahl(roundi(wert)) + feld[2]


## Mit Punkt nach jeder dritten Stelle, wie man es auf Deutsch schreibt
static func zahl(wert: int) -> String:
	var text: String = str(wert)
	for i: int in range(text.length() - 3, 0, -3):
		text = text.insert(i, ".")
	return text


static func anteil(teil: int, ganzes: int) -> int:
	return roundi(100.0 * teil / maxi(1, ganzes))


static func _abschuesse(anzahl: int) -> String:
	return "%d %s" % [anzahl, "Abschuss" if anzahl == 1 else "Abschüsse"]


func _schreibe_zahl(wert: int, name_zahl: String, anhang: String = "", rekorde: Dictionary = {}, rekord: StringName = &"") -> void:
	var feld: VBoxContainer = VBoxContainer.new()
	feld.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	feld.add_theme_constant_override(&"separation", -2)
	var gross: Label = _label(&"Zahl")
	gross.add_theme_font_size_override(&"font_size", 28)
	feld.add_child(gross)
	var klein: Label = _label(&"Leise")
	klein.text = name_zahl
	klein.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	klein.custom_minimum_size.x = 104
	feld.add_child(klein)
	if rekorde.has(rekord):
		var marke: Label = _label(&"Leise")
		marke.text = "Neuer Rekord"
		marke.tooltip_text = "Bisher %s" % zahl(rekorde[rekord])
		marke.add_theme_color_override(&"font_color", AKZENT)
		feld.add_child(marke)
		gross.add_theme_color_override(&"font_color", AKZENT)
	_zahlen.add_child(feld)
	_felder.append([gross, wert, anhang])
	_setze(wert, _felder.back())


func _schreibe_zeile(was: String, wer: String, rechts: String) -> void:
	var oben: Label = _label(&"Leise")
	oben.text = was
	var name_links: Label = _label(&"Label")
	name_links.text = wer
	name_links.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_links.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var taten: Label = _label(&"Leise")
	taten.text = rechts
	var unten: HBoxContainer = HBoxContainer.new()
	unten.add_child(name_links)
	unten.add_child(taten)
	var zeile: VBoxContainer = VBoxContainer.new()
	zeile.add_theme_constant_override(&"separation", -4)
	zeile.add_child(oben)
	zeile.add_child(unten)
	_zeilen.add_child(zeile)


static func _label(art: StringName) -> Label:
	var l: Label = Label.new()
	l.theme_type_variation = art
	return l
