class_name Ausruestung
extends PanelContainer
## Reiter Ausrüstung: die Waffen mit ihren Werten. Die gewählte liegt auf der Werkbank und ist beim Einstieg in der Hand.

signal gewaehlt(platz: int)

## Anzeigetext, Wert, voller Balken, Format
const WERTE: Array[Array] = [
	["Schaden", &"schaden", 40.0, "%d"],
	["Schuss je Sekunde", &"schuss_je_sekunde", 12.0, "%.1f"],
	["Magazin", &"magazin", 40.0, "%d"],
	["Reichweite", &"reichweite", 400.0, "%d m"],
	["Nachladen", &"nachladen", 4.0, "%.1f s"],
]

var _kacheln: ButtonGroup = ButtonGroup.new()
var _name: Label = _label(&"Titel")
var _art: Label = _label(&"Leise")
var _werte: GridContainer = GridContainer.new()


func _ready() -> void:
	var spalte: VBoxContainer = VBoxContainer.new()
	spalte.add_theme_constant_override(&"separation", 14)
	add_child(spalte)
	_name.add_theme_font_size_override(&"font_size", 40)
	_werte.columns = 3
	_werte.add_theme_constant_override(&"h_separation", 20)
	_werte.add_theme_constant_override(&"v_separation", 12)
	var reihe: HBoxContainer = HBoxContainer.new()
	reihe.add_theme_constant_override(&"separation", 10)
	for platz: int in Waffenregel.STANDARD.size():
		var kachel: Button = Button.new()
		kachel.theme_type_variation = &"Kachel"
		kachel.toggle_mode = true
		kachel.button_group = _kacheln
		kachel.text = Waffenregel.WAFFEN[Waffenregel.STANDARD[platz]].anzeigename
		kachel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		kachel.pressed.connect(waehle.bind(platz))
		reihe.add_child(kachel)
	var hinweis: Label = _label(&"Leise")
	hinweis.text = "Du hast immer beide dabei. Die gewählte ist beim Einstieg in deiner Hand."
	hinweis.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for teil: Control in [_name, _art, _werte, reihe, hinweis]:
		spalte.add_child(teil)
	_zeige(Einstellungen.startwaffe)


func waehle(platz: int) -> void:
	Einstellungen.startwaffe = platz
	Einstellungen.speichere()
	_zeige(platz)
	gewaehlt.emit(platz)


func _zeige(platz: int) -> void:
	for i: int in _kacheln.get_buttons().size():
		_kacheln.get_buttons()[i].set_pressed_no_signal(i == platz)
	var w: Waffendaten = Waffenregel.WAFFEN[Waffenregel.STANDARD[platz]]
	_name.text = w.anzeigename
	_art.text = "%s, %s" % [w.munition, "Dauerfeuer" if w.dauerfeuer else "Einzelfeuer"]
	for kind: Node in _werte.get_children():
		kind.free()
	for eintrag: Array in WERTE:
		var wert: float = w.get(eintrag[1])
		var text: Label = _label(&"Label")
		text.text = eintrag[0]
		var balken: ProgressBar = ProgressBar.new()
		balken.show_percentage = false
		balken.max_value = eintrag[2]
		balken.step = 0.0
		balken.value = wert
		balken.custom_minimum_size = Vector2(300, 6)
		balken.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		balken.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var zahl: Label = _label(&"Label")
		zahl.text = (eintrag[3] % wert).replace(".", ",")
		zahl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		for teil: Control in [text, balken, zahl]:
			_werte.add_child(teil)


static func _label(art: StringName) -> Label:
	var l: Label = Label.new()
	l.theme_type_variation = art
	return l
