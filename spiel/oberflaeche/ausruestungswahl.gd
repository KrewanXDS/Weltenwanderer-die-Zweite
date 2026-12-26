class_name Ausruestungswahl
extends GridContainer
## Je Ausrüstung eine Kachel mit den beiden Waffen. Steht im Lager und in der Pause.

signal gewaehlt

var _kacheln: ButtonGroup = ButtonGroup.new()


func _init() -> void:
	columns = 4
	add_theme_constant_override(&"h_separation", 10)
	add_theme_constant_override(&"v_separation", 10)
	for a: Ausruestungsdaten in Ausruestungen.ALLE:
		var kachel: Button = Button.new()
		kachel.theme_type_variation = &"Kachel"
		kachel.toggle_mode = true
		kachel.button_group = _kacheln
		kachel.text = a.anzeigename
		kachel.tooltip_text = beschrifte(a)
		kachel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		kachel.pressed.connect(waehle.bind(a.kennung))
		add_child(kachel)


func _ready() -> void:
	zeige()


static func gewaehlte() -> Ausruestungsdaten:
	return Ausruestungen.ALLE[Ausruestungen.nummer_von(Einstellungen.ausruestung)]


static func beschrifte(a: Ausruestungsdaten) -> String:
	return " und ".join(a.nummern().map(func(nr: int) -> String: return Waffenregel.WAFFEN[nr].anzeigename))


func waehle(kennung: StringName) -> void:
	Einstellungen.ausruestung = kennung
	Einstellungen.startwaffe = 0
	Einstellungen.speichere()
	zeige()
	gewaehlt.emit()


func zeige() -> void:
	var nr: int = Ausruestungen.nummer_von(Einstellungen.ausruestung)
	for i: int in get_child_count():
		(get_child(i) as Button).set_pressed_no_signal(i == nr)
