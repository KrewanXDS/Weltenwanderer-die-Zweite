class_name Pause
extends CanvasLayer
## Pausenmenü mit den Einstellungen. Das Spiel läuft auf dem Server weiter.

signal geschlossen
## Zurück ins Lager
signal verlassen
## Für alle, nur vom Anführer
signal runde_beenden

var _wahl: Ausruestungswahl = Ausruestungswahl.new()


func _ready() -> void:
	hide()
	# Gleich unter der Überschrift
	var hinweis: Label = Label.new()
	hinweis.theme_type_variation = &"Leise"
	hinweis.text = "Ausrüstung, gilt ab dem nächsten Einstieg"
	var spalte: Node = (%Titel as Label).get_parent()
	for teil: Control in [_wahl, hinweis]:
		spalte.add_child(teil)
		spalte.move_child(teil, (%Titel as Label).get_index() + 1)
	_wahl.gewaehlt.connect(func() -> void: Netz.waehle_ausruestung(Ausruestungen.nummer_von(Einstellungen.ausruestung), Einstellungen.startwaffe))
	(%Weiter as Button).pressed.connect(schliesse)
	(%Verlassen as Button).pressed.connect(func() -> void:
		Einstellungen.speichere()
		verlassen.emit())
	(%FuerAlle as Button).pressed.connect(func() -> void: runde_beenden.emit())
	(%Beenden as Button).pressed.connect(func() -> void: get_tree().quit())


func oeffne() -> void:
	var einladung: PackedStringArray = Sitzung.einladung()
	(%Einladung as Label).visible = not einladung.is_empty()
	(%Einladung as Label).text = "Freunde treten bei mit:  " + "   ".join(einladung)
	(%FuerAlle as Button).visible = Sitzung.fuehrt_an() and not Sitzung.ist_allein
	_wahl.zeige()
	show()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	(%Weiter as Button).grab_focus()


func schliesse() -> void:
	Einstellungen.speichere()
	hide()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	geschlossen.emit()
