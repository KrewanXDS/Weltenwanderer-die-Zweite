class_name Karriere
extends PanelContainer
## Reiter Karriere: was man bisher mit anderen gespielt hat, dazu die letzte Runde in Zahlen. Stufen und Reisepass kommen später.

var _zellen: GridContainer = GridContainer.new()
var _bilanz: VBoxContainer = VBoxContainer.new()
var _letzte: Auswertung = Auswertung.new()
var _umschalter: Button = Button.new()


func _ready() -> void:
	var spalte: VBoxContainer = VBoxContainer.new()
	spalte.add_theme_constant_override(&"separation", 20)
	add_child(spalte)
	var titel: Label = Label.new()
	titel.theme_type_variation = &"Ueberschrift"
	titel.text = "Deine Bilanz"
	_zellen.columns = 3
	_zellen.add_theme_constant_override(&"h_separation", 24)
	_zellen.add_theme_constant_override(&"v_separation", 22)
	var hinweis: Label = Label.new()
	hinweis.theme_type_variation = &"Leise"
	hinweis.text = "Gezählt wird, was du mit Freunden spielst. Das Training allein zählt nicht."
	hinweis.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bilanz.add_theme_constant_override(&"separation", 20)
	for teil: Control in [titel, _zellen, hinweis]:
		_bilanz.add_child(teil)
	_umschalter.theme_type_variation = &"Schlicht"
	_umschalter.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_umschalter.pressed.connect(func() -> void: _zeige_letzte(_bilanz.visible))
	for teil: Control in [_bilanz, _letzte, _umschalter]:
		spalte.add_child(teil)
	_umschalter.visible = not Auswertung.letzte.is_empty()
	if _umschalter.visible:
		_letzte.fuelle(Auswertung.letzte)
	_zeige_letzte(false)
	zeige()


func _zeige_letzte(an: bool) -> void:
	_bilanz.visible = not an
	_letzte.visible = an
	_umschalter.text = "Deine Bilanz ansehen" if an else "Letzte Runde ansehen"


func zeige() -> void:
	for kind: Node in _zellen.get_children():
		kind.free()
	var w: Dictionary[StringName, int] = Bilanz.werte
	for zelle: Array in [
		["Runden", str(w.get(&"runden", 0))],
		["Siege", str(w.get(&"siege", 0))],
		["Spielzeit", Bilanz.spielzeit()],
		["Abschüsse", str(w.get(&"abschuesse", 0))],
		["Tode", str(w.get(&"tode", 0))],
		["Abschüsse je Tod", ("%.2f" % Bilanz.anteil(&"abschuesse", &"tode")).replace(".", ",")],
		["Trefferquote", "%d %%" % roundi(Bilanz.anteil(&"treffer", &"schuesse") * 100.0)],
		["Davon am Kopf", "%d %%" % roundi(Bilanz.anteil(&"kopftreffer", &"treffer") * 100.0)],
	]:
		var feld: VBoxContainer = VBoxContainer.new()
		feld.custom_minimum_size.x = 175
		feld.add_theme_constant_override(&"separation", 0)
		var zahl: Label = Label.new()
		zahl.theme_type_variation = &"Zahl"
		zahl.text = zelle[1]
		var text: Label = Label.new()
		text.theme_type_variation = &"Leise"
		text.text = zelle[0]
		feld.add_child(zahl)
		feld.add_child(text)
		_zellen.add_child(feld)
