class_name Ausruestung
extends PanelContainer
## Reiter Ausrüstung: oben die Ausrüstungen, darunter ihre beiden Waffen mit den Werten. Die gewählte Waffe
## liegt auf der Werkbank und ist beim Einstieg in der Hand.

signal gewaehlt

## Anzeigetext, voller Balken
const WERTE: Array[Array] = [
	["Schaden", 100.0], ["Schuss je Sekunde", 12.0], ["Magazin", 100.0], ["Reichweite", 900.0], ["Nachladen", 5.0],
]

var _wahl: Ausruestungswahl = Ausruestungswahl.new()
var _beschreibung: Label = _label(&"Leise")
var _kacheln: Array[Button] = []
var _name: Label = _label(&"Titel")
var _art: Label = _label(&"Leise")
var _werte: GridContainer = GridContainer.new()


func _ready() -> void:
	var spalte: VBoxContainer = VBoxContainer.new()
	spalte.add_theme_constant_override(&"separation", 14)
	add_child(spalte)
	_name.add_theme_font_size_override(&"font_size", 40)
	_beschreibung.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_werte.columns = 3
	_werte.add_theme_constant_override(&"h_separation", 20)
	_werte.add_theme_constant_override(&"v_separation", 12)
	var reihe: HBoxContainer = HBoxContainer.new()
	reihe.add_theme_constant_override(&"separation", 10)
	var gruppe: ButtonGroup = ButtonGroup.new()
	for platz: int in 2:
		var kachel: Button = Button.new()
		kachel.theme_type_variation = &"Kachel"
		kachel.toggle_mode = true
		kachel.button_group = gruppe
		kachel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		kachel.pressed.connect(waehle_waffe.bind(platz))
		reihe.add_child(kachel)
		_kacheln.append(kachel)
	var hinweis: Label = _label(&"Leise")
	hinweis.text = "Du hast beide Waffen dabei. Die markierte ist beim Einstieg in deiner Hand."
	hinweis.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for teil: Control in [_wahl, _beschreibung, reihe, _name, _art, _werte, hinweis]:
		spalte.add_child(teil)
	_wahl.gewaehlt.connect(_melde)
	_zeige()


## Nummer der Waffe, die man beim Einstieg in der Hand hält
static func waffe_in_der_hand() -> int:
	return Ausruestungswahl.gewaehlte().nummern()[Einstellungen.startwaffe]


func waehle(kennung: StringName) -> void:
	_wahl.waehle(kennung)


func waehle_waffe(platz: int) -> void:
	Einstellungen.startwaffe = platz
	Einstellungen.speichere()
	_melde()


func _melde() -> void:
	_zeige()
	gewaehlt.emit()


func _zeige() -> void:
	var a: Ausruestungsdaten = Ausruestungswahl.gewaehlte()
	_beschreibung.text = a.beschreibung
	for platz: int in _kacheln.size():
		_kacheln[platz].text = Waffenregel.WAFFEN[a.nummern()[platz]].anzeigename
		_kacheln[platz].set_pressed_no_signal(platz == Einstellungen.startwaffe)
	var w: Waffendaten = Waffenregel.WAFFEN[waffe_in_der_hand()]
	_name.text = w.anzeigename
	_art.text = "%s, %s%s" % [w.munition, w.feuerart(), ", Zielfernrohr" if w.fernrohr else ""]
	for kind: Node in _werte.get_children():
		kind.free()
	var schaden: String = str(w.schaden) if w.kugeln == 1 else "%d × %d" % [w.kugeln, w.schaden]
	var zahlen: Array[Array] = [
		[w.schaden * w.kugeln, schaden], [w.schuss_je_sekunde, "%.1f" % w.schuss_je_sekunde], [w.magazin, str(w.magazin)],
		[w.reichweite, "%d m" % w.reichweite], [w.nachladen, "%.1f s" % w.nachladen],
	]
	for i: int in WERTE.size():
		var text: Label = _label(&"Label")
		text.text = WERTE[i][0]
		var balken: ProgressBar = ProgressBar.new()
		balken.show_percentage = false
		balken.max_value = WERTE[i][1]
		balken.step = 0.0
		balken.value = zahlen[i][0]
		balken.custom_minimum_size = Vector2(300, 6)
		balken.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		balken.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var zahl: Label = _label(&"Label")
		zahl.text = (zahlen[i][1] as String).replace(".", ",")
		zahl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		for teil: Control in [text, balken, zahl]:
			_werte.add_child(teil)


static func _label(art: StringName) -> Label:
	var l: Label = Label.new()
	l.theme_type_variation = art
	return l
