class_name Einstellungsliste
extends GridContainer
## Alle Regler und Schalter der Einstellungen. Wirken sofort. Gespeichert wird beim Schließen des Fensters darum herum.

## Name, Anzeigetext, kleinster und größter Wert, Schritt
const REGLER: Array[Array] = [
	[&"empfindlichkeit", "Mausempfindlichkeit", 0.1, 4.0, 0.05],
	[&"empfindlichkeit_zielen", "Faktor beim Zielen", 0.2, 3.0, 0.05],
	[&"empfindlichkeit_fernrohr", "Faktor im Fernrohr", 0.2, 3.0, 0.05],
	[&"bildwinkel", "Bildwinkel (senkrecht)", 55.0, 90.0, 1.0],
	[&"lautstaerke", "Lautstärke gesamt", 0.0, 1.0, 0.05],
	[&"musik", "Musik", 0.0, 1.0, 0.05],
]
const SCHALTER: Array[Array] = [
	[&"kopfwippen", "Kopfwippen"], [&"tempoeffekt", "Bild weitet sich beim Laufen"], [&"vollbild", "Vollbild"]
]


func _ready() -> void:
	columns = 2
	for eintrag: Array in REGLER:
		_baue_regler(eintrag)
	for eintrag: Array in SCHALTER:
		_baue_schalter(eintrag)


func _baue_regler(eintrag: Array) -> void:
	_beschrifte(eintrag[1])
	var zeile: HBoxContainer = HBoxContainer.new()
	var regler: HSlider = HSlider.new()
	regler.min_value = eintrag[2]
	regler.max_value = eintrag[3]
	regler.step = eintrag[4]
	regler.custom_minimum_size = Vector2(260, 24)
	regler.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	regler.value = Einstellungen.lies(eintrag[0])
	var zahl: Label = Label.new()
	zahl.custom_minimum_size.x = 56
	zahl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var zeige: Callable = func(wert: float) -> void: zahl.text = ("%.0f" if eintrag[4] >= 1.0 else "%.2f") % wert
	zeige.call(regler.value)
	regler.value_changed.connect(func(wert: float) -> void:
		zeige.call(wert)
		Einstellungen.setze(eintrag[0], wert))
	zeile.add_child(regler)
	zeile.add_child(zahl)
	add_child(zeile)


func _baue_schalter(eintrag: Array) -> void:
	_beschrifte(eintrag[1])
	var schalter: CheckButton = CheckButton.new()
	schalter.button_pressed = Einstellungen.lies(eintrag[0])
	schalter.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	schalter.toggled.connect(func(an: bool) -> void: Einstellungen.setze(eintrag[0], an))
	add_child(schalter)


func _beschrifte(text: String) -> void:
	var name_feld: Label = Label.new()
	name_feld.text = text
	add_child(name_feld)
