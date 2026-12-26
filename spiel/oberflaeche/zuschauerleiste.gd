class_name Zuschauerleiste
extends CanvasLayer
## Unten in der Mitte beim Zuschauen: wem man zusieht, wie es ihm geht, womit er kämpft und wann man selbst weitermacht.

const RAND: float = 16.0
const WENIG: int = 25

var _feld: PanelContainer = PanelContainer.new()
var _name: Label = Label.new()
var _wahl: Label = _leise()
var _balken: ProgressBar = ProgressBar.new()
var _leben: Label = Label.new()
var _waffe: Label = Label.new()
var _abschuesse: Label = _leise()
var _tasten: Label = _leise()
var _weiter: Label = Label.new()


func _ready() -> void:
	hide()
	add_child(_feld)
	# Flacher als andere Felder, damit die Waffe dahinter zu sehen bleibt
	var flaeche: StyleBox = _feld.get_theme_stylebox(&"panel").duplicate()
	flaeche.content_margin_top = 8.0
	flaeche.content_margin_bottom = 8.0
	_feld.add_theme_stylebox_override(&"panel", flaeche)
	_feld.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_feld.anchor_left = 0.5
	_feld.anchor_right = 0.5
	_feld.anchor_top = 1.0
	_feld.anchor_bottom = 1.0
	_feld.offset_top = -RAND
	_feld.offset_bottom = -RAND
	_feld.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_feld.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var zeilen: VBoxContainer = VBoxContainer.new()
	zeilen.add_theme_constant_override(&"separation", 2)
	_feld.add_child(zeilen)
	var oben: HBoxContainer = _reihe(28)
	var unten: HBoxContainer = _reihe(28)
	zeilen.add_child(oben)
	zeilen.add_child(unten)

	var wer: VBoxContainer = _spalte(oben, 210.0)
	_name.theme_type_variation = &"Ueberschrift"
	_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	wer.add_child(_name)
	wer.add_child(_wahl)

	var leben: HBoxContainer = _reihe(12)
	_balken.show_percentage = false
	_balken.custom_minimum_size = Vector2(200, 7)
	_balken.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_leben.theme_type_variation = &"Zahl"
	_leben.custom_minimum_size.x = 74
	_leben.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	leben.add_child(_balken)
	leben.add_child(_leben)
	oben.add_child(leben)

	var kampf: VBoxContainer = _spalte(oben, 150.0)
	for zeile: Label in [_waffe, _abschuesse]:
		zeile.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		kampf.add_child(zeile)

	_tasten.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_weiter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_weiter.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	unten.add_child(_tasten)
	unten.add_child(_weiter)


## stelle = der wievielte von anzahl, -1 = er ist gerade selbst ausgeschieden. rest = Sekunden bis zum eigenen Einstieg
func zeige(lage: Lage, leben: int, stelle: int, anzahl: int, rest: float) -> void:
	var zeile: Array = Sitzung.zeile_von(lage.nr)
	_name.text = Sitzung.name_von(lage.nr)
	_tasten.text = Tastenbelegung.beschrifte("{links} und {rechts} oder {feuer}: wechseln")
	_name.modulate = Anzeige.farbe_von(lage.nr)
	_wahl.text = "Du siehst zu" if stelle < 0 or anzahl < 2 else "%s %d von %d" % ["Mitspieler" if Sitzung.ist_freund(lage.nr) else "Spieler", stelle + 1, anzahl]
	_balken.value = leben
	_leben.text = str(leben)
	_leben.modulate = Anzeigestil.LEER if leben <= WENIG else Color.WHITE
	_balken.modulate = _leben.modulate
	_waffe.text = Waffenregel.WAFFEN[clampi(lage.waffe, 0, Waffenregel.WAFFEN.size() - 1)].anzeigename
	var zahl: int = zeile[Teilnehmer.Spalte.ABSCHUESSE] if not zeile.is_empty() else 0
	_abschuesse.text = "%d %s" % [zahl, "Abschuss" if zahl == 1 else "Abschüsse"]
	_tasten.modulate.a = 1.0 if anzahl > 1 else 0.0
	_weiter.text = "Weiter geht es in %d" % maxi(1, ceili(rest))


static func _leise() -> Label:
	var l: Label = Label.new()
	l.theme_type_variation = &"Leise"
	return l


static func _reihe(abstand: int) -> HBoxContainer:
	var r: HBoxContainer = HBoxContainer.new()
	r.add_theme_constant_override(&"separation", abstand)
	return r


static func _spalte(wohin: Control, breite: float) -> VBoxContainer:
	var s: VBoxContainer = VBoxContainer.new()
	s.add_theme_constant_override(&"separation", -2)
	s.custom_minimum_size.x = breite
	wohin.add_child(s)
	return s
